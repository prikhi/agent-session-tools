{- | The @gate@ types. A gate's name, with its rules (the charset, the
length limit). A process's standing: whether it is live or gone. The
launch record every gate command reads: the state file @gates/\<name\>.json@,
through its codec; the record keeps a dirty tree's status rows. The gate
a command given @NAME@ acts on (@wait@, @log@, @forget@). The reports of
@launch@ (the record itself), @run@ (how the command exited), @wait@,
@status@, @log@ and @forget@, with the exit function beside each; the
reports of @wait@ and @status@ carry the gate's liveness (whether it is
running, passed, failed or vanished). The supervisor's and the command's
identities are the process table's ('ProcessIdentity'); the tail's
length is here too. Why a gate command refuses or could not read or
write is "AgentSessionTools.Gate.Failure".
-}
module AgentSessionTools.Gate.Types
    ( -- * Names and standings
      GateName (unGateName)
    , parseGateName
    , gateNameLengthLimit
    , recordExtension
    , ProcessStanding (..)

      -- * The launch record
    , TreeState (..)
    , Launched (..)
    , Exited (..)
    , launchedCodec
    , launchedExit
    , exitedExit

      -- * The gate a command given NAME acts on
    , NamedGate (..)

      -- * Reports
    , Liveness (..)
    , Waited (..)
    , tailLength
    , waitedExit
    , GateStatusLine (..)
    , GateStatusReport (..)
    , gateStatusExit
    , GateLogReport (..)
    , gateLogExit
    , Forgotten (..)
    , forgottenExit
    ) where

import Data.Aeson (FromJSON (..), ToJSON (..), Value (..), withText)
import Data.Char (isAscii, isAsciiLower, isAsciiUpper, isDigit)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (nameLengthMax, temporarySuffix)
import AgentSessionTools.Git (StatusRow)
import AgentSessionTools.GitHub.Types (NonZeroExit, Seconds)
import AgentSessionTools.Process (Argv, ProcessIdentity)
import AgentSessionTools.State (StateCodec (..))
import AgentSessionTools.Text (showText)


-- | A gate's name; one running gate per name per checkout. It names the
-- record and the log, and is typed into @gate wait NAME@ as one word, so
-- it is checked: built only by 'parseGateName'.
newtype GateName = GateName {unGateName :: Text}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | A gate name from its text, refused by the first rule it breaks: not
-- empty; not @.@ or @..@; letters, digits, dot, underscore and dash
-- alone (ASCII), so the name is one word to the header line's parser,
-- a file name, and one word to the shell that runs a pasted next
-- command; not starting with a dash; at most 'gateNameLengthLimit'
-- characters, so every file named after the gate fits the file system.
-- From @build@ the name is @build@; @a/b@, @a b@, @a;b@, @-x@ and a name
-- past the limit are refused.
parseGateName :: Text -> Either Text GateName
parseGateName raw
    | T.null raw = Left "give a name, not an empty one"
    | raw `elem` [".", ".."] = Left $ "a gate name is not " <> raw
    | not (T.all nameCharacter raw) = Left $ "a gate name has only letters, digits, dot, underscore and dash: " <> raw
    | "-" `T.isPrefixOf` raw = Left $ "a gate name does not start with a dash: " <> raw
    | T.length raw > gateNameLengthLimit = Left tooLong
    | otherwise = Right $ GateName raw
  where
    nameCharacter character =
        isAscii character
            && (isAsciiLower character || isAsciiUpper character || isDigit character || punctuation character)
    punctuation character = character `elem` ['.', '_', '-']
    tooLong =
        "a gate name has at most "
            <> showText gateNameLengthLimit
            <> " characters, not "
            <> showText (T.length raw)


-- | How long a gate name may be: the file system's limit on one file
-- name ('nameLengthMax') less the longest suffix a gate's file adds to
-- it, the record's temporary file's @\<recordExtension\>\<temporarySuffix\>@
-- (@.json.new@, nine characters; the log's @.log@ is shorter): 246 on
-- Linux. A longer name reaches the disk and fails there as "File name
-- too long".
gateNameLengthLimit :: Int
gateNameLengthLimit = nameLengthMax - length (recordExtension <> temporarySuffix)


-- | The record's file extension under @gates/@: @.json@. Spelled here
-- alone: the record's path, the name's length limit and the status
-- listing read it.
recordExtension :: FilePath
recordExtension = ".json"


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


-- | A process's standing: whether an identity names a process that is
-- running now. Its line of the process table (@\/proc\/\<pid\>\/stat@) is
-- there and carries its start ticks; a reused pid carries other ticks, so
-- it is gone. The supervisor's standing feeds a gate's liveness
-- ('Liveness').
data ProcessStanding
    = -- | The process is running.
      Live
    | -- | No process, or another process under the same pid.
      Gone
    deriving stock (Eq, Show)


-- | The launch record: what every gate command, and a session resuming
-- after a compaction, reads. The supervisor writes it once the command
-- runs, and again when the command has exited.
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
    -- ^ The header's write: when the supervisor wrote the log's first
    -- line, before the command started.
    , tree :: TreeState
    -- ^ The working tree at launch.
    , exited :: Maybe Exited
    -- ^ 'Nothing' while the command runs.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Launched


instance FromJSON Launched


-- | How the command ended, written by the supervisor into the record;
-- also @gate run@'s own report; 'exitedExit' gives its exit.
data Exited = Exited
    { at :: UTCTime
    -- ^ When the supervisor saw it exit.
    , code :: Int
    -- ^ Its exit code, as the shell's @$?@ shows it: 0 to 255, a
    -- command killed by a signal as 128 plus the signal's number.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Exited


instance FromJSON Exited


-- | The record's file: version 1, then the record's fields as its JSON
-- form has them. From a fresh record the file reads
-- @{"version":1,"name":"build",...,"exited":null}@. A record whose
-- generic encoding is not an object cannot happen (a record's generic
-- encoding is always one), so that case is a bug trap, not a file.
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


-- | A gate named on the command line (@wait@, @log@ and @forget@ take
-- @NAME@), and where its record is.
data NamedGate = NamedGate
    { name :: GateName
    -- ^ The gate's name.
    , recordFile :: FilePath
    -- ^ The record's path ('AgentSessionTools.Gate.recordPath').
    }
    deriving stock (Eq, Show)


-- | A gate's liveness: whether it is running, passed, failed or vanished,
-- read by @wait@ and @status@ alike from the supervisor's standing
-- ('ProcessStanding'), the log's last line and the record's exit.
data Liveness
    = -- | The supervisor is live and the log has no @EXIT=@ line yet.
      Running
    | -- | The log ends in @EXIT=0@, or the record says the command
      -- exited 0.
      Passed
    | -- | The log ends in @EXIT=\<n\>@, or the record says the command
      -- exited n: the code.
      Failed NonZeroExit
    | -- | The supervisor is gone, the log has no @EXIT=@ line and the
      -- record holds no exit.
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
    -- ^ The gate's liveness when the wait ended.
    , elapsed :: Seconds
    -- ^ Since the launch record's start.
    , logTail :: [Text]
    -- ^ The last 'tailLength' lines of the log, so a red is readable
    -- without a second command.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Waited


-- | How many lines a report's tail holds: 20, enough for a compiler's
-- error and the lines that led to it.
tailLength :: Int
tailLength = 20


-- | Passed is done; failed and vanished are the subject failing; running
-- is not finished: the bound elapsed, and the next call resumes.
waitedExit :: Waited -> Exit
waitedExit waited = case waited.liveness of
    Running -> NotFinished
    Passed -> Done
    Failed _ -> SubjectFailed
    Vanished -> SubjectFailed


-- | One line of @gate status@.
data GateStatusLine = GateStatusLine
    { name :: GateName
    -- ^ The gate's name.
    , liveness :: Liveness
    -- ^ Its liveness now.
    , lastLine :: Text
    -- ^ The log's last line; empty when the log could not be used.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GateStatusLine


-- | Every gate with a record, in name order.
newtype GateStatusReport = GateStatusReport
    { gates :: [GateStatusLine]
    -- ^ One per record under @gates/@; none when there is no record.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GateStatusReport


-- | A listing with a running gate is not finished (the agent waits);
-- any other listing is done.
gateStatusExit :: GateStatusReport -> Exit
gateStatusExit report
    | any ((== Running) . (.liveness)) report.gates = NotFinished
    | otherwise = Done


-- | A gate's log, whole.
data GateLogReport = GateLogReport
    { name :: GateName
    -- ^ The gate's name.
    , logPath :: FilePath
    -- ^ The log's path.
    , text :: Text
    -- ^ The log as it is on disk: the header, the command's output, and
    -- the @EXIT=@ line once the command has exited.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GateLogReport


-- | A log printed is done.
gateLogExit :: GateLogReport -> Exit
gateLogExit _ = Done


-- | What @gate forget@ removed.
data Forgotten = Forgotten
    { name :: GateName
    -- ^ The gate's name.
    , removed :: [FilePath]
    -- ^ The record and the log, whichever were there.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Forgotten


-- | A record forgotten is done.
forgottenExit :: Forgotten -> Exit
forgottenExit _ = Done
