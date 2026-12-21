{- | @agent-session-tools transcript@: a session's cost and the user's
own turns, read from the session's jsonl and its subagents dir. Two
commands over 'Files', each with its input record: @usage@ ('usage' over
'UsageInput': the jsonl and every subagent jsonl read whole and decoded,
each message counted once by its id, the sums priced at the profile's
rows) and @turns@ ('turns' over 'TurnsInput': the jsonl read whole, the
user's turns by the three channels' rules, narrowed by @--since@ and
@--last@). The session is located once ('locateSession': an id searched
under every directory beneath the profile's projects dir, since the
harness keys a directory by the session's start directory in a form the
tool cannot rebuild; or a path as given) and each file read once
('readTranscript': the file whole through 'readBytes'). The types are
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

import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import Data.Bifunctor (first)
import Data.Functor ((<&>))
import Data.Map.Strict (Map)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Eff, (:>))
import System.FilePath (takeBaseName, takeExtension, (</>))

import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, listEntries, pathExists, readBytes)
import AgentSessionTools.Profile (ModelName, ModelPrices, ProjectsDir (..))
import AgentSessionTools.Transcript.Failure
    ( ProjectsDirUnlistedData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptError (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    )
import AgentSessionTools.Transcript.Internal.Turns (boundTurns, usersTurns)
import AgentSessionTools.Transcript.Internal.Usage (TokenSums (..), mergeSums, pricedModels, tokensByModel)
import AgentSessionTools.Transcript.Internal.Wire (Record, decodeSubagentMeta, decodeTranscript)
import AgentSessionTools.Transcript.Types
    ( SessionRef (..)
    , SubagentName (..)
    , SubagentUsage (..)
    , TurnCount
    , TurnsReport (..)
    , UsageReport (..)
    , jsonlExtension
    , metaFileOf
    , sessionFileName
    , sessionIdOf
    , subagentsDirOf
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
    , last :: Maybe TurnCount
    -- ^ Keep the newest N, when given.
    }
    deriving stock (Eq, Show)


-- | A subagent file as read: its name, its description and its records.
data SubagentFile = SubagentFile
    { name :: SubagentName
    -- ^ The file's name without the extension.
    , description :: Maybe Text
    -- ^ The meta file's description, when there is one.
    , records :: [Record]
    -- ^ The file's records.
    }


-- | The session's spend: locate the jsonl, read and decode it, read and
-- decode every subagent jsonl with its meta, then sum each file's
-- tokens per model with the records it leaves out and its one-hour
-- cache tokens, merge them into the session's and price the rows.
-- Answers a 'TranscriptError' when the session is not found, the
-- projects dir cannot be listed, or a file could not be read or does
-- not decode (a subagent file that does not decode names that file).
usage :: (Files :> es) => UsageInput -> Eff es (Either TranscriptError UsageReport)
usage input = runExceptT $ do
    file <- ExceptT $ locateSession input.projectsDir input.session
    records <- ExceptT $ readTranscript SessionJsonl file
    subagents <- ExceptT $ readSubagents $ subagentsDirOf file
    let mainSums = tokensByModel records
        subagentSums = [(subagent, tokensByModel subagent.records) | subagent <- subagents]
        sessionSums = mergeSums $ mainSums : map snd subagentSums
    pure
        UsageReport
            { session = sessionIdOf input.session
            , file
            , byModel = pricedModels input.prices sessionSums.byModel
            , subagents =
                [ SubagentUsage
                    { name = subagent.name
                    , description = subagent.description
                    , byModel = pricedModels input.prices sums.byModel
                    }
                | (subagent, sums) <- subagentSums
                ]
            , leftOut = sessionSums.leftOut
            , cacheWriteOneHour = sessionSums.cacheWriteOneHour
            }


-- | The user's turns: locate the jsonl, read and decode it, take the
-- user's turns by the three channels' rules, then cut them to
-- @--since@ and @--last@; the report counts the turns before the cut.
-- Answers a 'TranscriptError' when the session is not found, the
-- projects dir cannot be listed, or the file could not be read or does
-- not decode.
turns :: (Files :> es) => TurnsInput -> Eff es (Either TranscriptError TurnsReport)
turns input = runExceptT $ do
    file <- ExceptT $ locateSession input.projectsDir input.session
    records <- ExceptT $ readTranscript SessionJsonl file
    let everyTurn = usersTurns records
    pure
        TurnsReport
            { session = sessionIdOf input.session
            , file
            , turns = boundTurns input.since input.last everyTurn
            , found = length everyTurn
            }


-- | The session's jsonl: a path as given, when something is at it; an
-- id as @\<id\>.jsonl@ under the first directory beneath the projects
-- dir, in name order, that holds it (session ids are unique across the
-- dirs). None is 'TranscriptNotFound'; a projects dir that cannot be
-- listed (not there, or refused) is 'ProjectsDirUnlisted', since the
-- dir is the profile's.
locateSession :: (Files :> es) => ProjectsDir -> SessionRef -> Eff es (Either TranscriptError FilePath)
locateSession projectsDir reference = case reference of
    ByPath path -> pathExists path <&> \there -> if there then Right path else Left notFound
    ById session ->
        listEntries projectsDir.unProjectsDir >>= \case
            Left failure -> pure $ Left $ unlisted failure.problem
            Right entries -> do
                let candidates = [projectsDir.unProjectsDir </> entry </> sessionFileName session | entry <- entries]
                maybe (Left notFound) Right <$> firstExisting candidates
  where
    notFound = TranscriptNotFound reference
    unlisted problem = ProjectsDirUnlisted ProjectsDirUnlistedData {dir = projectsDir, problem}


-- | The first path something is at, in order; 'Nothing' when none.
firstExisting :: (Files :> es) => [FilePath] -> Eff es (Maybe FilePath)
firstExisting = \case
    [] -> pure Nothing
    candidate : rest -> pathExists candidate >>= \there -> if there then pure (Just candidate) else firstExisting rest


-- | A transcript file's records: the file whole, decoded line by line; a
-- read the disk refused, a file holding no record, or a line that is
-- not UTF-8 or does not decode is 'TranscriptUnreadable' naming the file
-- and which of the session's files it is.
readTranscript :: (Files :> es) => TranscriptFileKind -> FilePath -> Eff es (Either TranscriptError [Record])
readTranscript kind path =
    readBytes path <&> \case
        Left failure -> Left $ unreadable kind failure
        Right bytes -> first (undecodable kind path) $ decodeTranscript bytes


-- | Every subagent jsonl under the dir, in name order, each with its
-- description from its meta file: a dir that is not there holds no
-- subagents; one that cannot be listed is 'SubagentsDirUnlisted'; a
-- jsonl that cannot be read or does not decode, or a meta that is there
-- and cannot be read, is 'TranscriptUnreadable' naming it; a meta
-- absent, undecodable or without a description gives none. The listing
-- itself tells absent from refused (its 'Missing' against any other
-- problem): a stat first would read a dir that could not be looked at
-- as absent and undercount in silence.
readSubagents :: (Files :> es) => FilePath -> Eff es (Either TranscriptError [SubagentFile])
readSubagents directory = runExceptT $ do
    entries <- ExceptT $ subagentEntries <$> listEntries directory
    traverse readSubagent [entry | entry <- entries, takeExtension entry == jsonlExtension]
  where
    subagentEntries = \case
        Right entries -> Right entries
        Left failure
            | failure.problem == Missing -> Right []
            | otherwise -> Left $ unlisted failure
    unlisted failure = SubagentsDirUnlisted SubagentsDirUnlistedData {dir = failure.path, problem = failure.problem}
    readSubagent entry = do
        let file = directory </> entry
        records <- ExceptT $ readTranscript SubagentJsonl file
        description <- ExceptT $ readMeta $ metaFileOf file
        pure SubagentFile {name = SubagentName $ T.pack $ takeBaseName entry, description, records}


-- | A meta file's description: a file that is not there, or that reads
-- but does not decode or holds no description, is no description; one
-- that is there and cannot be read is 'TranscriptUnreadable' naming it.
readMeta :: (Files :> es) => FilePath -> Eff es (Either TranscriptError (Maybe Text))
readMeta file =
    pathExists file >>= \case
        False -> pure $ Right Nothing
        True -> readBytes file <&> either (Left . unreadable SubagentMeta) (Right . decodeSubagentMeta)


-- | A read the disk refused, as the error naming the path and which of
-- the session's files it is.
unreadable :: TranscriptFileKind -> FileFailure -> TranscriptError
unreadable kind failure =
    TranscriptUnreadable TranscriptUnreadableData {path = failure.path, kind, problem = FileUnreadable failure.problem}


-- | A file that does not decode, as the error naming the file, which of
-- the session's files it is, and the problem.
undecodable :: TranscriptFileKind -> FilePath -> TranscriptProblem -> TranscriptError
undecodable kind path problem = TranscriptUnreadable TranscriptUnreadableData {path, kind, problem}
