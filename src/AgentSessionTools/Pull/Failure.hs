{- | Why a @pr@ command stops: why @open@, @ready@, @body@ and @files@
could not read, write or read back ('PullError'), with the exit
function beside it; the exit function of each refusal sum; and the next
commands a stop line names, whole (@pr body N FILE@ and @pr body N
--current@ under the profile the command named). The refusal sums are
"AgentSessionTools.Pull.Types".
-}
module AgentSessionTools.Pull.Failure
    ( -- * Errors
      PullError (..)
    , pullErrorExit

      -- * Refusal exits
    , pullOpenRefusalExit
    , pullReadyRefusalExit
    , pullBodyRefusalExit

      -- * Next commands
    , pullBodyNext
    , pullBodyCurrentNext
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Git (GitFailure, gitFailureExit)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), apiFailureExit)
import AgentSessionTools.GitHub.Types (NextCommand (..), PullNumber (..))
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Pull.Types (BodyRefusal, OpenRefusal, ReadBackField, ReadyRefusal)
import AgentSessionTools.State (StateFailure)
import AgentSessionTools.Text (quoted, showText)


-- | Why a @pr@ command failed; each constructor names the step that
-- failed and why.
data PullError
    = -- | A read of GitHub failed: the pull request, the listing, or the
      -- files.
      PullRead ApiFailure
    | -- | The write failed, or GitHub refused it; a refusal wrote
      -- nothing, a failure may have.
      PullWrite ApiFailure
    | -- | The write landed and the pull request read back differs from
      -- the plan: every field that differs, in the comparison's order.
      ReadBackMismatch (NonEmpty ReadBackField)
    | -- | git gave no answer about the checkout.
      PullGitFailed GitFailure
    | -- | The body file could not be read.
      PullFileUnread FileFailure
    | -- | The state file could not be read or written.
      PullStateUnusable StateFailure
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'. A write GitHub
-- itself refused is 'Refused' (a 403, 'Challenged': the token's scope;
-- a 409 or 422, 'Rejected': the write as it stood), as a pre-check's
-- refusal is, since nothing was written; a write that could not be
-- made goes through 'apiFailureExit', since it may have landed. A
-- read-back that differs is 'ReadBackDiffers'. A git read the tool
-- could not make is unreachable; a body file that is not there is the
-- call's to fix, one the tool could not read unreachable; a state file
-- the tool could not use is unreachable.
pullErrorExit :: PullError -> Exit
pullErrorExit = \case
    PullRead failure -> apiFailureExit failure
    PullWrite Challenged -> Refused
    PullWrite (Rejected _) -> Refused
    PullWrite failure -> apiFailureExit failure
    ReadBackMismatch _ -> ReadBackDiffers
    PullGitFailed failure -> gitFailureExit failure
    PullFileUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    PullStateUnusable _ -> Unreachable


-- | Every refusal exits 'Refused'.
pullOpenRefusalExit :: NonEmpty OpenRefusal -> Exit
pullOpenRefusalExit _ = Refused


-- | Every refusal exits 'Refused'.
pullReadyRefusalExit :: ReadyRefusal -> Exit
pullReadyRefusalExit _ = Refused


-- | Every refusal exits 'Refused'.
pullBodyRefusalExit :: NonEmpty BodyRefusal -> Exit
pullBodyRefusalExit _ = Refused


-- | Replace the pull request's body from the file:
-- @agent-session-tools pr body N FILE@, under the profile when one was
-- named, the file in single quotes so a space in it runs as is.
pullBodyNext :: Maybe ProfileName -> PullNumber -> FilePath -> NextCommand
pullBodyNext profile number file =
    pullCommandNext profile ["body", showText number.unPullNumber, quoted $ T.pack file]


-- | Read the pull request's body and save it:
-- @agent-session-tools pr body N --current@, under the profile when
-- one was named.
pullBodyCurrentNext :: Maybe ProfileName -> PullNumber -> NextCommand
pullBodyCurrentNext profile number = pullCommandNext profile ["body", showText number.unPullNumber, "--current"]


-- | A pr command as the agent runs it: the tool, @--profile NAME@ when
-- the command named one (the state dir is the profile's, so the next
-- command must name the same one; the name in single quotes through
-- 'quoted', so a name with a space runs as is), @pr@ and the words.
-- From the profile @example@ and the words @body 7 --current@ it is
-- @agent-session-tools --profile 'example' pr body 7 --current@.
pullCommandNext :: Maybe ProfileName -> [Text] -> NextCommand
pullCommandNext profile parts =
    NextCommand $
        T.unwords $
            ["agent-session-tools"]
                <> maybe [] (\named -> ["--profile", quoted named.unProfileName]) profile
                <> ["pr"]
                <> parts
