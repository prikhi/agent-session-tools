{-# LANGUAGE TypeFamilies #-}

{- | Pushing a branch to @origin@ through git: the one write of git's
that reaches GitHub, kept apart from the "AgentSessionTools.Git" reads
and local writes, so a command that holds 'AgentSessionTools.Git.Git'
cannot push. Two interpreters: git's, over the 'Process' effect, and the
one @--dry-run@ installs, which runs nothing and answers as a push git
took; 'runGitPushFor' picks one by the mode. The push's arguments are
'pushArguments', and a report's 'PushRequest' prints as the same push
('pushCommand'); the requests it makes of GitHub are
'pushBranchRequests'.
-}
module AgentSessionTools.Git.Push
    ( GitPush (..)
    , pushBranch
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

import AgentSessionTools.Git.Failure (GitFailure (..))
import AgentSessionTools.Git.Internal.Output (GitWriteExit (..), unpromptedEnvironment, writeAnswer)
import AgentSessionTools.GitHub.Types (Branch (unBranch), NextCommand)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.GitNextCommand (gitNextCommand)
import AgentSessionTools.Process (Argv (..), Process, runProgramIn)


-- | The push of a branch to GitHub through git.
data GitPush :: Effect where
    -- | Push a branch to @origin@ under its own name.
    PushBranch :: FilePath -> Branch -> GitPush m (Either GitFailure GitWriteExit)


type instance DispatchOf GitPush = Dynamic


-- | Push the branch to @origin@ under its own name from the directory's
-- worktree, never forced, git's own terminal prompt off and no terminal
-- on stdin (ssh or an askpass program may still prompt), the hooks run
-- (the pre-push hook among them). A write:
-- 'AgentSessionTools.Git.Failure.GitUnavailable' is its one failure, and
-- git or the remote declining it is an answer, not a failure; git's
-- answer naming the remote ref it updated is the push's read-back.
pushBranch :: (GitPush :> es) => FilePath -> Branch -> Eff es (Either GitFailure GitWriteExit)
pushBranch root branch = send $ PushBranch root branch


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
-- the remote would take only by force is refused (@git-push(1)@). From
-- @topic@ they are @push origin refs/heads/topic:refs/heads/topic@.
pushArguments :: Branch -> [Text]
pushArguments branch = pushWords <> [pushRefspec branch]


-- | The push as a command a session could run in the worktree, its
-- refspec quoted. From @\/wt@ and @topic@ it is
-- @git -C \'\/wt\' push origin \'refs\/heads\/topic:refs\/heads\/topic\'@.
pushCommand :: PushRequest -> NextCommand
pushCommand request = gitNextCommand request.worktree pushWords [pushRefspec request.branch]


-- | The push's words before its refspec.
pushWords :: [Text]
pushWords = ["push", "origin"]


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
        fmap writeAnswer . first GitUnavailable
            <$> runProgramIn
                unpromptedEnvironment
                Argv {program = "git", arguments = "-C" : T.pack root : pushArguments branch}


-- | Run nothing and answer 'WriteTaken', as a push git took would: the
-- interpreter @--dry-run@ installs, so the command runs its reads and its
-- report, which carries the push it would have made, with nothing sent.
runGitPushDryRun :: Eff (GitPush : es) a -> Eff es a
runGitPushDryRun = interpret_ $ \case
    PushBranch _ _ -> pure $ Right WriteTaken


-- | The requests one 'pushBranch' makes of GitHub: one program run that
-- reaches the remote, whatever HTTP requests the transport makes; none
-- under 'runGitPushDryRun'.
pushBranchRequests :: Int
pushBranchRequests = 1
