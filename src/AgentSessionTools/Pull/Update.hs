{- | @agent-session-tools pr update@: the base brought into each pull
request's branch by a local merge in the pull request's own worktree,
and the branch pushed, only after what the base gained at that exact
tip and the commits the push sends were shown. The run: the pull
requests (the numbers given, else the signed-in user's open ones), each
one's branches and merge state read; the not-open refusal first; the
skip of a merge state the run does not act on; the worktrees and every
other pre-check over the pull requests left, every refusal at once,
before any write; one fetch of every base and head left; then per pull
request the step 'AgentSessionTools.Pull.Internal.Update.updateStep'
decides: stop with no merge base, nothing, merge what @HEAD@ lacks of
the remote head and the base, read each merge commit's message back,
and push, or show what the base gained. Once every pull request's step
has ended, each show whose head part the text prints is saved with its
tips and @HEAD@ (@updates/\<pr\>.json@, the cut
'AgentSessionTools.Pull.Internal.Shown.cutShows'): the run's last
writes. Under @--dry-run@ no merge is made, no state file saved, and the
push goes to the push effect's dry-run interpreter. A failure after a
write names every write made so far. The types are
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
    , messageOfCommit
    , partialCommitBlock
    , rangeCommits
    , remoteTip
    , statusRows
    , worktrees
    )
import AgentSessionTools.Git.Push (GitPush, PushRequest (..), pushBranch)
import AgentSessionTools.GitHub.Activity (PullBranches (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity, getBranches)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullState (..), PullSummary (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository, Sha, isActedOn)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Profile (Definition)
import AgentSessionTools.Pull.Internal.Shown (cutShows)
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
    , mergeStopped
    , messageTerms
    , updateRefusals
    , updateStep
    , worktreeOf
    )
import AgentSessionTools.Pull.State (SavedShow (..), updateStateCodec, updateStateFile)
import AgentSessionTools.Pull.Update.Types
    ( BaseGained
    , MergeRanData (..)
    , NoMergeBaseData (..)
    , PullUpdateError (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RefusedPull
    , ShowPrinted (..)
    , ShownData (..)
    , TermInMergeData (..)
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
    -- which a merge commit's message must not hold.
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
-- failed, with the writes made before it (the outer @Left@).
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
            done <- case nonEmpty acting of
                Nothing -> pure []
                Just some -> do
                    let fetched = fetchedBranches $ fmap (.branches) some
                    beforeWrites UpdateGitFailed $ fetchBranches input.root fetched
                    evalStateT (stepAll input acting) [FetchRan fetched]
            pure $ Right PullUpdateReport {mode = input.mode, pulls = sortOn (.number) $ skips <> done}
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


-- | Every pull request's step, then the cut over the shows, then the
-- saves: each show whose head part prints, saved with its tips and
-- @HEAD@, the run's last writes.
stepAll
    :: (Git :> es, GitPush :> es, Files :> es, Log :> es) => UpdateInput -> [Acting] -> AfterFetch es [PullUpdated]
stepAll input acting = do
    stepped <- traverse (updateOne input) acting
    let runShows = [(one.number, shownData) | (one, _) <- stepped, Shown shownData <- [one.outcome]]
        printedBy = Map.fromList $ zip (map fst runShows) $ cutShows gainedShown runShows
        placed = [(placedOf printedBy one, pending) | (one, pending) <- stepped]
    for_ [(one.number, saved) | (one, Just saved) <- placed, headPrinted one] $ \(number, saved) -> do
        afterWrites UpdateStateUnusable $ writeState (updateStateFile input.stateDir number) updateStateCodec saved
        wrote $ ShowSaved number
    pure $ map fst placed
  where
    placedOf printedBy one = case one.outcome of
        Shown shownData ->
            one {outcome = Shown shownData {printed = Map.findWithDefault PrintedWhole one.number printedBy}}
        _ -> one
    -- Whether the text prints the show's head part, so it may be saved.
    headPrinted one = case one.outcome of
        Shown shownData -> shownData.printed /= HeadLeftOut
        _ -> False


-- | One pull request after the fetch: the tips, @HEAD@, the ancestry
-- and the merge base read in its worktree, then the step taken; a show's
-- state to save, under 'Post'.
updateOne
    :: (Git :> es, GitPush :> es, Files :> es)
    => UpdateInput -> Acting -> AfterFetch es (PullUpdated, Maybe SavedShow)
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
        tips = ShowTips {since = baseTip, baseTip, headTip, headNow, headTipInHead}
        alone outcome = pure (outcome, Nothing)
    (outcome, pending) <- case updateStep facts of
        StopNoMergeBase -> alone $ NoMergeBaseHere NoMergeBaseData {base, worktree}
        AlreadyUpToDate -> alone $ UpToDate acting.branches.mergeState
        MergeShown -> (,Nothing) <$> merged input acting tips baseInHead
        ShowGained since -> do
            gained <- readGained input acting tips {since}
            let shownData = ShownData {base, headBranch, gained, printed = PrintedWhole}
                pending = case input.mode of
                    Post -> Just SavedShow {baseTip, headTip, localHead = headNow, gained}
                    DryRun -> Nothing
            pure (Shown shownData, pending)
    pure (PullUpdated {number = acting.number, outcome}, pending)


-- | The commits a show reads by: the merge base, the two tips, @HEAD@ and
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
-- @HEAD@ lacks it; a merge that stops, or a merge commit holding a term,
-- ends the pull request there. Under 'DryRun' no merge is made and the
-- push goes to the push effect, whose dry-run interpreter runs nothing:
-- the outcome names the merges and the push.
merged :: (Git :> es, GitPush :> es) => UpdateInput -> Acting -> ShowTips -> Bool -> AfterFetch es UpdateOutcome
merged input acting tips baseInHead = case input.mode of
    DryRun -> do
        let merges = [headBranch | not tips.headTipInHead] <> [acting.branches.base | not baseInHead]
            worktree = acting.worktree
        answer <- afterWrites UpdateGitFailed $ pushBranch worktree headBranch
        pure $ case answer of
            WriteTaken -> WouldUpdate WouldUpdateData {merges, push = PushRequest {worktree, branch = headBranch}}
            WriteDeclined output -> PushRefused PushRefusedData {branch = headBranch, merged = [], output, worktree}
    Post -> do
        headMerge <- if tips.headTipInHead then pure (Right []) else mergeOne input acting [] headBranch tips.headTip
        case headMerge of
            Left stop -> pure stop
            Right mergedSoFar -> do
                now <- afterWrites UpdateGitFailed $ headSha acting.worktree
                baseIn <- afterWrites UpdateGitFailed $ isAncestor acting.worktree tips.baseTip now
                baseMerge <-
                    if baseIn
                        then pure (Right mergedSoFar)
                        else mergeOne input acting mergedSoFar acting.branches.base tips.baseTip
                case baseMerge of
                    Left stop -> pure stop
                    Right allMerged -> do
                        after <- afterWrites UpdateGitFailed $ headSha acting.worktree
                        pushed acting after allMerged
  where
    headBranch = acting.branches.head.branch


-- | One merge of a remote branch (the last argument its tip) in the
-- worktree: the remote branches merged with it, or, when git declined it
-- or its merge commit's message holds a term, why the pull request ends.
-- A merge is a write only once git took it; a merge that fast-forwards to
-- the tip makes no commit of the run's, so no message is read.
mergeOne
    :: (Git :> es)
    => UpdateInput
    -> Acting
    -> [Branch]
    -> Branch
    -> Sha
    -> AfterFetch es (Either UpdateOutcome [Branch])
mergeOne input acting mergedSoFar branch tip = do
    let worktree = acting.worktree
    answer <- afterWrites UpdateGitFailed $ mergeRemote worktree branch
    case answer of
        WriteTaken -> do
            wrote $ MergeRan MergeRanData {number = acting.number, branch}
            now <- afterWrites UpdateGitFailed $ headSha worktree
            let mergedNow = mergedSoFar <> [branch]
            if now == tip
                then pure $ Right mergedNow
                else do
                    message <- afterWrites UpdateGitFailed $ messageOfCommit worktree now
                    pure $ case messageTerms input.terms message of
                        Nothing -> Right mergedNow
                        Just terms ->
                            Left $ MergeMessageHeld TermInMergeData {commit = now, worktree, merged = mergedNow, terms}
        WriteDeclined output -> do
            rows <- afterWrites UpdateGitFailed $ statusRows worktree
            inProgress <- afterWrites UpdateGitFailed $ partialCommitBlock worktree
            pure $
                Left $
                    mergeStopped MergeStop {stopped = branch, merged = mergedSoFar, worktree, output, rows, inProgress}


-- | The push of the head branch, never forced: updated with the head
-- pushed, or refused with git's output. A push is a write only once git
-- took it.
pushed :: (GitPush :> es) => Acting -> Sha -> [Branch] -> AfterFetch es UpdateOutcome
pushed acting head' mergedSoFar = do
    let headBranch = acting.branches.head.branch
        worktree = acting.worktree
    answer <- afterWrites UpdateGitFailed $ pushBranch worktree headBranch
    case answer of
        WriteTaken -> do
            wrote $ PushRan acting.number
            pure $ Updated UpdatedData {head = head', merged = mergedSoFar}
        WriteDeclined output ->
            pure $ PushRefused PushRefusedData {branch = headBranch, merged = mergedSoFar, output, worktree}


-- | What the base gained, read in the worktree: the worktree's commits
-- the remote head lacks, the remote head's commits @HEAD@ lacks (none
-- when it holds them), the base's, the files each side changed since the
-- merge base (the branch's in @HEAD@ and in the remote head's commits
-- @HEAD@ lacks), and, with definitions, the diff's hunks and the text at
-- the base's tip of each file they read.
readGained :: (Git :> es) => UpdateInput -> Acting -> ShowTips -> AfterFetch es BaseGained
readGained input acting tips = do
    let worktree = acting.worktree
    localCommits <- afterWrites UpdateGitFailed $ rangeCommits worktree tips.headTip tips.headNow
    remoteCommits <-
        if tips.headTipInHead
            then pure []
            else afterWrites UpdateGitFailed $ rangeCommits worktree tips.headNow tips.headTip
    baseCommits <- afterWrites UpdateGitFailed $ rangeCommits worktree tips.headNow tips.baseTip
    baseFiles <- afterWrites UpdateGitFailed $ changedNames worktree tips.since tips.baseTip
    localFiles <- afterWrites UpdateGitFailed $ changedNames worktree tips.since tips.headNow
    remoteFiles <-
        if tips.headTipInHead
            then pure []
            else afterWrites UpdateGitFailed $ changedNames worktree tips.since tips.headTip
    (hunks, texts) <- case input.definitions of
        Nothing -> pure ([], Map.empty)
        Just entries -> do
            hunks <- afterWrites UpdateGitFailed $ diffHunks worktree tips.since tips.baseTip
            texts <-
                traverse
                    (\path -> (path,) <$> afterWrites UpdateGitFailed (fileAt worktree tips.baseTip path))
                    (definitionFiles entries hunks)
            pure (hunks, Map.fromList texts)
    pure $
        baseGained
            GainedFacts
                { localCommits
                , remoteCommits
                , baseCommits
                , baseFiles
                , branchFiles = nub $ localFiles <> remoteFiles
                , rulePaths = input.rulePaths
                , definitions = input.definitions
                , hunks
                , texts
                }


-- | A read before any write, lifted into the run's error.
beforeWrites :: (Monad m) => (failure -> UpdateFailure) -> m (Either failure a) -> ExceptT PullUpdateError m a
beforeWrites wrap reading =
    ExceptT $ first (\failure -> PullUpdateError {failure = wrap failure, writes = []}) <$> reading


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
        Left failure -> lift $ throwE PullUpdateError {failure = wrap failure, writes = reverse made}


-- | One more write made.
wrote :: (Monad m) => UpdateWrite -> StateT [UpdateWrite] m ()
wrote write = modify' (write :)
