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
('readTranscript': the file whole through 'readBytes'). A third read
over the same files: the Bash commands of the sessions named, or of
every session in a directory under the projects dir ('sessionCommands',
through 'decodeCommands', the Bash-command decoder, where 'usage' and
'turns' read through 'decodeTranscript', the record decoder). The types are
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

      -- * The sessions' commands
    , sessionCommands
    ) where

import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Function (on)
import Data.Functor ((<&>))
import Data.List (nubBy)
import Data.Map.Strict (Map)
import Data.Maybe (catMaybes, isNothing)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Eff, (:>))
import System.FilePath (takeBaseName, takeExtension, (</>))

import Data.Text qualified as T

import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , PathKind (..)
    , isFileKind
    , listEntries
    , pathExists
    , pathKind
    , readBytes
    )
import AgentSessionTools.Profile (ModelName, ModelPrices, ProjectsDir (..))
import AgentSessionTools.Transcript.Failure
    ( ProjectsDirUnlistedData (..)
    , ProjectsPathUnreadData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptError (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    )
import AgentSessionTools.Transcript.Internal.Turns (boundTurns, usersTurns)
import AgentSessionTools.Transcript.Internal.Usage (TokenSums (..), mergeSums, pricedModels, tokensByModel)
import AgentSessionTools.Transcript.Internal.Wire (Record, decodeCommands, decodeSubagentMeta, decodeTranscript)
import AgentSessionTools.Transcript.Types
    ( BashCommand (..)
    , CommandSource (..)
    , CommandsRead (..)
    , SessionCommands (..)
    , SessionId (..)
    , SessionRef (..)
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


-- | The Bash commands of sessions. For each session named (found as
-- 'usage' finds one), the commands of its jsonl and of every jsonl
-- under its subagents dir, keyed by the session's id; a session named
-- twice (two references located at the same path, compared as text)
-- is read once, under the first reference's id, and a named session
-- whose jsonl is empty stops the read as 'NoRecord'. With none named,
-- the commands of every jsonl directly inside a directory directly
-- under the projects dir, in name order (an entry under the projects
-- dir that is not a directory, even a link, passed over; an entry
-- named like a jsonl that is not a file, even a link, passed over),
-- each keyed by its base name, an empty jsonl passed over and counted
-- ('emptyFiles'), since the harness makes a session's file before it
-- writes a record. Answers a 'TranscriptError' when a named session
-- is not found, the projects dir cannot be listed
-- ('ProjectsDirUnlisted'), a directory under it cannot be listed or an
-- entry's kind cannot be read ('ProjectsPathUnread' naming that path),
-- a subagents dir cannot be listed, or a file could not be read or
-- does not decode.
sessionCommands :: (Files :> es) => ProjectsDir -> [SessionRef] -> Eff es (Either TranscriptError CommandsRead)
sessionCommands projectsDir = \case
    [] -> runExceptT $ do
        files <- ExceptT $ everySessionFile projectsDir
        found <- traverse (\file -> ExceptT $ unlessEmpty <$> commandsOf (idOf file) file) files
        pure CommandsRead {bySession = catMaybes found, emptyFiles = length $ filter isNothing found}
    named -> runExceptT $ do
        found <- traverse located named
        bySession <- traverse (\(session, file) -> ExceptT $ commandsOf session file) $ nubBy ((==) `on` snd) found
        pure CommandsRead {bySession, emptyFiles = 0}
  where
    located reference = (sessionIdOf reference,) <$> ExceptT (locateSession projectsDir reference)
    idOf file = SessionId $ T.pack $ takeBaseName file
    -- A session's own jsonl holding no record is passed over as empty,
    -- 'Nothing'; any other failure stands.
    unlessEmpty = \case
        Left (TranscriptUnreadable unread)
            | unread.kind == SessionJsonl && unread.problem == NoRecord -> Right Nothing
        Left failure -> Left failure
        Right commands -> Right $ Just commands


-- | One session's commands under its id: its jsonl's, then every
-- subagent jsonl's, each file read whole through 'decodeCommands'; a
-- file that could not be read or does not decode is
-- 'TranscriptUnreadable' naming it.
commandsOf :: (Files :> es) => SessionId -> FilePath -> Eff es (Either TranscriptError SessionCommands)
commandsOf session file = runExceptT $ do
    own <- ExceptT $ readCommands SessionJsonl file
    subagentFiles <- ExceptT $ subagentJsonls $ subagentsDirOf file
    fromSubagents <- concat <$> traverse (ExceptT . readCommands SubagentJsonl) subagentFiles
    pure
        SessionCommands
            { session
            , commands =
                [BashCommand {text, source = FromSessionJsonl} | text <- own]
                    <> [BashCommand {text, source = FromSubagentJsonl} | text <- fromSubagents]
            }


-- | Every jsonl directly inside a directory directly under the projects
-- dir, in name order: the projects dir listed (a refusal is
-- 'ProjectsDirUnlisted', the dir being the profile's), each entry's
-- kind read, each directory among them listed in turn, and each entry
-- named @\<id\>.jsonl@ kept when its kind is a file's ('isFileKind':
-- plain or executable; a directory, a link or another kind of that
-- name is passed over); a listing or a kind read refused below the
-- projects dir is 'ProjectsPathUnread' naming the path it refused.
everySessionFile :: (Files :> es) => ProjectsDir -> Eff es (Either TranscriptError [FilePath])
everySessionFile projectsDir = runExceptT $ do
    entries <- ExceptT $ first projectsDirUnlisted <$> listEntries projectsDir.unProjectsDir
    concat <$> traverse underEntry entries
  where
    projectsDirUnlisted failure =
        ProjectsDirUnlisted ProjectsDirUnlistedData {dir = projectsDir, problem = failure.problem}
    projectsPathUnread failure =
        ProjectsPathUnread ProjectsPathUnreadData {path = failure.path, problem = failure.problem}
    underEntry entry = do
        let dir = projectsDir.unProjectsDir </> entry
        kind <- ExceptT $ first projectsPathUnread <$> pathKind dir
        case kind of
            DirectoryPath -> do
                names <- ExceptT $ first projectsPathUnread <$> listEntries dir
                concat <$> traverse (jsonlUnder dir) [name | name <- names, takeExtension name == jsonlExtension]
            LinkPath -> pure []
            ExecutablePath -> pure []
            PlainPath -> pure []
            OtherPath -> pure []
    jsonlUnder dir name = do
        let file = dir </> name
        kind <- ExceptT $ first projectsPathUnread <$> pathKind file
        pure [file | isFileKind kind]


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
readTranscript = readDecoded decodeTranscript


-- | A transcript file's Bash commands: the file whole through
-- 'decodeCommands'; refused as 'readTranscript' refuses.
readCommands :: (Files :> es) => TranscriptFileKind -> FilePath -> Eff es (Either TranscriptError [Text])
readCommands = readDecoded decodeCommands


-- | A transcript file whole through a decoder of the whole file: a read
-- the disk refused, or what the decoder refuses, is
-- 'TranscriptUnreadable' naming the file and which of the session's
-- files it is.
readDecoded
    :: (Files :> es)
    => (ByteString -> Either TranscriptProblem a)
    -> TranscriptFileKind
    -> FilePath
    -> Eff es (Either TranscriptError a)
readDecoded decode kind path =
    readBytes path <&> \case
        Left failure -> Left $ unreadable kind failure
        Right bytes -> first (undecodable kind path) $ decode bytes


-- | Every subagent jsonl under the dir, in name order, each with its
-- description from its meta file: a dir that is not there holds no
-- subagents; one that cannot be listed is 'SubagentsDirUnlisted'; a
-- jsonl that cannot be read or does not decode, or a meta that is there
-- and cannot be read, is 'TranscriptUnreadable' naming it; a meta
-- absent, undecodable or without a description gives none.
readSubagents :: (Files :> es) => FilePath -> Eff es (Either TranscriptError [SubagentFile])
readSubagents directory = runExceptT $ do
    files <- ExceptT $ subagentJsonls directory
    traverse readSubagent files
  where
    readSubagent file = do
        records <- ExceptT $ readTranscript SubagentJsonl file
        description <- ExceptT $ readMeta $ metaFileOf file
        pure SubagentFile {name = SubagentName $ T.pack $ takeBaseName file, description, records}


-- | Every @.jsonl@ under a session's subagents dir, in name order, as
-- paths: a dir that is not there holds none; one that cannot be listed
-- is 'SubagentsDirUnlisted'. The listing itself tells absent from
-- refused (its 'Missing' against any other problem): a stat first would
-- read a dir that could not be looked at as absent and undercount in
-- silence.
subagentJsonls :: (Files :> es) => FilePath -> Eff es (Either TranscriptError [FilePath])
subagentJsonls directory =
    listEntries directory <&> \case
        Right entries -> Right [directory </> entry | entry <- entries, takeExtension entry == jsonlExtension]
        Left failure
            | failure.problem == Missing -> Right []
            | otherwise ->
                Left $ SubagentsDirUnlisted SubagentsDirUnlistedData {dir = failure.path, problem = failure.problem}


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
