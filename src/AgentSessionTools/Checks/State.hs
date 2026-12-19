{- | The @checks@ state file @checks/\<pr\>.json@: where it lies
('checksStateFile'), its shape ('ChecksState': one 'SavedClassification'
per run id and job name, one 'RerunRecord' per rerun posted), its codec,
and the helpers over its shape (the classification saved for a run and a
job, whether a rerun is recorded, the state with classifications or a
rerun added). The evidence it keeps is 'Classified', of
"AgentSessionTools.Checks.Types".
-}
module AgentSessionTools.Checks.State
    ( ChecksState (..)
    , SavedClassification (..)
    , RerunRecord (..)
    , checksStateFile
    , emptyChecksState
    , checksStateCodec
    , classificationFor
    , rerunRecorded
    , withClassification
    , withClassifications
    , withRerun
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Time (UTCTime)
import GHC.Generics (Generic)
import System.FilePath ((</>))

import AgentSessionTools.Checks.Types (Classified (..))
import AgentSessionTools.GitHub.Checks (JobName, JobRef (..), RunId)
import AgentSessionTools.GitHub.Types (PullNumber (..))
import AgentSessionTools.State (StateCodec, StateDir, recordCodec, stateFilePath)


-- | The state file @checks/\<pr\>.json@: every classification saved for
-- the pull request, and every rerun recorded.
data ChecksState = ChecksState
    { classifications :: [SavedClassification]
    -- ^ The classifications saved, one per run id and job name, in the
    -- order they were saved.
    , reruns :: [RerunRecord]
    -- ^ The reruns posted, in order.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksState


instance FromJSON ChecksState


-- | One classification as saved: when, and the evidence, keyed by the
-- evidence's run id and job name.
data SavedClassification = SavedClassification
    { at :: UTCTime
    -- ^ When it was saved.
    , evidence :: Classified
    -- ^ The evidence and the class, as @classify@ printed them.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SavedClassification


instance FromJSON SavedClassification


-- | One rerun posted: for which run and job name, and when.
data RerunRecord = RerunRecord
    { runId :: RunId
    -- ^ The run the job belongs to.
    , jobName :: JobName
    -- ^ The job's name.
    , at :: UTCTime
    -- ^ When the rerun was posted.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RerunRecord


instance FromJSON RerunRecord


-- | Where a pull request's checks state lies: @checks/\<pr\>.json@ under
-- the state dir, the one spelling of the path. From the state dir @/s@
-- and pull request 7 it is @/s/checks/7.json@.
checksStateFile :: StateDir -> PullNumber -> FilePath
checksStateFile stateDir number = stateFilePath stateDir $ "checks" </> (show number.unPullNumber <> ".json")


-- | The state before anything was saved: a file not written yet.
emptyChecksState :: ChecksState
emptyChecksState = ChecksState {classifications = [], reruns = []}


-- | The state file: version 1, then the state's fields as its JSON form
-- has them ('recordCodec'). From a fresh state the file reads
-- @{"version":1,"classifications":[],"reruns":[]}@.
checksStateCodec :: StateCodec ChecksState
checksStateCodec = recordCodec 1


-- | The classification saved for the run and the job name, if any. From
-- a state holding job @a@ of run 1, the lookup of @a@ in run 1 is that
-- evidence; of @a@ in run 2, 'Nothing'.
classificationFor :: RunId -> JobName -> ChecksState -> Maybe Classified
classificationFor runId jobName state =
    case [saved.evidence | saved <- state.classifications, sameKey saved.evidence] of
        found : _ -> Just found
        [] -> Nothing
  where
    sameKey evidence = evidence.job.runId == runId && evidence.jobName == jobName


-- | Whether a rerun is recorded for the run and the job name.
rerunRecorded :: RunId -> JobName -> ChecksState -> Bool
rerunRecorded runId jobName state = any (\record -> record.runId == runId && record.jobName == jobName) state.reruns


-- | The state with the classification saved at the time: an entry of
-- the same run id and job name is replaced, else the entry is appended.
-- From a state holding job @a@ of run 1 and a new classification of
-- job @a@ of run 1, the state holds the new one alone.
withClassification :: UTCTime -> Classified -> ChecksState -> ChecksState
withClassification at evidence state =
    ChecksState {classifications = others <> [SavedClassification {at, evidence}], reruns = state.reruns}
  where
    others = filter (not . sameKey . (.evidence)) state.classifications
    sameKey other = other.job.runId == evidence.job.runId && other.jobName == evidence.jobName


-- | The state with the classifications saved at the time, in order, so
-- a later one of the same run id and job name replaces an earlier. From
-- the empty state and two classifications of different jobs, a state
-- holding both.
withClassifications :: UTCTime -> [Classified] -> ChecksState -> ChecksState
withClassifications at classified state = foldl' (flip $ withClassification at) state classified


-- | The state with the rerun recorded, appended. From a state with no
-- rerun and a record of job @a@ of run 1, a state whose reruns are that
-- one record.
withRerun :: RerunRecord -> ChecksState -> ChecksState
withRerun record state = ChecksState {classifications = state.classifications, reruns = state.reruns <> [record]}
