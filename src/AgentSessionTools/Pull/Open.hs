{- | @agent-session-tools pr open@: a pull request opened from the
current branch into a base only after the pre-checks, and read back
after. The facts are read in order (the body file; @HEAD@ and its
branch; where the branch stands on the remote and what is open from it,
when there is a branch), the plan decided by
'AgentSessionTools.Pull.Internal.Prechecks.openPlan' with every refusal
at once, the pull request opened through 'PullWrites' (which sends
nothing under @--dry-run@ and answers the request), then read back,
compared with the plan and its body saved. No clock is read. The
types are "AgentSessionTools.Pull.Types", the errors
"AgentSessionTools.Pull.Failure".
-}
module AgentSessionTools.Pull.Open
    ( OpenInput (..)
    , openPull
    ) where

import Control.Monad.Trans.Except (runExceptT)
import Data.List.NonEmpty (NonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files)
import AgentSessionTools.Git (Git, branchStanding, currentBranch, headSha)
import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, createPull)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listOpenPullsFrom)
import AgentSessionTools.GitHub.Pull (NewPull (..), PullHead (..), PullRequest (..), Title (unTitle))
import AgentSessionTools.GitHub.Types (Branch, Readiness, Repository, Sha)
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks (BranchFacts (..), OpenFacts (..), openPlan)
import AgentSessionTools.Pull.Internal.Read (orFail, readBackAgainst, readBodyFile, saveBody, written)
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..))
import AgentSessionTools.Pull.State (pullStateFile)
import AgentSessionTools.Pull.Types (OpenRefusal, PullOpenReport (..))
import AgentSessionTools.State (StateDir)


-- | What @open@ reads, checks and posts.
data OpenInput = OpenInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , root :: FilePath
    -- ^ The checkout root, whose @HEAD@ and branch are read.
    , title :: Title
    -- ^ The title, parsed at the command line.
    , bodyFile :: FilePath
    -- ^ The file holding the body.
    , base :: Branch
    -- ^ The base branch, @--base@ or the profile's default.
    , readiness :: Readiness
    -- ^ Open it as a draft, or ready.
    , terms :: [Term]
    -- ^ Every private term, the profiles' and the held ones.
    , stateDir :: StateDir
    -- ^ The state dir, where the read-back's body is saved as
    -- @pulls/\<pr\>.json@ under the number GitHub gave.
    }
    deriving stock (Eq, Show)


-- | Open the pull request: the body file read, @HEAD@ and its branch
-- read, the branch's standing and the open pull requests from it read
-- when there is a branch; every refusal at once ('OpenRefusal'), nothing
-- written; else the post, the read-back (compared on the state, the
-- head, the base, the title, the body and the readiness planned), the
-- body saved verbatim and 'Opened'; under @--dry-run@, 'WouldOpen' with
-- the request. A 'PullError' when a read, the write, the read-back or
-- the state file failed.
openPull
    :: (Pulls :> es, PullWrites :> es, Git :> es, Files :> es, Log :> es)
    => OpenInput -> Eff es (Either PullError (Either (NonEmpty OpenRefusal) PullOpenReport))
openPull input = runExceptT $ do
    file <- readBodyFile input.bodyFile
    commit <- orFail PullGitFailed $ headSha input.root
    branch <- orFail PullGitFailed $ currentBranch input.root
    facts <- traverse (branchFacts commit) branch
    let planned =
            OpenFacts
                { title = input.title
                , file
                , base = input.base
                , readiness = input.readiness
                , headSha = commit
                , branch = facts
                }
    case openPlan input.terms planned of
        Left refusals -> pure $ Left refusals
        Right new ->
            orFail PullWrite (createPull input.repository new) >>= \case
                NotSent request -> pure $ Right $ WouldOpen request
                Posted created -> do
                    pull <- readBackAgainst input.repository created.number [] $ expected new commit
                    saveBody (pullStateFile input.stateDir created.number) pull
                    pure $ Right $ Opened $ written pull
  where
    branchFacts commit name = do
        standing <- orFail PullGitFailed $ branchStanding input.root name commit
        openFrom <- orFail PullRead $ listOpenPullsFrom input.repository name input.base
        pure BranchFacts {name, standing, openFrom}
    -- The plan: open, the branch at HEAD's commit, the base, the title
    -- and the body as sent, the readiness asked for.
    expected :: NewPull -> Sha -> Expected
    expected new sha =
        Expected
            { head = Just PullHead {branch = new.head, sha}
            , base = Just new.base
            , title = Just new.title.unTitle
            , body = Just new.body
            , readiness = new.readiness
            }
