{- | The @gate@ types: a gate's name, the launch record every gate command
reads (the state file @gates/\<name\>.json@, through its codec), the
reports of @launch@, @wait@, @status@, @log@ and @forget@ with the exit
function beside each, why @launch@ and the named commands refuse, why a
gate command could not read or write, and why the supervisor (@gate run@)
could not run the command to its end. The identities are the process
table's ('ProcessIdentity'), and a dirty tree keeps its status rows.
-}
module AgentSessionTools.Gate.Types
    ( -- * Names and standings
      GateName (unGateName)
    , parseGateName
    , TreeState (..)
    , ProcessStanding (..)

      -- * The launch record
    , Launched (..)
    , Exited (..)
    , launchedCodec
    , launchedExit
    , exitedExit

      -- * Reports
    , Liveness (..)
    , Waited (..)
    , waitedExit
    , GateStatus (..)
    , GateStatusReport (..)
    , gateStatusExit
    , GateLog (..)
    , gateLogExit
    , Forgotten (..)
    , forgottenExit

      -- * Refusals
    , LaunchRefusal (..)
    , GateStillRunningData (..)
    , launchRefusalExit
    , NamedGateRefusal (..)
    , namedGateRefusalExit

      -- * Errors
    , GateError (..)
    , GateErrorKind (..)
    , RecordNotWrittenData (..)
    , gateErrorExit
    , SupervisorError (..)
    , supervisorErrorExit

      -- * Next commands
    , gateWaitNext
    , gateStatusNext
    ) where

import Data.Aeson (FromJSON (..), ToJSON (..), Value (..), withText)
import Data.Char (isSpace)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure, FileProblem)
import AgentSessionTools.Git (GitFailure, StatusRow)
import AgentSessionTools.GitHub.Types (NextCommand (..), NonZeroExit, Seconds)
import AgentSessionTools.Process (Argv, ProcessFailure, ProcessIdentity)
import AgentSessionTools.State (StateCodec (..), StateFailure, StateProblem)


-- | A gate's name; one running gate per name per checkout. It names the
-- record and the log, and is typed into @gate wait NAME@ as one word, so
-- it is built by its parser.
newtype GateName = GateName {unGateName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A gate name from its text, the first rule that fits refusing: not
-- empty; not @.@ or @..@; no slash, NUL or space; not starting with a
-- dash. From @build@ the name is @build@; @a/b@ and @-x@ are refused.
parseGateName :: Text -> Either Text GateName
parseGateName raw
    | T.null raw = Left "give a name, not an empty one"
    | raw `elem` [".", ".."] = Left $ "a gate name is not " <> raw
    | T.any (\character -> character `elem` ['/', '\0'] || isSpace character) raw =
        Left $ "a gate name has no slash, NUL or space: " <> raw
    | "-" `T.isPrefixOf` raw = Left $ "a gate name does not start with a dash: " <> raw
    | otherwise = Right $ GateName raw


-- | A gate name through its parser; a file that holds another text is
-- refused by the parser's words.
instance FromJSON GateName where
    parseJSON = withText "GateName" $ either (fail . T.unpack) pure . parseGateName


-- | The working tree at launch.
data TreeState
    = -- | @git status@ listed nothing.
      Clean
    | -- | The rows @git status@ listed: a gate over uncommitted changes
      -- proves nothing about the commit, so the record keeps them.
      Dirty [StatusRow]
    deriving stock (Eq, Show, Generic)


instance ToJSON TreeState


instance FromJSON TreeState


-- | Whether an identity names a process that is running now: its line of
-- the process table is there and carries its start ticks. A reused pid
-- carries other ticks, so it is gone.
data ProcessStanding
    = -- | The process is running.
      Live
    | -- | No process, or another process under the same pid.
      Gone
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON ProcessStanding


-- | The launch record: what @gate wait@, @gate status@, @gate forget@
-- and a session resuming after a compaction read. The supervisor writes
-- it once the command runs, and again when the command has exited.
data Launched = Launched
    { name :: GateName
    -- ^ The gate's name.
    , supervisor :: ProcessIdentity
    -- ^ The detached @gate run@ process; the log's header carries its
    -- pid.
    , process :: ProcessIdentity
    -- ^ The command's own process.
    , cwd :: FilePath
    -- ^ The checkout root, where the command runs.
    , command :: Argv
    -- ^ The command as given after @--@.
    , logPath :: FilePath
    -- ^ The log the command's output and its @EXIT=@ line are in.
    , startedAt :: UTCTime
    -- ^ When the supervisor wrote the log's header, before the command
    -- started.
    , tree :: TreeState
    -- ^ The working tree at launch.
    , exited :: Maybe Exited
    -- ^ 'Nothing' while the command runs.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Launched


instance FromJSON Launched


-- | How the command ended, written by the supervisor.
data Exited = Exited
    { at :: UTCTime
    -- ^ When the supervisor saw it exit.
    , code :: Int
    -- ^ Its exit code, as the shell's @$?@ shows it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Exited


instance FromJSON Exited


-- | The record's file: version 1, then the record's fields as its JSON
-- form has them. From a fresh record the file reads
-- @{"version":1,"name":"build",...,"exited":null}@.
launchedCodec :: StateCodec Launched
launchedCodec =
    StateCodec
        { version = 1
        , encode = \launched -> case toJSON launched of
            Object fields -> fields
            -- A record's generic encoding is an object; anything else is a
            -- bug in the instance, not a file to write.
            other -> error $ "a launch record encodes as an object, not " <> show other
        , decode = \case
            1 -> Just $ parseJSON . Object
            _ -> Nothing
        }


-- | A launch that returned its record is done.
launchedExit :: Launched -> Exit
launchedExit _ = Done


-- | The supervisor's own exit follows the command's: done on 0, the
-- subject failed on anything else.
exitedExit :: Exited -> Exit
exitedExit exited
    | exited.code == 0 = Done
    | otherwise = SubjectFailed


-- | A gate's state, read by @wait@ and @status@ alike from the
-- supervisor's standing and the log's last line.
data Liveness
    = -- | The supervisor is live and the log has no @EXIT=@ line yet.
      Running
    | -- | The log ends in @EXIT=0@.
      Passed
    | -- | The log ends in @EXIT=\<n\>@: the code.
      Failed NonZeroExit
    | -- | The supervisor is gone and the log has no @EXIT=@ line.
      Vanished
    deriving stock (Eq, Show, Generic)


instance ToJSON Liveness


-- | What @gate wait@ prints; the agent branches on the liveness, which
-- the exit code follows.
data Waited = Waited
    { name :: GateName
    -- ^ The gate's name, repeated so several waits' JSON stay
    -- self-describing.
    , liveness :: Liveness
    -- ^ The gate's state when the wait ended.
    , elapsed :: Seconds
    -- ^ Since the launch record's start.
    , logTail :: [Text]
    -- ^ The last 20 lines of the log, so a red is readable without a
    -- second command.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Waited


-- | Passed is done; failed and vanished are the subject failing; running
-- is not finished: the bound elapsed, and the next call resumes.
waitedExit :: Waited -> Exit
waitedExit waited = case waited.liveness of
    Running -> NotFinished
    Passed -> Done
    Failed _ -> SubjectFailed
    Vanished -> SubjectFailed


-- | One line of @gate status@.
data GateStatus = GateStatus
    { name :: GateName
    -- ^ The gate's name.
    , liveness :: Liveness
    -- ^ Its state now.
    , lastLine :: Text
    -- ^ The log's last line.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GateStatus


-- | Every gate with a record, in name order.
newtype GateStatusReport = GateStatusReport
    { gates :: [GateStatus]
    -- ^ One per record under @gates/@; none when there is no record.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GateStatusReport


-- | A listing is done, whatever it lists.
gateStatusExit :: GateStatusReport -> Exit
gateStatusExit _ = Done


-- | A gate's log, whole.
data GateLog = GateLog
    { name :: GateName
    -- ^ The gate's name.
    , logPath :: FilePath
    -- ^ The log's path.
    , text :: Text
    -- ^ The log as it is on disk: the header, the command's output, and
    -- the @EXIT=@ line once the command has exited.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GateLog


-- | A log printed is done.
gateLogExit :: GateLog -> Exit
gateLogExit _ = Done


-- | What @gate forget@ removed.
data Forgotten = Forgotten
    { name :: GateName
    -- ^ The gate's name.
    , removed :: [FilePath]
    -- ^ The record, and the log when it was there.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Forgotten


-- | A record forgotten is done.
forgottenExit :: Forgotten -> Exit
forgottenExit _ = Done


-- | Why @gate launch@ refused: one reason today, so a newtype, as hlint
-- asks; a second reason makes it a sum.
newtype LaunchRefusal
    = -- | A record of that name has a live supervisor.
      GateStillRunning GateStillRunningData
    deriving stock (Eq, Show)


-- | The running gate @launch@ found.
data GateStillRunningData = GateStillRunningData
    { name :: GateName
    -- ^ The gate's name.
    , supervisor :: ProcessIdentity
    -- ^ Its supervisor, the process found live.
    }
    deriving stock (Eq, Show)


-- | A launch refused is refused.
launchRefusalExit :: LaunchRefusal -> Exit
launchRefusalExit _ = Refused


-- | Why @gate wait@, @gate log@ or @gate forget@ refused.
data NamedGateRefusal
    = -- | No record of that name.
      NoSuchGate GateName
    | -- | @forget@ on a gate whose supervisor is live.
      StillRunning GateName
    deriving stock (Eq, Show)


-- | A named command refused is refused.
namedGateRefusalExit :: NamedGateRefusal -> Exit
namedGateRefusalExit _ = Refused


-- | Why a gate command could not read, remove or get a file.
data GateError = GateError
    { file :: FilePath
    -- ^ The file: a record, a log, the gates directory, or the
    -- supervisor's program.
    , why :: GateErrorKind
    -- ^ What was wrong with it.
    }
    deriving stock (Eq, Show)


-- | What was wrong with the file.
data GateErrorKind
    = -- | The record is there but could not be read or decoded: why.
      RecordUnreadable StateProblem
    | -- | The log could not be read: why.
      LogUnreadable FileProblem
    | -- | The log's header names another supervisor than the record does,
      -- or there is no header.
      LogNotThisLaunch
    | -- | The gates directory could not be listed: why.
      GatesUnlisted FileProblem
    | -- | The file is still there after its removal.
      NotRemoved
    | -- | The supervisor could not be started: why.
      SupervisorNotStarted ProcessFailure
    | -- | The supervisor wrote no record: it exited first, or the bound
      -- elapsed while it ran.
      RecordNotWritten RecordNotWrittenData
    deriving stock (Eq, Show)


-- | A supervisor that wrote no record: which, whether it still runs, how
-- long @launch@ waited, and what its log ends with.
data RecordNotWrittenData = RecordNotWrittenData
    { supervisor :: ProcessIdentity
    -- ^ The supervisor @launch@ started.
    , standing :: ProcessStanding
    -- ^ Whether it was running when @launch@ gave up.
    , waited :: Seconds
    -- ^ How long @launch@ waited for the record.
    , logTail :: [Text]
    -- ^ The last lines of the log, where a supervisor that stopped says
    -- why.
    }
    deriving stock (Eq, Show)


-- | A gate error is a file the tool could not read or get.
gateErrorExit :: GateError -> Exit
gateErrorExit _ = Unreachable


-- | Why the supervisor could not run the command to its end.
data SupervisorError
    = -- | Its own line of the process table could not be read: why.
      OwnIdentityUnread Text
    | -- | The tree state could not be read.
      TreeStateUnread GitFailure
    | -- | The log could not be appended to: the header, or the @EXIT=@
      -- line.
      LogUnappendable FileFailure
    | -- | The command could not be started.
      CommandNotStarted ProcessFailure
    | -- | The record could not be written.
      RecordUnwritable StateFailure
    deriving stock (Eq, Show)


-- | A supervisor error is a file or a program the tool could not reach.
supervisorErrorExit :: SupervisorError -> Exit
supervisorErrorExit _ = Unreachable


-- | Wait on the gate: @agent-session-tools gate wait NAME@.
gateWaitNext :: GateName -> NextCommand
gateWaitNext name = NextCommand $ "agent-session-tools gate wait " <> name.unGateName


-- | List the gates: @agent-session-tools gate status@.
gateStatusNext :: NextCommand
gateStatusNext = NextCommand "agent-session-tools gate status"
