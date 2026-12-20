{- | @agent-session-tools transcript@: a session's cost and the owner's
own turns, read from the session's jsonl and its subagents dir. Two
commands over 'Files', each with its input record: @usage@ ('usage' over
'UsageInput': the jsonl and every subagent file read whole and decoded,
the sums deduped by message id and priced at the profile's rows) and
@turns@ ('turns' over 'TurnsInput': the jsonl read whole, the owner's
turns by the three channels' rules, bounded). The session is located
once ('locateSession': an id searched under every project dir of the
profile's projects dir, since the harness keys a project dir by the
session's start directory in a form the tool cannot rebuild; or a path
as given) and each file read once ('readTranscript': the file whole
through 'readBytes', the only read 'Files' offers). The types are
"AgentSessionTools.Transcript.Types", the failures
"AgentSessionTools.Transcript.Failure", the decoders
"AgentSessionTools.Transcript.Internal.Wire" and the decisions
"AgentSessionTools.Transcript.Internal.Usage" and
"AgentSessionTools.Transcript.Internal.Turns".
-}
module AgentSessionTools.Transcript
    ( -- * Usage
      UsageInput (..)
    , usage

      -- * Turns
    , TurnsInput (..)
    , turns
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import Data.Bifunctor (first)
import Data.Functor ((<&>))
import Data.Map.Strict (Map)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Eff, (:>))
import System.FilePath (takeBaseName, takeDirectory, takeExtension, (<.>), (</>))

import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), Files, listEntries, pathExists, readBytes)
import AgentSessionTools.Profile.Types (ModelName, ModelPrices, ProjectsDir (..))
import AgentSessionTools.Transcript.Failure
    ( LineUndecodableData
    , TranscriptError (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    )
import AgentSessionTools.Transcript.Internal.Turns (boundTurns, ownersTurns)
import AgentSessionTools.Transcript.Internal.Usage (TokenSums (..), mergeSums, pricedModels, tokensByModel)
import AgentSessionTools.Transcript.Internal.Wire (Record, decodeAgentMeta, decodeTranscript)
import AgentSessionTools.Transcript.Types
    ( AgentName (..)
    , AgentUsage (..)
    , SessionId (..)
    , SessionRef (..)
    , TurnsReport (..)
    , UsageReport (..)
    )


-- | What @transcript usage@ needs.
data UsageInput = UsageInput
    { projectsDir :: ProjectsDir
    -- ^ Where the harness keeps transcripts, which an id is searched
    -- under.
    , prices :: Map ModelName ModelPrices
    -- ^ The profile's price rows.
    , session :: SessionRef
    -- ^ The session as named.
    }
    deriving stock (Eq, Show)


-- | What @transcript turns@ needs.
data TurnsInput = TurnsInput
    { projectsDir :: ProjectsDir
    -- ^ Where the harness keeps transcripts, which an id is searched
    -- under.
    , session :: SessionRef
    -- ^ The session as named.
    , since :: Maybe UTCTime
    -- ^ Keep the turns at or after it, when given.
    , last :: Maybe Int
    -- ^ Keep the newest so many, when given.
    }
    deriving stock (Eq, Show)


-- | A subagent file as read: its name, its description and its records.
data SubagentFile = SubagentFile
    { agent :: AgentName
    -- ^ The file's name without the extension.
    , description :: Maybe Text
    -- ^ The meta file's description, when there is one.
    , records :: [Record]
    -- ^ The file's records.
    }


-- | The session's spend: locate the jsonl, read and decode it, read and
-- decode every subagent file with its meta, then sum each file's
-- tokens per model, merge them into the session's and price the rows.
-- Answers a 'TranscriptError' when the session is not found, or a file
-- could not be read or does not decode (a subagent file that does not
-- decode names that file).
usage :: (Files :> es) => UsageInput -> Eff es (Either TranscriptError UsageReport)
usage input = runExceptT $ do
    file <- ExceptT $ locateSession input.projectsDir input.session
    records <- ExceptT $ readTranscript file
    agents <- ExceptT $ readSubagents $ subagentsDirOf file
    let mainSums = tokensByModel records
        agentSums = [(held, tokensByModel held.records) | held <- agents]
        everySum = mainSums.byModel : [sums.byModel | (_, sums) <- agentSums]
    pure
        UsageReport
            { session = sessionIdOf input.session file
            , file
            , byModel = pricedModels input.prices $ mergeSums everySum
            , agents =
                [ AgentUsage
                    { agent = held.agent
                    , description = held.description
                    , byModel = pricedModels input.prices sums.byModel
                    }
                | (held, sums) <- agentSums
                ]
            , withoutUsage = mainSums.withoutUsage + sum [sums.withoutUsage | (_, sums) <- agentSums]
            }


-- | The owner's turns: locate the jsonl, read and decode it, take the
-- owner's turns by the three channels' rules, then cut them to the
-- bounds; the report counts the turns before the cut. Answers a
-- 'TranscriptError' when the session is not found, or the file could
-- not be read or does not decode.
turns :: (Files :> es) => TurnsInput -> Eff es (Either TranscriptError TurnsReport)
turns input = runExceptT $ do
    file <- ExceptT $ locateSession input.projectsDir input.session
    records <- ExceptT $ readTranscript file
    let every = ownersTurns records
    pure
        TurnsReport
            { session = sessionIdOf input.session file
            , file
            , turns = boundTurns input.since input.last every
            , found = length every
            }


-- | The session's jsonl: a path as given, when something is at it; an
-- id as @\<id\>.jsonl@ under the first project dir, in name order, that
-- holds it (session ids are unique across the dirs). None is
-- 'TranscriptNotFound'; a projects dir that cannot be listed (not there,
-- or refused) is 'TranscriptUnreadable' naming it, since the dir is the
-- profile's.
locateSession :: (Files :> es) => ProjectsDir -> SessionRef -> Eff es (Either TranscriptError FilePath)
locateSession projectsDir reference = case reference of
    ByPath path -> pathExists path <&> \there -> if there then Right path else Left notFound
    ById session ->
        listEntries projectsDir.unProjectsDir >>= \case
            Left failure -> pure $ Left $ unreadable failure
            Right entries ->
                maybe (Left notFound) Right
                    <$> firstExisting
                        [ projectsDir.unProjectsDir </> entry </> T.unpack session.unSessionId <.> "jsonl"
                        | entry <- entries
                        ]
  where
    notFound = TranscriptNotFound reference


-- | The first path something is at, in order; 'Nothing' when none.
firstExisting :: (Files :> es) => [FilePath] -> Eff es (Maybe FilePath)
firstExisting = \case
    [] -> pure Nothing
    candidate : rest -> pathExists candidate >>= \there -> if there then pure (Just candidate) else firstExisting rest


-- | A transcript file's records: the file whole, decoded line by line;
-- a read the disk refused or a line that does not decode is
-- 'TranscriptUnreadable' naming the file.
readTranscript :: (Files :> es) => FilePath -> Eff es (Either TranscriptError [Record])
readTranscript file =
    readBytes file <&> \case
        Left failure -> Left $ unreadable failure
        Right bytes -> first (undecodable file) $ decodeTranscript bytes


-- | Every subagent file under the dir, in name order, each with its
-- description from its meta file when that is there: a dir that is not
-- there holds no subagents; one that cannot be listed, a file that
-- cannot be read or does not decode, or a meta that is there and
-- cannot be read, is 'TranscriptUnreadable' naming it.
readSubagents :: (Files :> es) => FilePath -> Eff es (Either TranscriptError [SubagentFile])
readSubagents directory = runExceptT $ do
    there <- lift $ pathExists directory
    if there
        then do
            entries <- ExceptT $ first unreadable <$> listEntries directory
            traverse subagent [entry | entry <- entries, takeExtension entry == ".jsonl"]
        else pure []
  where
    subagent entry = do
        records <- ExceptT $ readTranscript $ directory </> entry
        description <- ExceptT $ readMeta $ directory </> takeBaseName entry <.> "meta.json"
        pure SubagentFile {agent = AgentName $ T.pack $ takeBaseName entry, description, records}


-- | A meta file's description when the file is there; a file that is
-- not there is no description; one that is there and cannot be read is
-- 'TranscriptUnreadable' naming it.
readMeta :: (Files :> es) => FilePath -> Eff es (Either TranscriptError (Maybe Text))
readMeta file =
    pathExists file >>= \case
        False -> pure $ Right Nothing
        True -> readBytes file <&> either (Left . unreadable) (Right . decodeAgentMeta)


-- | The session's id for the report: the id as named, or a path's base
-- name.
sessionIdOf :: SessionRef -> FilePath -> SessionId
sessionIdOf reference file = case reference of
    ById session -> session
    ByPath _ -> SessionId $ T.pack $ takeBaseName file


-- | A session's subagents dir: beside its jsonl, under the jsonl's base
-- name. From @/p/d/s.jsonl@ it is @/p/d/s/subagents@.
subagentsDirOf :: FilePath -> FilePath
subagentsDirOf file = takeDirectory file </> takeBaseName file </> "subagents"


-- | A read or a listing the disk refused, as the error naming the path.
unreadable :: FileFailure -> TranscriptError
unreadable failure =
    TranscriptUnreadable TranscriptUnreadableData {file = failure.path, problem = FileUnreadable failure.problem}


-- | A line of the file that does not decode, as the error naming the
-- file and the line.
undecodable :: FilePath -> LineUndecodableData -> TranscriptError
undecodable file line = TranscriptUnreadable TranscriptUnreadableData {file, problem = LineUndecodable line}
