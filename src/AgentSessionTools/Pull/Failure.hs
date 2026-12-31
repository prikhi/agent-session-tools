{- | Why a @pr@ command stops: why @open@, @ready@, @body@ and @files@
could not read, write or read back ('PullError'), with the exit
function beside it, and the next commands a stop line or a report
names, spelled in full with no placeholder (@pr body N FILE@, @pr body
N --current@, @pr update N...@ and its dry run as JSON, @pr finish N@,
under the profile the command named).
@pr update@'s own error is in "AgentSessionTools.Pull.Update.Types",
and @pr finish@'s error and refusals in
"AgentSessionTools.Pull.Finish.Refusal". The refusal sums of @open@,
@ready@ and @body@, each with its exit function beside it, are
"AgentSessionTools.Pull.Types".
-}
module AgentSessionTools.Pull.Failure
    ( -- * Errors
      PullError (..)
    , pullErrorExit

      -- * Next commands
    , pullBodyNext
    , pullBodyCurrentNext
    , pullUpdateNext
    , pullUpdateSetNext
    , pullUpdateDryRunJsonNext
    , pullFinishNext
    ) where

import Data.Foldable (toList)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Git (GitFailure, gitFailureExit)
import AgentSessionTools.GitHub.Failure (ApiFailure, WriteFailureClass (..), apiFailureExit, writeFailureClass)
import AgentSessionTools.GitHub.Types (NextCommand (..), PullNumber, numberText)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Pull.Types (ReadBackField)
import AgentSessionTools.State (StateFailure)
import AgentSessionTools.Text (quoted)


-- | Why a @pr@ command failed; each constructor names the step that
-- failed and why.
data PullError
    = -- | A read of GitHub failed: the pull request, the listing, or the
      -- files.
      PullReadFailed ApiFailure
    | -- | The write failed; what GitHub did with it is its
      -- 'writeFailureClass': refused or not taken, nothing was written;
      -- unanswered, the write may have landed.
      PullWriteFailed ApiFailure
    | -- | The write landed and the pull request read back differs from
      -- the plan: every field that differs, in the comparison's order.
      ReadBackDiffered (NonEmpty ReadBackField)
    | -- | git gave no answer about the checkout.
      PullGitFailed GitFailure
    | -- | The body file could not be read.
      PullFileUnread FileFailure
    | -- | The state file could not be read or written.
      PullStateUnusable StateFailure
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'. A write's failure
-- by its 'writeFailureClass': one GitHub refused ('WriteRefused': a 401
-- or 403, a 409 or 422, or a mutation answered with errors, say a draft
-- that stopped being one between the search and the mutation) is
-- 'Refused', as a pre-check's refusal is, since nothing was written;
-- one GitHub would not take ('WriteNotTaken': the path not found, a
-- rate limit, a status the tool does not handle) goes through
-- 'apiFailureExit', a path GitHub does not have being the caller's to
-- fix; one GitHub did not answer ('WriteUnanswered') goes through
-- 'apiFailureExit' too, 'Unreachable', since the write may have landed.
-- A read-back that differs is 'ReadBackDiffers'. A git read the tool
-- could not make is unreachable. A body file that is not there is the
-- caller's to fix (a usage error); one the tool could not read is
-- unreachable. A state file the tool could not use is unreachable.
pullErrorExit :: PullError -> Exit
pullErrorExit = \case
    PullReadFailed failure -> apiFailureExit failure
    PullWriteFailed failure -> case writeFailureClass failure of
        WriteRefused -> Refused
        WriteNotTaken -> apiFailureExit failure
        WriteUnanswered -> apiFailureExit failure
    ReadBackDiffered _ -> ReadBackDiffers
    PullGitFailed failure -> gitFailureExit failure
    PullFileUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    PullStateUnusable _ -> Unreachable


-- | The next command that replaces the body from the file:
-- @agent-session-tools pr body N FILE@, under the profile when one was
-- named, the file in single quotes so a space in it runs as is.
pullBodyNext :: Maybe ProfileName -> PullNumber -> FilePath -> NextCommand
pullBodyNext profile number file =
    pullCommandNext profile ["body", numberText number, quoted $ T.pack file]


-- | The next command that reads the body and saves it:
-- @agent-session-tools pr body N --current@, under the profile when
-- one was named.
pullBodyCurrentNext :: Maybe ProfileName -> PullNumber -> NextCommand
pullBodyCurrentNext profile number = pullCommandNext profile ["body", numberText number, "--current"]


-- | The next command that brings the base into the pull request's
-- branch: @agent-session-tools pr update N@, under the profile when one
-- was named. From no profile and pull request 7 it is
-- @agent-session-tools pr update 7@.
pullUpdateNext :: Maybe ProfileName -> PullNumber -> NextCommand
pullUpdateNext profile number = pullUpdateSetNext profile $ pure number


-- | 'pullUpdateNext' over several pull requests:
-- @agent-session-tools pr update N...@, in the order given. From no
-- profile and pull requests 7 and 9 it is
-- @agent-session-tools pr update 7 9@.
pullUpdateSetNext :: Maybe ProfileName -> NonEmpty PullNumber -> NextCommand
pullUpdateSetNext profile numbers = pullCommandNext profile $ "update" : map numberText (toList numbers)


-- | The dry run of 'pullUpdateNext' with its report as JSON, which
-- merges, pushes and saves nothing (it fetches) and holds every show
-- whole:
-- @agent-session-tools pr update N --dry-run --json@, under the profile
-- when one was named. From no profile and pull request 7 it is
-- @agent-session-tools pr update 7 --dry-run --json@.
pullUpdateDryRunJsonNext :: Maybe ProfileName -> PullNumber -> NextCommand
pullUpdateDryRunJsonNext profile number = pullCommandNext profile ["update", numberText number, "--dry-run", "--json"]


-- | The next command that closes out a merged pull request in this
-- checkout: @agent-session-tools pr finish N@, under the profile when
-- one was named. From no profile and pull request 7 it is
-- @agent-session-tools pr finish 7@.
pullFinishNext :: Maybe ProfileName -> PullNumber -> NextCommand
pullFinishNext profile number = pullCommandNext profile ["finish", numberText number]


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
