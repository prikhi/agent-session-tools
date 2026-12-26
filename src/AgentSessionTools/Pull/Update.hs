{- | @agent-session-tools pr update@: the base brought into each pull
request's branch by a local merge in the pull request's own worktree,
only after what the base gained at that exact tip was shown. The run:
the pull requests (the numbers given, else the signed-in user's open
ones), each one's branches and merge state read; the worktrees, each
pull request's read; every pre-check, every refusal at once, before any
write; the skip of a merge state the run does not act on; one fetch of
every base and head left; then per pull request the step
'AgentSessionTools.Pull.Internal.Update.updateStep' decides: stop with
no merge base, push a merge made before, nothing, merge the remote head
then the base and push, or show what the base gained and save it with
the two tips (@updates/\<pr\>.json@). A failure after a write names
every write made so far. The types are
"AgentSessionTools.Pull.Update.Types", the state file
"AgentSessionTools.Pull.State".
-}
module AgentSessionTools.Pull.Update
    ( UpdateInput (..)
    , updatePulls
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT, throwE)
import Control.Monad.Trans.State.Strict (StateT, evalStateT, get, modify')
import Data.Bifunctor (first)
import Data.List (nub, partition, sort, sortOn)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Effectful (Eff, (:>))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (Files)
import AgentSessionTools.Git
    ( Git
    , GitWriteExit (..)
    , changedNames
    , diffHunks
    , fetchBranches
    , fileAt
    , headSha
    , isAncestor
    , mergeBaseOf
    , mergeRemote
    , partialCommitBlock
    , pushBranch
    , rangeCommits
    , remoteTip
    , statusRows
    , worktrees
    )
import AgentSessionTools.GitHub.Activity (PullBranches (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity, getBranches)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullSummary (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository, Sha)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (Definition)
import AgentSessionTools.Pull.Internal.Update
    ( GainedFacts (..)
    , MergeStop (..)
    , StepFacts (..)
    , UpdateCandidate (..)
    , UpdateStep (..)
    , WorktreeFacts (..)
    , baseGained
    , definitionFiles
    , fetchedBranches
    , isActedOn
    , mergeStopped
    , updateRefusals
    , updateStep
    , worktreeOf
    )
import AgentSessionTools.Pull.State (SavedShow (..), updateStateCodec, updateStateFile)
import AgentSessionTools.Pull.Update.Types
    ( AfterWritesData (..)
    , BaseGained
    , MergeRanData (..)
    , NoMergeBaseData (..)
    , PullUpdateError (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RefusedPull
    , ShownData (..)
    , UpdateFailure (..)
    , UpdateOutcome (..)
    , UpdateWrite (..)
    , UpdatedData (..)
    )
import AgentSessionTools.RulePaths (RulePath)
import AgentSessionTools.State (StateDir, readState, writeState)


-- | What @update@ reads, writes and keeps.
data UpdateInput = UpdateInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , root :: FilePath
    -- ^ The checkout root, from which the worktrees are listed and the
    -- fetch runs.
    , numbers :: [PullNumber]
    -- ^ The pull requests, each once in number order whatever the order
    -- or the repeats given; none means the signed-in user's open pull
    -- requests of the repository, through one search.
    , rulePaths :: Maybe [RulePath]
    -- ^ The profile's @[repository] rule-paths@, if it has the key.
    , definitions :: Maybe [Definition]
    -- ^ The profile's @[repository] definitions@, if it has the key.
    , stateDir :: StateDir
    -- ^ The state dir, where @updates/\<pr\>.json@ lives.
    }
    deriving stock (Eq, Show)


-- | A pull request left after the skip: its number, its branches and
-- its worktree.
data Acting = Acting
    { number :: PullNumber
    -- ^ Its number.
    , branches :: PullBranches
    -- ^ Its branches as GitHub read them.
    , worktree :: FilePath
    -- ^ The worktree holding its head branch.
    }


-- | The run after the fetch: the writes made so far, newest first, over
-- the run's error.
type AfterFetch es = StateT [UpdateWrite] (ExceptT PullUpdateError (Eff es))


-- | Update the pull requests. The outcomes: every 'RefusedPull' at once,
-- nothing written (the inner @Left@); the report, one entry per pull
-- request (the inner @Right@); a 'PullUpdateError' when a read failed,
-- before any write or after one, the writes named (the outer @Left@).
updatePulls
    :: (Activity :> es, Pulls :> es, Git :> es, Files :> es, Log :> es)
    => UpdateInput -> Eff es (Either PullUpdateError (Either (NonEmpty RefusedPull) PullUpdateReport))
updatePulls input = runExceptT $ do
    numbers <- case input.numbers of
        [] -> sort . map (.number) <$> beforeWrites UpdateGitHubUnread (listMyOpenPulls input.repository)
        given -> pure $ nub $ sort given
    let readBranches number = (number,) <$> beforeWrites UpdateGitHubUnread (getBranches input.repository number)
    branchesRead <- traverse readBranches numbers
    listed <- beforeWrites UpdateGitFailed $ worktrees input.root
    candidates <- traverse (candidateOf listed) branchesRead
    case updateRefusals candidates of
        Just refusals -> pure $ Left refusals
        Nothing -> do
            let (acted, skipped) = partition (isActedOn . (.branches.mergeState)) candidates
                skips = [PullUpdated {number = one.number, outcome = Skipped one.branches.mergeState} | one <- skipped]
                acting =
                    [ Acting {number, branches, worktree = facts.path}
                    | UpdateCandidate {number, branches, worktree = Just facts} <- acted
                    ]
            done <- case nonEmpty acting of
                Nothing -> pure []
                Just some -> do
                    let fetched = fetchedBranches $ fmap (.branches) some
                    beforeWrites UpdateGitFailed $ fetchBranches input.root fetched
                    evalStateT (traverse (updateOne input) acting) [FetchRan fetched]
            pure $ Right PullUpdateReport {pulls = sortOn (.number) $ skips <> done}
  where
    -- A pre-check's facts: the worktree holding the head branch, its
    -- status rows and what is in progress there.
    candidateOf listed (number, branches) = do
        facts <- traverse worktreeFacts $ worktreeOf branches.head.branch listed
        pure UpdateCandidate {number, branches, worktree = facts}
    worktreeFacts path = do
        rows <- beforeWrites UpdateGitFailed $ statusRows path
        inProgress <- beforeWrites UpdateGitFailed $ partialCommitBlock path
        pure WorktreeFacts {path, rows, inProgress}


-- | One pull request after the fetch: the tips, @HEAD@, the ancestry
-- and the merge base read in its worktree, then the step taken.
updateOne :: (Git :> es, Files :> es, Log :> es) => UpdateInput -> Acting -> AfterFetch es PullUpdated
updateOne input acting = do
    let wt = acting.worktree
        base = acting.branches.base
        headBranch = acting.branches.head.branch
        file = updateStateFile input.stateDir acting.number
    baseTip <- afterWrites UpdateGitFailed $ remoteTip wt base
    headTip <- afterWrites UpdateGitFailed $ remoteTip wt headBranch
    headNow <- afterWrites UpdateGitFailed $ headSha wt
    baseInHead <- afterWrites UpdateGitFailed $ isAncestor wt baseTip headNow
    headTipInHead <- afterWrites UpdateGitFailed $ isAncestor wt headTip headNow
    found <- afterWrites UpdateGitFailed $ mergeBaseOf wt headNow baseTip
    saved <- afterWrites UpdateStateUnusable $ readState file updateStateCodec
    let facts = StepFacts {baseTip, headTip, headNow, baseInHead, headTipInHead, mergeBase = found, saved}
    outcome <- case updateStep facts of
        StopNoMergeBase -> pure $ NoMergeBaseHere NoMergeBaseData {base, worktree = wt}
        AlreadyUpToDate -> pure $ UpToDate acting.branches.mergeState
        PushMergedHead -> pushed acting headNow []
        MergeShown -> merged acting baseTip headTipInHead
        ShowGained since -> do
            gained <- shown input acting ShowTips {since, baseTip, headTip, headNow, headTipInHead}
            afterWrites UpdateStateUnusable $ writeState file updateStateCodec SavedShow {baseTip, headTip, gained}
            wrote $ ShowSaved acting.number
            pure $ Shown ShownData {base, headBranch, gained}
    pure PullUpdated {number = acting.number, outcome}


-- | What a show reads between: the merge base, the two tips, @HEAD@ and
-- whether @HEAD@ holds the remote head's tip.
data ShowTips = ShowTips
    { since :: Sha
    -- ^ The merge base of @HEAD@ and the base's tip.
    , baseTip :: Sha
    -- ^ @origin/\<base\>@.
    , headTip :: Sha
    -- ^ @origin/\<head\>@.
    , headNow :: Sha
    -- ^ The worktree's @HEAD@.
    , headTipInHead :: Bool
    -- ^ Whether @HEAD@ holds the remote head's tip.
    }


-- | The merges a show allowed, then the push: @origin/\<head\>@ first
-- when @HEAD@ lacks it, then, ancestry read again, @origin/\<base\>@ when
-- @HEAD@ lacks it; a merge that stops ends the pull request there.
merged :: (Git :> es) => Acting -> Sha -> Bool -> AfterFetch es UpdateOutcome
merged acting baseTip headTipInHead = do
    let headBranch = acting.branches.head.branch
    first' <- if headTipInHead then pure (Right []) else mergeOne acting [] headBranch
    case first' of
        Left stop -> pure stop
        Right soFar -> do
            now <- afterWrites UpdateGitFailed $ headSha acting.worktree
            baseIn <- afterWrites UpdateGitFailed $ isAncestor acting.worktree baseTip now
            second <- if baseIn then pure (Right soFar) else mergeOne acting soFar acting.branches.base
            case second of
                Left stop -> pure stop
                Right allMerged -> do
                    after <- afterWrites UpdateGitFailed $ headSha acting.worktree
                    pushed acting after allMerged


-- | One merge in the worktree: the remote branches merged with it, or,
-- when git declined it, what the declined merge was.
mergeOne :: (Git :> es) => Acting -> [Branch] -> Branch -> AfterFetch es (Either UpdateOutcome [Branch])
mergeOne acting soFar branch = do
    answer <- afterWrites UpdateGitFailed $ mergeRemote acting.worktree branch
    wrote $ MergeRan MergeRanData {number = acting.number, branch}
    case answer of
        WriteTaken -> pure $ Right $ soFar <> [branch]
        WriteDeclined output -> do
            rows <- afterWrites UpdateGitFailed $ statusRows acting.worktree
            inProgress <- afterWrites UpdateGitFailed $ partialCommitBlock acting.worktree
            let worktree = acting.worktree
            pure $ Left $ mergeStopped MergeStop {stopped = branch, merged = soFar, worktree, output, rows, inProgress}


-- | The push of the head branch, never forced: updated with the head
-- pushed, or refused with git's output.
pushed :: (Git :> es) => Acting -> Sha -> [Branch] -> AfterFetch es UpdateOutcome
pushed acting head' soFar = do
    let headBranch = acting.branches.head.branch
    answer <- afterWrites UpdateGitFailed $ pushBranch acting.worktree headBranch
    wrote $ PushRan acting.number
    pure $ case answer of
        WriteTaken -> Updated UpdatedData {head = head', merged = soFar}
        WriteDeclined output -> PushRefused PushRefusedData {branch = headBranch, merged = soFar, output}


-- | What the base gained, read in the worktree: the remote head's
-- commits @HEAD@ lacks (none when it holds them), the base's, the files
-- each side changed since the merge base, and, with definitions, the
-- diff's hunks and the text at the base's tip of each file they read.
shown :: (Git :> es) => UpdateInput -> Acting -> ShowTips -> AfterFetch es BaseGained
shown input acting tips = do
    let wt = acting.worktree
    remoteCommits <-
        if tips.headTipInHead then pure [] else afterWrites UpdateGitFailed $ rangeCommits wt tips.headNow tips.headTip
    baseCommits <- afterWrites UpdateGitFailed $ rangeCommits wt tips.headNow tips.baseTip
    baseFiles <- afterWrites UpdateGitFailed $ changedNames wt tips.since tips.baseTip
    branchFiles <- afterWrites UpdateGitFailed $ changedNames wt tips.since tips.headNow
    (hunks, texts) <- case input.definitions of
        Nothing -> pure ([], Map.empty)
        Just entries -> do
            hunks <- afterWrites UpdateGitFailed $ diffHunks wt tips.since tips.baseTip
            texts <-
                traverse
                    (\path -> (path,) <$> afterWrites UpdateGitFailed (fileAt wt tips.baseTip path))
                    (definitionFiles entries hunks)
            pure (hunks, Map.fromList texts)
    pure $
        baseGained
            GainedFacts
                { remoteCommits
                , baseCommits
                , baseFiles
                , branchFiles
                , rulePaths = input.rulePaths
                , definitions = input.definitions
                , hunks
                , texts
                }


-- | A read before any write, lifted into the run's error.
beforeWrites :: (Monad m) => (failure -> UpdateFailure) -> m (Either failure a) -> ExceptT PullUpdateError m a
beforeWrites wrap reading = ExceptT $ first (UpdateFailedBeforeWrites . wrap) <$> reading


-- | A read or a write after the fetch, lifted into the run's error with
-- every write made so far.
afterWrites
    :: (Monad m)
    => (failure -> UpdateFailure)
    -> m (Either failure a)
    -> StateT [UpdateWrite] (ExceptT PullUpdateError m) a
afterWrites wrap reading = do
    made <- get
    answered <- lift $ lift reading
    case answered of
        Right value -> pure value
        Left failure -> lift $ throwE $ case nonEmpty (reverse made) of
            Just writes -> UpdateFailedAfterWrites AfterWritesData {failure = wrap failure, writes}
            Nothing -> UpdateFailedBeforeWrites $ wrap failure


-- | One more write made.
wrote :: (Monad m) => UpdateWrite -> StateT [UpdateWrite] m ()
wrote write = modify' (write :)
