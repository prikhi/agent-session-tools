{- | The @doctor@ report: one line per check, in order, each saying where
it ran, what it cost and what it found; why a check did not run; what a
broken check found, with the command that mends or diagnoses it; and the
exit the report means, beside it.
-}
module AgentSessionTools.Doctor.Types
    ( DoctorReport (..)
    , DoctorLine (..)
    , DoctorCheck (..)
    , Ran (..)
    , Spent (..)
    , Result (..)
    , SkipReason (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , ProgramExitedData (..)
    , doctorExit
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitFailure)
import AgentSessionTools.GitHub.Types (NextCommand, NonZeroExit)
import AgentSessionTools.Process (ProgramNotStartedData)


-- | The seven lines, in check order.
newtype DoctorReport = DoctorReport
    { lines :: [DoctorLine]
    -- ^ One per check, in the checks' order.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorReport


-- | One doctor line; every line says where it ran and what it cost.
data DoctorLine = DoctorLine
    { check :: DoctorCheck
    -- ^ Which check.
    , ran :: Ran
    -- ^ Where it ran.
    , spent :: Spent
    -- ^ What it cost; 0 for a check that did not run.
    , result :: Result
    -- ^ What it found.
    , note :: Maybe Text
    -- ^ What the check found when there is something to show: a
    -- program's version, the profile's name, the state dir, the gate log
    -- dir.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorLine


-- | The checks, in order; the gate log dir check runs only when the
-- state dir check runs and the profile has a @[gate]@ table.
data DoctorCheck
    = -- | A profile matches the checkout's origin.
      ProfileMatchesOrigin
    | -- | gh is logged in to github.com.
      GhLoggedIn
    | -- | gh prints a token.
      TokenReadable
    | -- | The state dir takes a file.
      StateDirWritable
    | -- | git answers @--version@.
      GitPresent
    | -- | gh answers @--version@.
      GhPresent
    | -- | The gate log dir, the profile's @[gate] log-dir@ plus
      -- @agent-session-tools/\<profile\>/\<checkout-key\>/@, can be
      -- created and takes a file.
      GateLogDirWritable
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON DoctorCheck


-- | Where a check ran.
data Ran
    = -- | On this machine only.
      Local
    | -- | One request to GitHub.
      AtGitHub
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON Ran


-- | What a check cost.
newtype Spent = Milliseconds {unMilliseconds :: Int}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | A check's outcome; Broken exits 1.
data Result
    = -- | The check passed.
      Ok
    | -- | The check did not run: why.
      Skip SkipReason
    | -- | The check failed: what, and what to do.
      Broken DoctorFailure
    deriving stock (Eq, Show, Generic)


instance ToJSON Result


-- | Why a check did not run.
data SkipReason
    = -- | The state dir and gate log dir checks need a profile.
      NoProfileForOrigin
    | -- | The login and token checks need gh.
      GhMissing
    | -- | The login and token checks need gh, and gh is installed but did
      -- not answer @--version@: it could not be started, or it exited
      -- nonzero; the gh present line says which.
      GhCouldNotStart
    | -- | The profile, state dir and gate log dir checks need git.
      GitMissing
    | -- | The state dir and gate log dir checks need the profile line,
      -- and that line is broken: the origin could not be read.
      ProfileLineBroken
    | -- | The gate log dir check needs a @[gate]@ table in the profile.
      NoGateTable
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON SkipReason


-- | What failed and what to do.
data DoctorFailure = DoctorFailure
    { reason :: DoctorFailureReason
    -- ^ What failed.
    , next :: NextCommand
    -- ^ The command that mends it, or diagnoses it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorFailure


-- | The ways a check fails.
data DoctorFailureReason
    = -- | No profile names the checkout's repository: the origin as the
      -- checkout spells it.
      OriginMatchesNoProfile Text
    | -- | The checkout's origin could not be read: the current directory
      -- is in no checkout, the checkout has no @origin@, or git failed
      -- some other way; why, as git said it.
      OriginUnreadable GitFailure
    | -- | @gh auth status@ exited nonzero.
      NotLoggedIn
    | -- | gh printed no token.
      TokenUnreadable
    | -- | A dir refused a probe file: the dir; the line's check says
      -- which dir.
      DirNotWritable FilePath
    | -- | git or gh is not installed: which.
      ProgramMissing Text
    | -- | git or gh is installed but exited nonzero on @--version@: which,
      -- the code, and the first line of its stderr.
      ProgramExited ProgramExitedData
    | -- | git or gh is installed but could not be started: which, and the
      -- system's reason.
      ProgramNotStartable ProgramNotStartedData
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorFailureReason


-- | A program that exited nonzero on @--version@.
data ProgramExitedData = ProgramExitedData
    { program :: Text
    -- ^ Which program: @git@ or @gh@.
    , code :: NonZeroExit
    -- ^ Its exit code.
    , line :: Text
    -- ^ The first line of its stderr; empty when it wrote none.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ProgramExitedData


-- | Done when no line is broken; the subject failed when one is.
doctorExit :: DoctorReport -> Exit
doctorExit report
    | any (isBroken . (.result)) report.lines = SubjectFailed
    | otherwise = Done
  where
    isBroken = \case
        Broken _ -> True
        Ok -> False
        Skip _ -> False
