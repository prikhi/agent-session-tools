{- | Why a @pr@ command stops: why @open@, @ready@, @body@ and @files@
could not read, write or read back ('PullError'), with the exit
function beside it, and the next commands a stop line names, spelled
in full with no placeholder (@pr body N FILE@ and @pr body N
--current@ under the profile the command named). The refusal sums,
each with its exit function beside it, are
"AgentSessionTools.Pull.Types".
-}
module AgentSessionTools.Pull.Failure
    ( -- * Errors
      PullError (..)
    , pullErrorExit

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
    | -- | The write failed, or GitHub refused it: when GitHub refused it
      -- nothing was written; when the call failed, the write may still
      -- have landed.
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


-- | A GitHub read's failure through 'apiFailureExit'. A write GitHub
-- itself refused is 'Refused', as a pre-check's refusal is, since
-- nothing was written: a 401 or 403 ('Challenged', the token's scope),
-- a 409 or 422 ('Rejected', the write as it stood, through
-- 'apiFailureExit'), or a mutation GitHub answered with errors
-- ('GraphQLErrors': a draft that stopped being one between the search
-- and the mutation, say). A write that could not be made goes through
-- 'apiFailureExit', since it may have landed. A read-back that differs
-- is 'ReadBackDiffers'. A git read the tool could not make is
-- unreachable. A body file that is not there is the caller's to fix (a
-- usage error); one the tool could not read is unreachable. A state
-- file the tool could not use is unreachable.
pullErrorExit :: PullError -> Exit
pullErrorExit = \case
    PullReadFailed failure -> apiFailureExit failure
    PullWriteFailed Challenged -> Refused
    PullWriteFailed (GraphQLErrors _) -> Refused
    PullWriteFailed failure -> apiFailureExit failure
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
pullBodyNext profile number file = pullCommandNext profile ["body", numberText number, quoted $ T.pack file]


-- | The next command that reads the body and saves it:
-- @agent-session-tools pr body N --current@, under the profile when
-- one was named.
pullBodyCurrentNext :: Maybe ProfileName -> PullNumber -> NextCommand
pullBodyCurrentNext profile number = pullCommandNext profile ["body", numberText number, "--current"]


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
