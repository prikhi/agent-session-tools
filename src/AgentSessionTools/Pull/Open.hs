{- | @agent-session-tools pr open@: a pull request opened from the
current branch into a base only after the pre-checks, and read back
after. The facts are read in order: the body file; @HEAD@ and its
branch; on a branch, where it stands on the remote, what is open from
it, and whether a body of that was saved here; with scratch patterns,
the merge base of @HEAD@ with
@origin/\<base\>@ and, when there is one, the files @HEAD@ adds
against it. The plan is
'AgentSessionTools.Pull.Internal.Prechecks.openPlan', every refusal at
once; the base is decided by 'openBase'. The types are
"AgentSessionTools.Pull.Types", the errors "AgentSessionTools.Pull.Failure".
-}
module AgentSessionTools.Pull.Open
    ( OpenInput (..)
    , openPull
    , openBase
    ) where

import Control.Applicative ((<|>))
import Control.Monad.Trans.Except (runExceptT)
import Data.List.NonEmpty (NonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files)
import AgentSessionTools.Git (Git, addedFilesSince, branchStanding, currentBranch, defaultBaseRef, headSha, mergeBase)
import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, createPull)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listOpenPullsFromHead)
import AgentSessionTools.GitHub.Pull (NewPull (..), PullHead (..), PullRequest (..), PullState (..), Title (unTitle))
import AgentSessionTools.GitHub.Types (Branch, Readiness, Repository, Sha)
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks
    ( BranchAdds (..)
    , BranchFacts (..)
    , OpenFacts (..)
    , OpenFromHead (..)
    , openPlan
    )
import AgentSessionTools.Pull.Internal.Read
    ( orFail
    , readBackAgainst
    , readBodyFile
    , readSavedBody
    , saveBody
    , writtenPull
    )
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..))
import AgentSessionTools.Pull.State (pullStateFile)
import AgentSessionTools.Pull.Types (OpenRefusal, PullOpenReport (..))
import AgentSessionTools.ScratchFiles (ScratchPattern)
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
    -- ^ The base branch, @--base@ or the profile's default ('openBase').
    , readiness :: Readiness
    -- ^ Open it as a draft, or ready.
    , terms :: [Term]
    -- ^ Every private term: every profile's, and the ones built into the
    -- tool ('AgentSessionTools.Private.heldTerms').
    , stateDir :: StateDir
    -- ^ The state dir, where the read-back's body is saved as
    -- @pulls/\<pr\>.json@ under the number GitHub gave.
    , scratch :: [ScratchPattern]
    -- ^ The scratch patterns of the profile in use; empty when it has no
    -- @[scratch]@ table, and then the files the branch adds are not read.
    }
    deriving stock (Eq, Show)


-- | Open the pull request. The outcomes: every 'OpenRefusal' at once,
-- nothing written (the inner @Left@); 'Opened' after the post, the
-- read-back and the save (the inner @Right@); 'OpenNotSent' with the
-- request under @--dry-run@; a 'PullError' when a read, the write, the
-- read-back or the state file failed (the outer @Left@).
openPull
    :: (Pulls :> es, PullWrites :> es, Git :> es, Files :> es, Log :> es)
    => OpenInput -> Eff es (Either PullError (Either (NonEmpty OpenRefusal) PullOpenReport))
openPull input = runExceptT $ do
    decoded <- readBodyFile input.bodyFile
    commit <- orFail PullGitFailed $ headSha input.root
    -- Nothing when HEAD is detached.
    branch <- orFail PullGitFailed $ currentBranch input.root
    onBranch <- traverse (branchFacts commit) branch
    branchAdds <- if null input.scratch then pure (AddedSince []) else readBranchAdds
    let facts =
            OpenFacts
                { title = input.title
                , decoded
                , base = input.base
                , readiness = input.readiness
                , headSha = commit
                , branch = onBranch
                , branchAdds
                }
    case openPlan input.terms input.scratch facts of
        Left refusals -> pure $ Left refusals
        Right new ->
            orFail PullWriteFailed (createPull input.repository new) >>= \case
                NotSent request -> pure $ Right OpenNotSent {request}
                Posted created -> do
                    pull <- readBackAgainst input.repository created.number (expected new commit) Nothing
                    saveBody (pullStateFile input.stateDir created.number) pull
                    pure $ Right $ Opened $ writtenPull pull
  where
    -- The files HEAD adds against its merge base with the base the open
    -- targets, origin/<base>; with no merge base nothing is listed, since
    -- the branch's files cannot be told from the base's.
    readBranchAdds =
        orFail PullGitFailed (mergeBase input.root $ defaultBaseRef $ Just input.base) >>= \case
            Nothing -> pure $ NoMergeBaseWith input.base
            Just forkPoint -> AddedSince <$> orFail PullGitFailed (addedFilesSince input.root $ Just forkPoint)
    branchFacts commit name = do
        standing <- orFail PullGitFailed $ branchStanding input.root name commit
        listed <- orFail PullReadFailed $ listOpenPullsFromHead input.repository name input.base
        openFrom <- traverse withSavedBody listed
        pure BranchFacts {name, standing, openFrom}
    -- The state file of a pull request already open, read so the
    -- refusal can name the next command.
    withSavedBody pull = OpenFromHead pull <$> readSavedBody (pullStateFile input.stateDir pull.number)
    -- What the read-back must show: open, the head as the branch (a
    -- 'Branch' on the request) at HEAD's commit (a 'PullHead' on the
    -- reply), the base, the title and the body as sent, the readiness
    -- asked for; the write's own reply is not compared (the Nothing above).
    expected :: NewPull -> Sha -> Expected
    expected new sha =
        Expected
            { state = Open
            , head = Just PullHead {branch = new.head, sha}
            , base = Just new.base
            , title = Just new.title.unTitle
            , body = Just new.body
            , readiness = new.readiness
            }


-- | The base branch the open merges into: @--base B@ when given, else
-- the profile's @default-base@, else 'Nothing' (a usage stop in the
-- wiring). From no flag and a profile default of @main@ it is @main@.
openBase :: Maybe Branch -> Maybe Branch -> Maybe Branch
openBase given profileDefault = given <|> profileDefault
