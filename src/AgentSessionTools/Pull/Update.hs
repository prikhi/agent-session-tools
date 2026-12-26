{- | @agent-session-tools pr update@: the base brought into each pull
request's branch by a local merge in the pull request's own worktree,
and the branch pushed, only after what the base gained at that exact
tip and the commits the push sends were shown. The run: the pull
requests (the numbers given, else the signed-in user's open ones), each
one's branches and merge state read; the not-open refusal first; the
skip of a merge state the run does not act on; the worktrees (one whose
directory is gone counts as none) and every other pre-check over the
pull requests left, every refusal at once, before any write; one fetch
of every base and head left; then per pull request the step
'AgentSessionTools.Pull.Internal.Update.updateStep' decides: stop with
no merge base, nothing, merge what @HEAD@ lacks of the remote head and
the base, then, unless the merges only fast-forwarded @HEAD@ to the
remote head, read every commit the push would send for the terms and
push, or show what the base gained. Once every pull request's step has
ended, each show whose head part the text prints is saved with its tips
and @HEAD@ (@updates/\<pr\>.json@, the cut
'AgentSessionTools.Pull.Internal.Shown.cutShows'): the run's last
writes, a failure among them answered with the report. Under
@--dry-run@ no merge is made, no state file saved, and the push goes to
the push effect's dry-run interpreter. A failure after a write names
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
import Data.Foldable (for_)
import Data.List (nub, partition, sort, sortOn)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files, pathExists)
import AgentSessionTools.Git
    ( Commit (..)
    , Git
    , GitWriteExit (..)
    , commitsBeyond
    , fetchBranches
    , headSha
    , isAncestor
    , mergeBaseOf
    , mergeRemote
    , partialCommitBlock
    , remoteTip
    , statusRows
    , worktrees
    )
import AgentSessionTools.Git.Push (GitPush, PushAnswer (..), PushRequest (..), pushBranch)
import AgentSessionTools.GitHub.Activity (PullBranches (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity, getBranches)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullState (..), PullSummary (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository, Sha, isActedOn)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Profile (Definition)
import AgentSessionTools.Pull.Internal.ReadGained (GainedInput (..), readGained)
import AgentSessionTools.Pull.Internal.Shown (cutShows)
import AgentSessionTools.Pull.Internal.Update
    ( MergeStop (..)
    , StepFacts (..)
    , UpdateCandidate (..)
    , UpdateStep (..)
    , WorktreeFacts (..)
    , fetchedBranches
    , mergeStopped
    , messageTerms
    , updateRefusals
    , updateStep
    , worktreeOf
    )
import AgentSessionTools.Pull.State (SavedShow (..), updateStateCodec, updateStateFile)
import AgentSessionTools.Pull.Update.Types
    ( CommitHeldData (..)
    , HeldCommit (..)
    , MergeRanData (..)
    , NoMergeBaseData (..)
    , PullUpdateError (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RefusedPull
    , ShowPrinted (..)
    , ShowRead (..)
    , ShownData (..)
    , UpdateFailure (..)
    , UpdateOutcome (..)
    , UpdateWrite (..)
    , UpdatedData (..)
    , WouldUpdateData (..)
    , gainedShown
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
    , terms :: [Term]
    -- ^ Every profile's private terms and the terms built into the tool,
    -- which no commit the push sends may hold in its message.
    , mode :: WriteMode
    -- ^ Merge, push and save, or, under @--dry-run@, none of the three.
    , stateDir :: StateDir
    -- ^ The state dir, where @updates/\<pr\>.json@ lives.
    }
    deriving stock (Eq, Show)


-- | A pull request left after the pre-checks: its number, its branches
-- and its worktree.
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
-- request (the inner @Right@); a 'PullUpdateError' when a read or a write
-- failed, with the writes made before it and, for a failure among the
-- saves, the report (the outer @Left@).
updatePulls
    :: (Activity :> es, Pulls :> es, Git :> es, GitPush :> es, Files :> es, Log :> es)
    => UpdateInput -> Eff es (Either PullUpdateError (Either (NonEmpty RefusedPull) PullUpdateReport))
updatePulls input = runExceptT $ do
    numbers <- case input.numbers of
        [] -> sort . map (.number) <$> beforeWrites UpdateGitHubUnread (listMyOpenPulls input.repository)
        given -> pure $ nub $ sort given
    let readBranches number = (number,) <$> beforeWrites UpdateGitHubUnread (getBranches input.repository number)
    branchesRead <- traverse readBranches numbers
    let (notOpen, open) = partition ((/= Open) . (.state) . snd) branchesRead
        (acted, skipped) = partition (isActedOn . (.mergeState) . snd) open
        skips = [PullUpdated {number, outcome = Skipped branches.mergeState} | (number, branches) <- skipped]
        reportOf done = PullUpdateReport {mode = input.mode, pulls = sortOn (.number) $ skips <> done}
    actedCandidates <- case acted of
        [] -> pure []
        _ -> do
            listed <- beforeWrites UpdateGitFailed $ worktrees input.root
            traverse (candidateOf listed) acted
    let notOpenCandidates = [UpdateCandidate {number, branches, worktree = Nothing} | (number, branches) <- notOpen]
    case updateRefusals $ sortOn (.number) $ notOpenCandidates <> actedCandidates of
        Just refusals -> pure $ Left refusals
        Nothing -> do
            let acting =
                    [ Acting {number, branches, worktree = facts.path}
                    | UpdateCandidate {number, branches, worktree = Just facts} <- actedCandidates
                    ]
            case nonEmpty acting of
                Nothing -> pure $ Right $ reportOf []
                Just some -> do
                    let fetched = fetchedBranches $ fmap (.branches) some
                    beforeWrites UpdateGitFailed $ fetchBranches input.root fetched
                    Right <$> evalStateT (stepAll input reportOf acting) [FetchRan fetched]
  where
    -- A pre-check's facts: the worktree holding the head branch, its
    -- status rows and what is in progress there; a worktree git lists
    -- whose directory is gone (prunable, or locked) counts as none.
    candidateOf listed (number, branches) = do
        facts <- case worktreeOf branches.head.branch listed of
            Nothing -> pure Nothing
            Just path -> do
                there <- lift $ pathExists path
                if there then Just <$> worktreeFacts path else pure Nothing
        pure UpdateCandidate {number, branches, worktree = facts}
    worktreeFacts path = do
        rows <- beforeWrites UpdateGitFailed $ statusRows path
        inProgress <- beforeWrites UpdateGitFailed $ partialCommitBlock path
        pure WorktreeFacts {path, rows, inProgress}


-- | One pull request's step, before the cut: an outcome, or a show with
-- the state it saves under 'Post'.
data Stepped
    = -- | An outcome other than a show.
      SteppedTo UpdateOutcome
    | -- | A show, and the state to save once its head part prints.
      SteppedShow ShowRead (Maybe SavedShow)


-- | Every pull request's step, then the cut over the shows, then the
-- report and the saves: each show whose head part prints, saved with its
-- tips and @HEAD@, the run's last writes; a save that fails ends the run
-- with the report (the first argument builds it from the steps' entries).
stepAll
    :: (Git :> es, GitPush :> es, Files :> es, Log :> es)
    => UpdateInput -> ([PullUpdated] -> PullUpdateReport) -> [Acting] -> AfterFetch es PullUpdateReport
stepAll input reportOf acting = do
    stepped <- traverse (\one -> (one.number,) <$> updateOne input one) acting
    let others = [PullUpdated {number, outcome} | (number, SteppedTo outcome) <- stepped]
        runShows = [(number, shown, pending) | (number, SteppedShow shown pending) <- stepped]
        printeds = cutShows gainedShown [(number, shown) | (number, shown, _) <- runShows]
        placed = zipWith place runShows printeds
        report = reportOf $ others <> map fst placed
    for_ [(number, saved) | (PullUpdated {number}, Just saved) <- placed] $ \(number, saved) -> do
        failsWith (Just report) UpdateStateUnusable $
            writeState (updateStateFile input.stateDir number) updateStateCodec saved
        wrote $ ShowSaved number
    pure report
  where
    -- A show as the cut placed it, and its state when its head part prints.
    place (number, shown, pending) printed =
        ( PullUpdated
            { number
            , outcome =
                Shown ShownData {base = shown.base, headBranch = shown.headBranch, gained = shown.gained, printed}
            }
        , if printed == HeadLeftOut then Nothing else pending
        )


-- | One pull request after the fetch: the tips, @HEAD@, the ancestry
-- and the merge base read in its worktree, then the step taken.
updateOne :: (Git :> es, GitPush :> es, Files :> es) => UpdateInput -> Acting -> AfterFetch es Stepped
updateOne input acting = do
    let worktree = acting.worktree
        base = acting.branches.base
        headBranch = acting.branches.head.branch
        file = updateStateFile input.stateDir acting.number
    baseTip <- afterWrites UpdateGitFailed $ remoteTip worktree base
    headTip <- afterWrites UpdateGitFailed $ remoteTip worktree headBranch
    headNow <- afterWrites UpdateGitFailed $ headSha worktree
    baseInHead <- afterWrites UpdateGitFailed $ isAncestor worktree baseTip headNow
    headTipInHead <- afterWrites UpdateGitFailed $ isAncestor worktree headTip headNow
    found <- afterWrites UpdateGitFailed $ mergeBaseOf worktree headNow baseTip
    saved <- afterWrites UpdateStateUnusable $ readState file updateStateCodec
    let facts = StepFacts {baseTip, headTip, headNow, baseInHead, headTipInHead, mergeBase = found, saved}
        tips = ShowTips {baseTip, headTip, headNow, headTipInHead}
    case updateStep facts of
        StopNoMergeBase -> pure $ SteppedTo $ NoMergeBaseHere NoMergeBaseData {base, worktree}
        AlreadyUpToDate -> pure $ SteppedTo $ UpToDate acting.branches.mergeState
        MergeShown -> SteppedTo <$> merged input acting tips baseInHead
        ShowGained since -> do
            gained <-
                afterWrites UpdateGitFailed $
                    readGained
                        GainedInput
                            { worktree
                            , since
                            , baseTip
                            , headTip
                            , headNow
                            , headTipInHead
                            , rulePaths = input.rulePaths
                            , definitions = input.definitions
                            }
            pure $
                SteppedShow ShowRead {base, headBranch, gained} $ case input.mode of
                    Post -> Just SavedShow {baseTip, headTip, localHead = headNow, gained}
                    DryRun -> Nothing


-- | The commits a step reads by: the two tips, @HEAD@ and whether @HEAD@
-- holds the remote head's tip.
data ShowTips = ShowTips
    { baseTip :: Sha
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
-- @HEAD@ lacks it; a merge that stops ends the pull request there. A
-- @HEAD@ the merges only fast-forwarded to the remote head's tip is up to
-- date, with nothing to push; else every commit the push would send is
-- read for the terms first ('heldCommits'). Under 'DryRun' no merge is
-- made: the outcome names the merges to come (the base's only when
-- neither @HEAD@ nor the remote head it would merge first holds the
-- base's tip) and the push, none when the merges would fast-forward
-- @HEAD@ to the remote head's tip (@HEAD@ an ancestor of it, and it
-- holding the base's tip), and the push goes to the push effect, whose
-- dry-run interpreter runs nothing.
merged :: (Git :> es, GitPush :> es) => UpdateInput -> Acting -> ShowTips -> Bool -> AfterFetch es UpdateOutcome
merged input acting tips baseInHead = case input.mode of
    DryRun -> do
        (headBehind, baseInRemote) <-
            if tips.headTipInHead
                then pure (False, False)
                else do
                    behind <- afterWrites UpdateGitFailed $ isAncestor worktree tips.headNow tips.headTip
                    held <- afterWrites UpdateGitFailed $ isAncestor worktree tips.baseTip tips.headTip
                    pure (behind, held)
        let merges =
                [headBranch | not tips.headTipInHead] <> [acting.branches.base | not baseInHead, not baseInRemote]
        if headBehind && baseInRemote
            then pure $ WouldUpdate WouldUpdateData {merges, push = Nothing}
            else checkedPush input acting tips tips.headNow [] $ \_ -> do
                answer <- afterWrites UpdatePushFailed $ pushBranch worktree headBranch
                let request = PushRequest {worktree, branch = headBranch}
                pure $ case answer of
                    PushTaken -> WouldUpdate WouldUpdateData {merges, push = Just request}
                    PushDeclined output ->
                        PushRefused PushRefusedData {branch = headBranch, merged = [], output, worktree}
    Post -> do
        headMerge <- if tips.headTipInHead then pure (Right []) else mergeOne acting [] headBranch
        case headMerge of
            Left stop -> pure stop
            Right mergedSoFar -> do
                now <- afterWrites UpdateGitFailed $ headSha worktree
                baseIn <- afterWrites UpdateGitFailed $ isAncestor worktree tips.baseTip now
                baseMerge <-
                    if baseIn
                        then pure (Right mergedSoFar)
                        else mergeOne acting mergedSoFar acting.branches.base
                case baseMerge of
                    Left stop -> pure stop
                    Right allMerged -> do
                        after <- afterWrites UpdateGitFailed $ headSha worktree
                        if after == tips.headTip
                            then pure $ UpToDate acting.branches.mergeState
                            else checkedPush input acting tips after allMerged $ pushed acting after
  where
    headBranch = acting.branches.head.branch
    worktree = acting.worktree


-- | The push after the check of every commit it would send: the commits
-- @HEAD@ (the fourth argument) holds that neither remote tip holds, each
-- message read for the terms; a hit ends the pull request with nothing
-- pushed, else the push given runs with the merges made.
checkedPush
    :: (Git :> es)
    => UpdateInput
    -> Acting
    -> ShowTips
    -> Sha
    -> [Branch]
    -> ([Branch] -> AfterFetch es UpdateOutcome)
    -> AfterFetch es UpdateOutcome
checkedPush input acting tips head' mergedSoFar push = do
    sent <- afterWrites UpdateGitFailed $ commitsBeyond acting.worktree head' [tips.headTip, tips.baseTip]
    case heldCommits input.terms sent of
        Just held ->
            pure $ CommitHeld CommitHeldData {worktree = acting.worktree, head = head', merged = mergedSoFar, held}
        Nothing -> push mergedSoFar


-- | The commits whose messages hold a term, in the order given, each
-- with its terms; 'Nothing' when none holds one.
heldCommits :: [Term] -> [Commit] -> Maybe (NonEmpty HeldCommit)
heldCommits terms commits =
    nonEmpty
        [ HeldCommit {commit = commit.sha, terms = found}
        | commit <- commits
        , Just found <- [messageTerms terms commit.message]
        ]


-- | One merge of a remote branch in the worktree: the remote branches
-- merged with it, or, when git declined it, why the pull request ends. A
-- merge is a write only once git took it.
mergeOne :: (Git :> es) => Acting -> [Branch] -> Branch -> AfterFetch es (Either UpdateOutcome [Branch])
mergeOne acting mergedSoFar branch = do
    let worktree = acting.worktree
    answer <- afterWrites UpdateGitFailed $ mergeRemote worktree branch
    case answer of
        WriteTaken -> do
            wrote $ MergeRan MergeRanData {number = acting.number, branch}
            pure $ Right $ mergedSoFar <> [branch]
        WriteDeclined output -> do
            rows <- afterWrites UpdateGitFailed $ statusRows worktree
            inProgress <- afterWrites UpdateGitFailed $ partialCommitBlock worktree
            pure $
                Left $
                    mergeStopped MergeStop {stopped = branch, merged = mergedSoFar, worktree, output, rows, inProgress}


-- | The push of the head branch, never forced: updated with the head
-- pushed, or refused with git's output. A push is a write only once git
-- took it, as its @--porcelain@ line for the ref reads.
pushed :: (GitPush :> es) => Acting -> Sha -> [Branch] -> AfterFetch es UpdateOutcome
pushed acting head' mergedSoFar = do
    let headBranch = acting.branches.head.branch
        worktree = acting.worktree
    answer <- afterWrites UpdatePushFailed $ pushBranch worktree headBranch
    case answer of
        PushTaken -> do
            wrote $ PushRan acting.number
            pure $ Updated UpdatedData {head = head', merged = mergedSoFar}
        PushDeclined output ->
            pure $ PushRefused PushRefusedData {branch = headBranch, merged = mergedSoFar, output, worktree}


-- | A read before any write, lifted into the run's error.
beforeWrites :: (Monad m) => (failure -> UpdateFailure) -> m (Either failure a) -> ExceptT PullUpdateError m a
beforeWrites wrap reading =
    ExceptT $ first (\failure -> PullUpdateError {failure = wrap failure, writes = [], report = Nothing}) <$> reading


-- | A read or a write after the fetch, lifted into the run's error with
-- every write made so far.
afterWrites
    :: (Monad m)
    => (failure -> UpdateFailure)
    -> m (Either failure a)
    -> StateT [UpdateWrite] (ExceptT PullUpdateError m) a
afterWrites = failsWith Nothing


-- | 'afterWrites' with the report the error carries: a save's, whose
-- report every show of the run is in.
failsWith
    :: (Monad m)
    => Maybe PullUpdateReport
    -> (failure -> UpdateFailure)
    -> m (Either failure a)
    -> StateT [UpdateWrite] (ExceptT PullUpdateError m) a
failsWith report wrap reading = do
    made <- get
    answered <- lift $ lift reading
    case answered of
        Right value -> pure value
        Left failure -> lift $ throwE PullUpdateError {failure = wrap failure, writes = reverse made, report}


-- | One more write made.
wrote :: (Monad m) => UpdateWrite -> StateT [UpdateWrite] m ()
wrote write = modify' (write :)
