{-# LANGUAGE TypeFamilies #-}

{- | Pushing a branch to @origin@ through git: the one write of git's
that reaches GitHub, kept apart from the "AgentSessionTools.Git" reads
and local writes, so a command that holds 'AgentSessionTools.Git.Git'
cannot push. Two interpreters: git's, over the 'Process' effect, and the
one @--dry-run@ installs, which runs nothing and answers as a push git
took; 'runGitPushFor' picks one by the mode. The push's arguments are
'pushArguments', its answer read by
'AgentSessionTools.Git.Internal.Answer.pushAnswer', and a report's
'PushRequest' prints as the same push ('pushCommand'); why a push could
not be made is 'GitPushFailure', with its line and its exit beside it;
the requests it makes of GitHub are 'pushBranchRequests'.
-}
module AgentSessionTools.Git.Push
    ( GitPush (..)
    , pushBranch
    , PushAnswer (..)
    , PushDeclinedData (..)
    , GitPushFailure (..)
    , describeGitPushFailure
    , gitPushFailureExit
    , PushRequest (..)
    , pushArguments
    , pushCommand
    , runGitPushFor
    , runGitPushProcess
    , runGitPushDryRun
    , pushBranchRequests
    ) where

import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git.Internal.Answer
    ( PushAnswer (..)
    , PushDeclinedData (..)
    , pushAnswer
    , unpromptedEnvironment
    )
import AgentSessionTools.GitHub.Types (Branch (unBranch), NextCommand)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.GitNextCommand (gitNextCommand)
import AgentSessionTools.Process (Argv (..), Process, ProcessFailure, describeProcessFailure, runProgramIn)


-- | The push of a branch to GitHub through git.
data GitPush :: Effect where
    -- | Push a branch to @origin@ under its own name.
    PushBranch :: FilePath -> Branch -> GitPush m (Either GitPushFailure PushAnswer)


type instance DispatchOf GitPush = Dynamic


-- | Push the branch to @origin@ under its own name from the directory's
-- worktree, never forced and with no tag, git's own terminal prompt off
-- and no terminal on stdin (ssh or an askpass program may still prompt),
-- the hooks run (the pre-push hook among them). A write:
-- 'PushUnavailable' is its one failure, and git or the remote declining
-- it is an answer, not a failure; git's @--porcelain@ line for the ref,
-- read for its flag (@git-push(1)@, OUTPUT), is the push's read-back.
pushBranch :: (GitPush :> es) => FilePath -> Branch -> Eff es (Either GitPushFailure PushAnswer)
pushBranch root branch = send $ PushBranch root branch


-- | Why a push could not be made: git could not be run for it, the
-- process failure that says why.
newtype GitPushFailure = PushUnavailable {processFailure :: ProcessFailure}
    deriving stock (Eq, Show, Generic)


instance ToJSON GitPushFailure


-- | One line: why git could not run the push, the process failure's own
-- line.
describeGitPushFailure :: GitPushFailure -> Text
describeGitPushFailure = \case
    PushUnavailable failure -> describeProcessFailure failure


-- | A push git could not run is a write the tool could not make, as a
-- git that could not run for a read is.
gitPushFailureExit :: GitPushFailure -> Exit
gitPushFailureExit = \case
    PushUnavailable _ -> Unreachable


-- | A push the run would make: the worktree it runs in and the branch.
data PushRequest = PushRequest
    { worktree :: FilePath
    -- ^ The worktree git runs in.
    , branch :: Branch
    -- ^ The branch pushed under its own name.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PushRequest


-- | The arguments of the push, after @git -C <root>@: the branch to
-- @origin@ under its own name, with no @+@ and no @--force@, so a push
-- the remote would take only by force is refused (@git-push(1)@);
-- @--no-follow-tags@ over a @push.followTags@ setting, which would send
-- the annotated tags the commits reach that no show named (@git-push(1)@,
-- @--[no-]follow-tags@); @--no-recurse-submodules@ over a
-- @push.recurseSubmodules@ setting, which would push the submodules'
-- commits no show named and no term check read (@git-push(1)@,
-- @--[no-]recurse-submodules@); and @--porcelain@, so the line for the
-- ref is read back ('AgentSessionTools.Git.Internal.Answer.pushAnswer').
-- From @topic@ they are @push --porcelain --no-follow-tags
-- --no-recurse-submodules origin refs/heads/topic:refs/heads/topic@.
pushArguments :: Branch -> [Text]
pushArguments branch = ["push", "--porcelain"] <> pushRest <> [pushRefspec branch]


-- | The push as a command a session could run in the worktree, its
-- refspec quoted, with no @--porcelain@ (the tool's read, not the
-- session's). From @\/wt@ and @topic@ it is
-- @git -C \'\/wt\' push --no-follow-tags --no-recurse-submodules origin
-- \'refs\/heads\/topic:refs\/heads\/topic\'@.
pushCommand :: PushRequest -> NextCommand
pushCommand request = gitNextCommand request.worktree ("push" : pushRest) [pushRefspec request.branch]


-- | The push's words after @push@ and before its refspec, the session's
-- and the tool's alike.
pushRest :: [Text]
pushRest = ["--no-follow-tags", "--no-recurse-submodules", "origin"]


-- | The branch under its own name on both sides. From @topic@ it is
-- @refs/heads/topic:refs/heads/topic@.
pushRefspec :: Branch -> Text
pushRefspec branch = local <> ":" <> local
  where
    local = "refs/heads/" <> branch.unBranch


-- | The interpreter the mode picks: git's under 'Post', the one that
-- runs nothing under 'DryRun'.
runGitPushFor :: (Process :> es) => WriteMode -> Eff (GitPush : es) a -> Eff es a
runGitPushFor = \case
    Post -> runGitPushProcess
    DryRun -> runGitPushDryRun


-- | The real push: @git -C <root> push ...@ ('pushArguments') in
-- 'unpromptedEnvironment', through the Process effect.
runGitPushProcess :: (Process :> es) => Eff (GitPush : es) a -> Eff es a
runGitPushProcess = interpret_ $ \case
    PushBranch root branch ->
        fmap (pushAnswer branch) . first PushUnavailable
            <$> runProgramIn
                unpromptedEnvironment
                Argv {program = "git", arguments = "-C" : T.pack root : pushArguments branch}


-- | Run nothing and answer 'PushTaken', as a push git took would: the
-- interpreter @--dry-run@ installs, so the command runs its reads and its
-- report, which carries the push it would have made, with nothing sent.
runGitPushDryRun :: Eff (GitPush : es) a -> Eff es a
runGitPushDryRun = interpret_ $ \case
    PushBranch _ _ -> pure $ Right PushTaken


-- | The requests one 'pushBranch' makes of GitHub: one program run that
-- reaches the remote, whatever HTTP requests the transport makes; none
-- under 'runGitPushDryRun'.
pushBranchRequests :: Int
pushBranchRequests = 1
