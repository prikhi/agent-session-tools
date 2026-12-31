{- | @agent-session-tools pr finish@: each merged pull request closed out
in this checkout (its close-out). The run reads, first, each pull
request (the commit GitHub put on the base, its head and where the
head's branch is, its base and its body) and the worktrees (the main
checkout and the linked ones). Per merged pull request it reads the
worktree holding its head: a linked one with its status rows (the
ignored entries among them), its checked-out submodules and the kinds
of its scratch-named files; or the main checkout with its rows and the
linked worktree that has the base. Then each issue a @Ticks:@ list item
of a body names, read once whatever the number of pull requests naming
it. Every pre-check
("AgentSessionTools.Pull.Internal.FinishRefusals"'s
'pullFinishRefusals') runs before any write, any refusal stopping the
whole run. Then one pruning fetch, and per pull request the merge proof
and the branch proof and the base's move read after it. Then the writes:
the ticks first (each issue's body replaced once with every tick of the
run, and read back), then per pull request whose merge proof passed:
each scratch file copied aside and removed, the linked worktree removed
or the main checkout switched to the base, the local branch deleted when
its branch proof reads carried, and the base moved. A branch proof that
failed or could not be read keeps the worktree, the scratch files and
the branch, the base still moved. Under @--dry-run@ the command sends
the issue write's request through the interpreter the wiring installed,
which answers it unsent, and makes no local write but the fetch's
remote-tracking refs. The worktrees are listed from the root the wiring
located, which may be a linked worktree the run removes; every call
after that names a path the listing gave: the main checkout's root for
the fetch, the reads of refs and commits and every write, the worktree
it reads for a status or a gitlinks read, and the base's worktree for a
fast-forward. A write already made reads as unchanged and is skipped.
The types are "AgentSessionTools.Pull.Finish.Types".
-}
module AgentSessionTools.Pull.Finish
    ( finishPulls
    ) where

import Control.Monad (unless)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT, throwE)
import Control.Monad.Trans.State.Strict (StateT, evalStateT, get, modify')
import Data.Bifunctor (first)
import Data.Foldable (find, for_, toList)
import Data.List (nub, sort)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (isJust)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (Files, copyFile, pathExists, pathKind, removeFileAnsweringFailure)
import AgentSessionTools.Git (Git, GitWriteExit (..), StatusLetter (..), StatusRow (..), isAncestor, isTrackedRow)
import AgentSessionTools.Git.Worktree
    ( GitWorktree
    , PullFetchRefs (..)
    , Revision (..)
    , Worktree (..)
    , WorktreeList (..)
    , aheadCommits
    , deleteBranch
    , fastForwardBranch
    , fetchPullRefs
    , gitlinkPaths
    , listWorktrees
    , moveBranchRef
    , removeWorktree
    , revisionCommit
    , statusWithIgnored
    , switchToBranch
    , switchToNewBranch
    )
import AgentSessionTools.GitHub.Effect.IssueWrites (IssueWrites, replaceIssueBody)
import AgentSessionTools.GitHub.Effect.Issues (Issues, getIssue)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getPullWithMerge)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullWithMerge (..), isMergedPull)
import AgentSessionTools.GitHub.Write (WriteAnswer (..), WriteMode (..))
import AgentSessionTools.Pull.Finish.Types
    ( BaseFastForwardData (..)
    , BaseMove (..)
    , BranchProof (..)
    , IssueTicks (..)
    , KeptBy (..)
    , PullFinishEntry (..)
    , PullFinishError (..)
    , PullFinishFailure (..)
    , PullFinishInput (..)
    , PullFinishOutcome (..)
    , PullFinishRefusedPull
    , PullFinishReport (..)
    , PullFinishStep (..)
    , PullFinishWrite (..)
    , RemoteHead (..)
    , ScratchCopies (..)
    , ScratchCopy (..)
    , StepDeclinedData (..)
    , Tick
    , TickWriteData (..)
    , TicksWrite (..)
    , WorktreeStep (..)
    , copiesDirectory
    , removedIn
    )
import AgentSessionTools.Pull.Internal.Finish
    ( BaseFacts (..)
    , BaseHolder (..)
    , BaseHolderSource (..)
    , BaseRead (..)
    , BranchFacts (..)
    , CarriedRead (..)
    , CommitRead (..)
    , HeadRead (..)
    , LocalBaseRead (..)
    , LocalBranchRead (..)
    , MergeFacts (..)
    , RemoteBaseRead (..)
    , SwitchKind (..)
    , ancestryOf
    , baseHolderSourceOf
    , baseMoveDue
    , baseMoveOf
    , branchProofOf
    , cdAfter
    , issueWriteOf
    , keptBy
    , mergeProofOf
    , partOfIssuesWithoutTicks
    , readBackHolds
    , scratchCopiesOf
    , switchOf
    , worktreeStepOf
    )
import AgentSessionTools.Pull.Internal.FinishRefusals
    ( HolderFacts (..)
    , LinkedFacts (..)
    , MainFacts (..)
    , MergedCandidate (..)
    , PullFinishCandidate (..)
    , PullTickName (..)
    , issueTicksOf
    , pullFinishRefusals
    , tickRefusalsOf
    )
import AgentSessionTools.Pull.Internal.Ticks (TickName (..), tickNames)
import AgentSessionTools.ScratchFiles (ScratchFile (..), scratchFilesAmong)


-- | What every step after the listing is given: the input and the
-- worktrees.
data Context = Context
    { input :: PullFinishInput
    -- ^ The run's input.
    , worktrees :: WorktreeList
    -- ^ The main checkout and the linked worktrees.
    }


-- | The run after the pre-checks: the writes made so far, newest first,
-- over the run's error.
type Writing es = StateT [PullFinishWrite] (ExceptT PullFinishError (Eff es))


-- | Close out the pull requests. The outcomes: every
-- 'PullFinishRefusedPull' at once, nothing written (the inner @Left@);
-- the report, one entry per pull request (the inner @Right@); a
-- 'PullFinishError' when a read or a write failed, with the writes made
-- before it and the @cd@ line (the outer @Left@).
finishPulls
    :: (Pulls :> es, Issues :> es, IssueWrites :> es, Git :> es, GitWorktree :> es, Files :> es)
    => PullFinishInput -> Eff es (Either PullFinishError (Either (NonEmpty PullFinishRefusedPull) PullFinishReport))
finishPulls input = runExceptT $ do
    pulls <- traverse (beforeWrites PullFinishGitHubUnread . getPullWithMerge input.repository) numbers
    worktrees <- beforeWrites PullFinishWorktreeGitFailed $ listWorktrees input.root
    let context = Context {input, worktrees}
        names =
            [ PullTickName {pull = pull.number, name}
            | pull <- toList pulls
            , isMergedPull pull
            , name <- tickNames pull.body
            ]
    issuesRead <- Map.fromList <$> traverse issueRead (nub $ sort $ map (.name.issue) names)
    candidates <- traverse (candidateOf context issuesRead names) pulls
    case pullFinishRefusals input.scratch candidates of
        Left refusals -> pure $ Left refusals
        Right merged -> Right <$> finishAll context issuesRead merged
  where
    numbers = NE.nub $ NE.sort input.numbers
    -- An issue GitHub does not have reads as absent, which the pre-checks
    -- refuse; any other failure stops the run.
    issueRead issue = do
        answer <- lift $ getIssue input.repository issue
        case answer of
            Right found -> pure (issue, Just found)
            Left (NotFound _) -> pure (issue, Nothing)
            Left failure -> throwE $ unwritten $ PullFinishGitHubUnread failure


-- | A pull request's pre-check facts: the worktree holding its head and
-- its @Ticks:@ lines' refusals and ticks against the issues read.
candidateOf
    :: (GitWorktree :> es, Files :> es)
    => Context
    -> Map IssueNumber (Maybe Issue)
    -> [PullTickName]
    -> PullWithMerge
    -> ExceptT PullFinishError (Eff es) PullFinishCandidate
candidateOf context issuesRead names pull = do
    holder <- holderOf context pull
    let (tickRefusals, ticks) = tickRefusalsOf issuesRead [named | named <- names, named.pull == pull.number]
    pure PullFinishCandidate {pull, holder, tickRefusals, ticks}


-- | The worktree that holds a merged pull request's head, with what its
-- pre-checks read there; none read for a pull request not merged.
holderOf :: (GitWorktree :> es, Files :> es) => Context -> PullWithMerge -> ExceptT PullFinishError (Eff es) HolderFacts
holderOf context pull
    | not (isMergedPull pull) = pure HeldByNone
    | mainTree.branch == Just headBranch = do
        rows <- beforeWrites PullFinishWorktreeGitFailed $ statusWithIgnored mainTree.path
        let baseInLinked = (.path) <$> find ((== Just pull.base) . (.branch)) context.worktrees.linked
        pure $ HeldByMain MainFacts {path = mainTree.path, rows, baseInLinked}
    | Just tree <- find ((== Just headBranch) . (.branch)) context.worktrees.linked = do
        rows <- beforeWrites PullFinishWorktreeGitFailed $ statusWithIgnored tree.path
        gitlinks <- beforeWrites PullFinishWorktreeGitFailed $ gitlinkPaths tree.path
        submodules <- filterM' (\sub -> lift $ pathExists (tree.path </> sub </> ".git")) gitlinks
        let candidates = [row.path | row <- rows, row.index `elem` [Untracked, Ignored]]
            namedPaths = map (.path) $ scratchFilesAmong context.input.scratch candidates
        kinds <-
            Map.fromList
                <$> traverse
                    (\path -> (path,) <$> beforeWrites PullFinishFileFailed (pathKind $ tree.path </> path))
                    namedPaths
        pure $ HeldByLinked LinkedFacts {path = tree.path, lock = tree.lock, rows, submodules, kinds}
    | otherwise = pure HeldByNone
  where
    mainTree = context.worktrees.main
    headBranch = pull.head.branch
    filterM' keep = fmap concat . traverse (\item -> (\kept -> [item | kept]) <$> keep item)


-- | After the pre-checks: the one fetch, each pull request's plan read
-- after it, then the writes (the ticks first, then each pull request's
-- local writes) and the report.
finishAll
    :: (IssueWrites :> es, Issues :> es, Git :> es, GitWorktree :> es, Files :> es)
    => Context
    -> Map IssueNumber (Maybe Issue)
    -> NonEmpty MergedCandidate
    -> ExceptT PullFinishError (Eff es) PullFinishReport
finishAll context issuesRead merged = do
    beforeWrites PullFinishWorktreeGitFailed $ fetchPullRefs mainRoot $ fmap fetchOf merged
    plans <- traverse (planOne context) merged
    let toTick = issueTicksOf issuesRead [tick | each <- toList merged, tick <- each.candidate.ticks]
        partOf =
            concat
                [ partOfIssuesWithoutTicks each.candidate.pull.number each.candidate.pull.body
                | each <- toList merged
                ]
    flip evalStateT [] $ do
        issueTicks <- traverse (uncurry $ tickIssue context) toTick
        pulls <- traverse (finishOne context) plans
        made <- get
        pure
            PullFinishReport
                { mode = context.input.mode
                , mainCheckout = mainRoot
                , pulls
                , issueTicks
                , partOfWithoutTicks = partOf
                , workingDirectoryRemoved = isJust $ cdAfter context.input.directory mainRoot $ removedIn made
                }
  where
    mainRoot = context.worktrees.main.path
    fetchOf each =
        let pull = each.candidate.pull
         in PullFetchRefs {number = pull.number, base = pull.base, headBranch = pull.head.branch}


-- | One pull request's plan, read after the fetch, before any write: the
-- two proofs, the worktree's step, the scratch copies, the ignored
-- entries, the base's move, whether GitHub kept the head branch, and the
-- outcome a proof decides ('keptBy'), else planned.
planOne
    :: (Git :> es, GitWorktree :> es) => Context -> MergedCandidate -> ExceptT PullFinishError (Eff es) PullFinishEntry
planOne context each = do
    remoteBase <- revision $ RemoteBranch base
    commitHere <- isJust <$> revision (CommitById each.commit)
    remote <- case remoteBase of
        Nothing -> pure RemoteBaseMissing
        Just tip
            | commitHere -> RemoteBaseAt . CommitPresent . ancestryOf <$> ancestor each.commit tip
            | otherwise -> pure $ RemoteBaseAt CommitMissing
    localTip <- revision $ LocalBranch headBranch
    headHere <- isJust <$> revision (CommitById headCommit)
    local <- case localTip of
        Nothing -> pure LocalBranchMissing
        Just tip
            | not headHere -> pure $ LocalBranchAt tip HeadCommitMissing
            | otherwise -> do
                carried <- ancestor tip headCommit
                LocalBranchAt tip . HeadCommitPresent
                    <$> if carried
                        then pure TipCarried
                        else
                            TipAhead
                                <$> beforeWrites PullFinishWorktreeGitFailed (aheadCommits mainRoot headCommit tip)
    remoteHeadTip <- revision $ RemoteBranch headBranch
    localBase <- revision $ LocalBranch base
    baseRead <- case (remoteBase, localBase) of
        (Nothing, _) -> pure BaseRemoteMissing
        (Just tip, Nothing) -> pure $ BaseRemoteAt tip LocalBaseMissing
        (Just tip, Just at)
            | at == tip -> pure $ BaseRemoteAt tip (LocalBaseAt at $ ancestryOf True)
            | otherwise -> BaseRemoteAt tip . LocalBaseAt at . ancestryOf <$> ancestor at tip
    let mergeProof = mergeProofOf MergeFacts {commit = each.commit, base, remote}
        branchProof = branchProofOf BranchFacts {headSha = headCommit, local}
        kept = keptBy mergeProof branchProof
        step = worktreeStepOf each.candidate.holder
        copiesDir = copiesDirectory context.input.stateRoot mainRoot pull.number
        (copies, ignored) = scratchCopiesOf context.input.scratch copiesDir each.candidate.holder
    holder <- case baseHolderSourceOf step kept of
        MainAfterSwitch path -> pure $ Just BaseHolder {path, changed = False}
        HolderAsListed -> baseHolderNow
    pure
        PullFinishEntry
            { number = pull.number
            , base
            , head = headBranch
            , mergeProof
            , branchProof
            , worktree = step
            , copies = ScratchCopies copiesDir <$> nonEmpty copies
            , ignored
            , baseMove = baseMoveOf BaseFacts {base = baseRead, holder}
            , remoteHead = if isJust remoteHeadTip then HeadKeptOnRemote else HeadGone
            , outcome = maybe OutcomePlanned OutcomeKept kept
            }
  where
    pull = each.candidate.pull
    base = pull.base
    headBranch = pull.head.branch
    headCommit = pull.head.sha
    mainRoot = context.worktrees.main.path
    revision = beforeWrites PullFinishWorktreeGitFailed . revisionCommit mainRoot
    ancestor older newer = beforeWrites PullFinishGitFailed $ isAncestor mainRoot older newer
    -- The worktree that has the base checked out now, with whether it
    -- has a tracked change.
    baseHolderNow = case find ((== Just base) . (.branch)) (context.worktrees.main : context.worktrees.linked) of
        Nothing -> pure Nothing
        Just tree -> do
            rows <- beforeWrites PullFinishWorktreeGitFailed $ statusWithIgnored tree.path
            pure $ Just BaseHolder {path = tree.path, changed = any isTrackedRow rows}


-- | One issue's ticks: nothing sent when each is present already; else
-- its body read at the start with every tick applied, replaced once,
-- then read back, which must hold each tick's ticked line at its line
-- number. The request is sent the same way in either mode; under
-- @--dry-run@ the interpreter the wiring installed answers it unsent.
tickIssue :: (IssueWrites :> es, Issues :> es) => Context -> Issue -> [Tick] -> Writing es IssueTicks
tickIssue context issue ticks = case issueWriteOf ticks issue.body of
    Nothing -> pure IssueTicks {issue = issue.number, ticks, write = TicksUnchanged}
    Just body -> do
        answer <-
            afterChecks context (\failure -> PullFinishTickWriteFailed TickWriteData {issue = issue.number, failure}) $
                replaceIssueBody context.input.repository issue.number body
        case answer of
            NotSent request -> pure IssueTicks {issue = issue.number, ticks, write = TicksNotSent request}
            Posted _ -> do
                wrote $ TicksWritten issue.number
                back <- afterChecks context PullFinishGitHubUnread $ getIssue context.input.repository issue.number
                unless (readBackHolds ticks back.body) $ stopWith context $ PullFinishTickReadBack issue.number
                pure IssueTicks {issue = issue.number, ticks, write = TicksReplaced}


-- | One pull request's local writes under 'Post', as its plan says:
-- none for a failed merge proof; the base's move alone for a failed
-- branch proof; else each scratch file copied and removed, the worktree
-- removed or the main checkout switched, the branch deleted when
-- carried, then the base moved; a write git declines ends the pull
-- request there. Under 'DryRun' the plan as it is.
finishOne :: (GitWorktree :> es, Files :> es) => Context -> PullFinishEntry -> Writing es PullFinishEntry
finishOne context entry = case (context.input.mode, entry.outcome) of
    (DryRun, _) -> pure entry
    (Post, OutcomeKept KeptByMergeProof) -> pure entry
    (Post, OutcomeKept KeptByBranchProof) -> do
        moved <- movedBase context entry
        pure entry {outcome = either (OutcomeKeptBaseDeclined . (.output)) (const entry.outcome) moved}
    (Post, OutcomePlanned) -> do
        for_ (maybe [] (toList . (.files)) entry.copies) $ copiedAside context
        switchedOrRemoved <- case entry.worktree of
            RemoveLinked path -> made StepRemoveWorktree (WorktreeRemoved path) $ removeWorktree mainRoot path
            SwitchMain _ ->
                made StepSwitch (MainSwitched entry.base) $ case switchOf entry.baseMove of
                    SwitchToNewBase -> switchToNewBranch mainRoot entry.base
                    SwitchToLocalBase -> switchToBranch mainRoot entry.base
            NoWorktree -> pure $ Right ()
        answerSoFar <- case (switchedOrRemoved, entry.branchProof) of
            (Right (), BranchCarried _) ->
                made StepDeleteBranch (BranchDeleted entry.head) $ deleteBranch mainRoot entry.head
            (other, _) -> pure other
        case answerSoFar of
            Left declined -> pure entry {outcome = OutcomeDeclined declined}
            Right () -> do
                moved <- movedBase context entry
                pure entry {outcome = either OutcomeDeclined (const OutcomeDone) moved}
    (Post, OutcomeDone) -> pure entry
    (Post, OutcomeDeclined _) -> pure entry
    (Post, OutcomeKeptBaseDeclined _) -> pure entry
  where
    mainRoot = context.worktrees.main.path
    made step write action = do
        answer <- afterChecks context PullFinishWorktreeGitFailed action
        case answer of
            WriteTaken -> wrote write >> pure (Right ())
            WriteDeclined output -> pure $ Left StepDeclinedData {step, output}


-- | A scratch file copied to its copy, then removed, then read back
-- gone.
copiedAside :: (Files :> es) => Context -> ScratchCopy -> Writing es ()
copiedAside context scratch = do
    afterChecks context PullFinishFileFailed $ copyFile scratch.path scratch.copy
    wrote $ ScratchCopied scratch.copy
    afterChecks context PullFinishFileFailed $ removeFileAnsweringFailure scratch.path
    stayed <- lift $ lift $ pathExists scratch.path
    if stayed then stopWith context $ PullFinishFileStayed scratch.path else wrote $ ScratchRemoved scratch.path


-- | The base's fast-forward, when the plan has one and it is still due
-- ('baseMoveDue': an earlier pull request of the run may have moved it):
-- by @git merge --ff-only@ in the worktree that has the base, else its
-- ref moved while it still points at the tip read; git declining it ends
-- the pull request.
movedBase :: (GitWorktree :> es) => Context -> PullFinishEntry -> Writing es (Either StepDeclinedData ())
movedBase context entry = case entry.baseMove of
    BaseFastForward move -> do
        now <- afterChecks context PullFinishWorktreeGitFailed $ revisionCommit mainRoot (LocalBranch entry.base)
        if not (baseMoveDue move now)
            then pure $ Right ()
            else do
                answer <- afterChecks context PullFinishWorktreeGitFailed $ moveOf move entry.base
                case answer of
                    WriteTaken -> wrote (BaseMoved entry.base) >> pure (Right ())
                    WriteDeclined output -> pure $ Left StepDeclinedData {step = StepMoveBase, output}
    BaseUnchanged _ -> pure $ Right ()
    NoLocalBase -> pure $ Right ()
    BaseDiverged _ -> pure $ Right ()
    BaseHeldByChange _ -> pure $ Right ()
    BaseNotOnRemote -> pure $ Right ()
  where
    mainRoot = context.worktrees.main.path
    moveOf move base = case move.holder of
        Just tree -> fastForwardBranch tree base
        Nothing -> moveBranchRef mainRoot base move.to move.from


-- | A read before any write, lifted into the run's error.
beforeWrites :: (Monad m) => (failure -> PullFinishFailure) -> m (Either failure a) -> ExceptT PullFinishError m a
beforeWrites wrap reading = ExceptT $ first (unwritten . wrap) <$> reading


-- | A failure with no write made, so no @cd@ line.
unwritten :: PullFinishFailure -> PullFinishError
unwritten failure = PullFinishError {failure, writes = [], cd = Nothing}


-- | A read or a write after the pre-checks, lifted into the run's error
-- with every write made so far and the @cd@ line they call for.
afterChecks
    :: (Monad m)
    => Context
    -> (failure -> PullFinishFailure)
    -> m (Either failure a)
    -> StateT [PullFinishWrite] (ExceptT PullFinishError m) a
afterChecks context wrap reading = do
    answered <- lift $ lift reading
    either (stopWith context . wrap) pure answered


-- | Stop the run with the failure, every write made so far and the
-- @cd@ line they call for.
stopWith :: (Monad m) => Context -> PullFinishFailure -> StateT [PullFinishWrite] (ExceptT PullFinishError m) a
stopWith context failure = do
    madeSoFar <- get
    lift $
        throwE
            PullFinishError
                { failure
                , writes = reverse madeSoFar
                , cd = cdAfter context.input.directory context.worktrees.main.path $ removedIn madeSoFar
                }


-- | One more write made.
wrote :: (Monad m) => PullFinishWrite -> StateT [PullFinishWrite] m ()
wrote write = modify' (write :)
