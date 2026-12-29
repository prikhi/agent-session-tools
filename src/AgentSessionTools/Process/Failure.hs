{- | Why a program gave no answer: 'ProcessFailure' (the program not
found, not started, its log file unopened, or its line of the process
table unread), with the record each reason carries and its one line
('describeProcessFailure'). Re-exported by "AgentSessionTools.Process".
-}
module AgentSessionTools.Process.Failure
    ( ProcessFailure (..)
    , ProgramNotStartedData (..)
    , LogFileUnopenedData (..)
    , describeProcessFailure
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Files (FileProblem, describeFileProblem)


-- | Why a program gave no answer.
data ProcessFailure
    = -- | The program is not installed, or not on the PATH.
      ProgramNotFound FilePath
    | -- | The program could not be started for another reason.
      ProgramNotStarted ProgramNotStartedData
    | -- | The child's log file could not be opened for it.
      LogFileUnopened LogFileUnopenedData
    | -- | The child started, but its line of the process table could not
      -- be read: why. The causes are a child with no pid (a detached
      -- child that exited at once, or the child of a logged run
      -- ('runLogged') already reaped), a read of its
      -- @\/proc\/\<pid\>\/stat@ line that failed, and a line that carries
      -- no start ticks.
      ChildIdentityUnread Text
    deriving stock (Eq, Show, Generic)


instance ToJSON ProcessFailure


-- | A program that could not be started, and why.
data ProgramNotStartedData = ProgramNotStartedData
    { program :: FilePath
    -- ^ The program.
    , why :: Text
    -- ^ The system's short description.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ProgramNotStartedData


-- | A log file that could not be opened, and why.
data LogFileUnopenedData = LogFileUnopenedData
    { path :: FilePath
    -- ^ The log file.
    , problem :: FileProblem
    -- ^ Why it could not be opened.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON LogFileUnopenedData


-- | One line: what failed, and the next step where there is one.
describeProcessFailure :: ProcessFailure -> Text
describeProcessFailure = \case
    ProgramNotFound program -> T.pack program <> " is not installed or not on the PATH; install it"
    ProgramNotStarted failure -> T.pack failure.program <> " could not be started: " <> failure.why
    LogFileUnopened failure ->
        "the log file " <> T.pack failure.path <> " could not be opened: " <> describeFileProblem failure.problem
    ChildIdentityUnread why -> "the child's process-table line could not be read: " <> why
