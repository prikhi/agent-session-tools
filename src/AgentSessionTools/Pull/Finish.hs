{- | @agent-session-tools pr finish@: each merged pull request closed out
in the local checkout. The run: each pull request read (the commit
GitHub put on the base, its head and the head's repository, its base and
its body); the worktrees, the main checkout first; per merged pull
request the worktree holding its head (a linked one with its status rows
(the ignored entries among them), its checked-out submodules and the
kinds of its scratch-named files; or the main checkout with its rows and
the linked worktree that has the base); each issue a @Ticks:@ line names,
read once whatever the number of pull requests naming it; every
pre-check ('AgentSessionTools.Pull.Internal.Finish.finishRefusals')
before any write, any refusal stopping the whole run; one pruning fetch;
per pull request the proofs and the base's move read after it; then the
writes, the ticks first (each issue's body replaced once with every tick
of the run, and read back), then per pull request whose merge proof
passed: each scratch file copied aside and removed, the linked worktree
removed or the main checkout switched to the base, the local branch
deleted when its proof reads carried, and the base moved. A branch proof
that failed or could not be read keeps the worktree and the branch, the
base still moved. Under @--dry-run@ the ticks go to the issue write's
dry-run interpreter, and no local write is made. Every git call after
the list runs in the main checkout (or, for a fast-forward, the
worktree that has the base), never the root the wiring located, which
a removal may take. A write already made reads as unchanged and is
skipped. The types are "AgentSessionTools.Pull.Finish.Types".
-}
module AgentSessionTools.Pull.Finish
    ( finishPulls
    ) where

import Control.Monad (unless)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT, throwE)
import Control.Monad.Trans.State.Strict (StateT, evalStateT, get, modify')
import Data.Bifunctor (first)
import Data.Foldable (find, for_)
import Data.List (nub, sort, sortOn)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (isJust)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (Files, copyFile, deleteFile, pathExists, pathKind)
import AgentSessionTools.Git (Git, GitWriteExit (..), StatusLetter (..), StatusRow (..), isAncestor, rangeCommits)
import AgentSessionTools.Git.Worktree
    ( ClosingFetch (..)
    , GitWorktree
    , GitWorktreeFailure (..)
    , ListedWorktree (..)
    , Revision (..)
    , WorktreeRead (..)
    , WorktreeUnexpectedData (..)
    , checkedOutSubmodules
    , deleteBranch
    , fastForwardBranch
    , fetchClosing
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
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getPullCloseOut)
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber)
import AgentSessionTools.GitHub.Pull (CloseOutStanding (..), PullCloseOut (..), PullHead (..), closeOutMerged)
import AgentSessionTools.GitHub.Types (PullNumber, Sha)
import AgentSessionTools.GitHub.Write (WriteAnswer (..), WriteMode (..))
import AgentSessionTools.Pull.Finish.Types
    ( BaseFastForwardData (..)
    , BaseMove (..)
    , BranchProof (..)
    , ClosingOutcome (..)
    , ClosingStep (..)
    , FinishFailure (..)
    , FinishWrite (..)
    , IssueTicks (..)
    , KeptBy (..)
    , PullClosing (..)
    , PullFinishError (..)
    , PullFinishInput (..)
    , PullFinishReport (..)
    , RefusedFinish
    , RemoteHead (..)
    , ScratchCopy (..)
    , StepDeclinedData (..)
    , Tick (..)
    , TickState (..)
    , TickWriteData (..)
    , TicksWrite (..)
    , WorktreeStep (..)
    , copiesDirectory
    , removedIn
    , tickedLine
    )
import AgentSessionTools.Pull.Internal.Finish
    ( BaseFacts (..)
    , BaseHolder (..)
    , BranchFacts (..)
    , ClosingCandidate (..)
    , HolderFacts (..)
    , LinkedFacts (..)
    , MainFacts (..)
    , MergeFacts (..)
    , baseMoveOf
    , branchProofOf
    , cdAfter
    , finishRefusals
    , keptBy
    , mergeProofOf
    , tickRefusal
    , unnamedIssues
    )
import AgentSessionTools.Pull.Internal.Ticks (Box, TickName (..), bodyLines, boxesOf, matchTick, tickNames, tickedBody)
import AgentSessionTools.ScratchFiles (ScratchFile (..), scratchFilesAmong)


-- | What every step after the list reads by: the input, the worktrees
-- and the main checkout.
data Context = Context
    { input :: PullFinishInput
    -- ^ The run's input.
    , mainTree :: ListedWorktree
    -- ^ The main checkout, the first worktree git lists.
    , linked :: [ListedWorktree]
    -- ^ The linked worktrees.
    }


-- | The run after the pre-checks: the writes made so far, newest first,
-- over the run's error.
type Writing es = StateT [FinishWrite] (ExceptT PullFinishError (Eff es))


-- | Close out the pull requests. The outcomes: every 'RefusedFinish' at
-- once, nothing written (the inner @Left@); the report, one entry per
-- pull request (the inner @Right@); a 'PullFinishError' when a read or
-- a write failed, with the writes made before it and the @cd@ line (the
-- outer @Left@).
finishPulls
    :: (Pulls :> es, Issues :> es, IssueWrites :> es, Git :> es, GitWorktree :> es, Files :> es)
    => PullFinishInput -> Eff es (Either PullFinishError (Either (NonEmpty RefusedFinish) PullFinishReport))
finishPulls input = runExceptT $ do
    closeOuts <-
        traverse (before FinishGitHubUnread . getPullCloseOut input.repository) $ nub $ sort $ NE.toList input.numbers
    listed <- before FinishWorktreeGitFailed $ listWorktrees input.root
    mainTree <- case listed of
        found : _ -> pure found
        [] -> throwE $ unanswered "git listed no worktree"
    let context = Context {input, mainTree, linked = drop 1 listed}
        named =
            [ (closeOut.number, name)
            | closeOut <- closeOuts
            , closeOutMerged closeOut
            , name <- tickNames closeOut.body
            ]
    issuesRead <-
        Map.fromList
            <$> traverse
                (\issue -> (issue,) <$> before FinishGitHubUnread (getIssue input.repository issue))
                (nub $ sort $ map ((.issue) . snd) named)
    candidates <- traverse (candidateOf context issuesRead named) closeOuts
    case finishRefusals input.repository input.scratch candidates of
        Just refusals -> pure $ Left refusals
        Nothing -> Right <$> closeOutAll context issuesRead named candidates
  where
    unanswered why =
        PullFinishError
            { failure =
                FinishWorktreeGitFailed $
                    WorktreeOutputUnexpected WorktreeUnexpectedData {read = ReadListedWorktrees, why}
            , writes = []
            , cd = Nothing
            }


-- | A pull request's pre-check facts: the worktree holding its head and
-- its @Ticks:@ lines' refusals against the issues read.
candidateOf
    :: (GitWorktree :> es, Files :> es)
    => Context
    -> Map IssueNumber Issue
    -> [(PullNumber, TickName)]
    -> PullCloseOut
    -> ExceptT PullFinishError (Eff es) ClosingCandidate
candidateOf context issuesRead named closeOut = do
    holder <- holderOf context closeOut
    let problems =
            [ tickRefusal name problem
            | (pull, name) <- named
            , pull == closeOut.number
            , Left problem <- [matchTick pull name $ boxesIn issuesRead name.issue]
            ]
    pure ClosingCandidate {closeOut, holder, tickProblems = problems}


-- | The boxes of an issue read; none for one not read.
boxesIn :: Map IssueNumber Issue -> IssueNumber -> [Box]
boxesIn issuesRead issue = maybe [] (boxesOf . (.body)) $ Map.lookup issue issuesRead


-- | The worktree that holds a merged pull request's head, with what its
-- pre-checks read there; none read for a pull request not merged.
holderOf :: (GitWorktree :> es, Files :> es) => Context -> PullCloseOut -> ExceptT PullFinishError (Eff es) HolderFacts
holderOf context closeOut
    | not (closeOutMerged closeOut) = pure HeldByNone
    | context.mainTree.branch == Just headBranch = do
        rows <- before FinishWorktreeGitFailed $ statusWithIgnored context.mainTree.path
        let baseElsewhere = (.path) <$> find ((== Just closeOut.base) . (.branch)) context.linked
        pure $ HeldByMain MainFacts {path = context.mainTree.path, rows, baseElsewhere}
    | Just tree <- find ((== Just headBranch) . (.branch)) context.linked = do
        rows <- before FinishWorktreeGitFailed $ statusWithIgnored tree.path
        submodules <- before FinishWorktreeGitFailed $ checkedOutSubmodules tree.path
        let untracked = [row.path | row <- rows, row.index == Untracked]
            namedPaths = map (.path) $ scratchFilesAmong context.input.scratch untracked
        kinds <-
            Map.fromList
                <$> traverse (\path -> (path,) <$> before FinishFileFailed (pathKind $ tree.path </> path)) namedPaths
        pure $ HeldByLinked LinkedFacts {path = tree.path, lock = tree.lock, rows, submodules, kinds}
    | otherwise = pure HeldByNone
  where
    headBranch = closeOut.head.branch


-- | After the pre-checks: the one fetch, each pull request's plan read
-- after it, then the writes (the ticks first, then each pull request's
-- local writes) and the report.
closeOutAll
    :: (IssueWrites :> es, Issues :> es, Git :> es, GitWorktree :> es, Files :> es)
    => Context
    -> Map IssueNumber Issue
    -> [(PullNumber, TickName)]
    -> [ClosingCandidate]
    -> ExceptT PullFinishError (Eff es) PullFinishReport
closeOutAll context issuesRead named candidates = do
    let merged = [(candidate, commit) | candidate <- candidates, StandingMerged commit <- [candidate.closeOut.standing]]
        fetches =
            [ ClosingFetch {number = closeOut.number, base = closeOut.base, headBranch = closeOut.head.branch}
            | (ClosingCandidate {closeOut}, _) <- merged
            ]
    for_ (nonEmpty fetches) $ before FinishWorktreeGitFailed . fetchClosing mainRoot
    plans <- traverse (uncurry $ planOne context) merged
    let ticked =
            [ (issue, ticks)
            | issue <- Map.elems issuesRead
            , let ticks =
                    sortOn
                        (.lineNumber)
                        [ tick
                        | (pull, name) <- named
                        , name.issue == issue.number
                        , Right tick <- [matchTick pull name $ boxesOf issue.body]
                        ]
            , not (null ticks)
            ]
        unnamed = concat [unnamedIssues closeOut.number closeOut.body | (ClosingCandidate {closeOut}, _) <- merged]
    flip evalStateT [] $ do
        issueTicks <- traverse (uncurry $ tickIssue context) ticked
        pulls <- traverse (closeOne context) plans
        made <- get
        pure
            PullFinishReport
                { mode = context.input.mode
                , mainCheckout = mainRoot
                , pulls
                , issueTicks
                , unnamed
                , cd = cdAfter context.input.directory mainRoot $ removedIn made
                }
  where
    mainRoot = context.mainTree.path


-- | One pull request's plan, read after the fetch, before any write: the
-- two proofs, the worktree's step, the scratch copies, the ignored
-- entries, the base's move, whether GitHub kept the head branch, and the
-- outcome a proof decides ('keptBy'), else planned.
planOne
    :: (Git :> es, GitWorktree :> es)
    => Context -> ClosingCandidate -> Sha -> ExceptT PullFinishError (Eff es) PullClosing
planOne context candidate commit = do
    let closeOut = candidate.closeOut
        base = closeOut.base
        headBranch = closeOut.head.branch
        headCommit = closeOut.head.sha
    remoteBase <- revision $ RemoteBranch base
    commitHere <- isJust <$> revision (CommitById commit)
    onBase <- case remoteBase of
        Just tip | commitHere -> Just <$> before FinishGitFailed (isAncestor mainRoot commit tip)
        _ -> pure Nothing
    localTip <- revision $ LocalBranch headBranch
    headHere <- isJust <$> revision (CommitById headCommit)
    carried <- case localTip of
        Just tip | headHere -> Just <$> before FinishGitFailed (isAncestor mainRoot tip headCommit)
        _ -> pure Nothing
    ahead <- case (localTip, carried) of
        (Just tip, Just False) -> before FinishGitFailed $ rangeCommits mainRoot headCommit tip
        _ -> pure []
    remoteHeadTip <- revision $ RemoteBranch headBranch
    localBase <- revision $ LocalBranch base
    let step = case candidate.holder of
            HeldByLinked facts -> RemoveLinked facts.path
            HeldByMain facts -> SwitchMain facts.path
            HeldByNone -> NoWorktree
    holder <- case step of
        SwitchMain path -> pure $ Just BaseHolder {path, changed = False}
        RemoveLinked _ -> baseHolder base
        NoWorktree -> baseHolder base
    localInRemote <- case (localBase, remoteBase) of
        (Just local, Just remote)
            | local /= remote -> Just <$> before FinishGitFailed (isAncestor mainRoot local remote)
        _ -> pure Nothing
    let mergeProof = mergeProofOf MergeFacts {commit, base, remoteBase, commitHere, onBase}
        branchProof = branchProofOf BranchFacts {localTip, headSha = headCommit, headHere, carried, ahead}
        directory = copiesDirectory context.input.stateRoot mainRoot closeOut.number
        (copies, ignored) = case candidate.holder of
            HeldByLinked facts ->
                ( [ ScratchCopy {path = facts.path </> row.path, copy = directory </> row.path}
                  | row <- facts.rows
                  , row.index == Untracked
                  ]
                , [row.path | row <- facts.rows, row.index == Ignored]
                )
            HeldByMain _ -> ([], [])
            HeldByNone -> ([], [])
    pure
        PullClosing
            { number = closeOut.number
            , base
            , head = headBranch
            , mergeProof
            , branchProof
            , worktree = step
            , copies
            , copiesDir = if null copies then Nothing else Just directory
            , ignored
            , baseMove = baseMoveOf BaseFacts {remoteBase, localBase, holder, localInRemote}
            , remoteHead = if isJust remoteHeadTip then HeadKeptOnRemote else HeadGone
            , outcome = maybe ClosingPlanned ClosingKept $ keptBy mergeProof branchProof
            }
  where
    mainRoot = context.mainTree.path
    revision = before FinishWorktreeGitFailed . revisionCommit mainRoot
    -- The worktree that has the base checked out, with whether it has a
    -- tracked change.
    baseHolder base = case find ((== Just base) . (.branch)) (context.mainTree : context.linked) of
        Nothing -> pure Nothing
        Just tree -> do
            rows <- before FinishWorktreeGitFailed $ statusWithIgnored tree.path
            pure $ Just BaseHolder {path = tree.path, changed = any tracked rows}
    tracked row = row.index `notElem` [Untracked, Ignored]


-- | One issue's ticks: nothing sent when each is present already; else
-- its body read at the start with every tick applied, replaced once,
-- then read back, which must hold each tick's line where it was read.
-- Under @--dry-run@ the write's interpreter answers the request.
tickIssue :: (IssueWrites :> es, Issues :> es) => Context -> Issue -> [Tick] -> Writing es IssueTicks
tickIssue context issue ticks
    | all ((== TickPresent) . (.state)) ticks = pure IssueTicks {issue = issue.number, ticks, write = TicksUnchanged}
    | otherwise = do
        answer <-
            after context (\failure -> FinishTickWriteFailed TickWriteData {issue = issue.number, failure}) $
                replaceIssueBody context.input.repository issue.number (tickedBody ticks issue.body)
        case answer of
            NotSent request -> pure IssueTicks {issue = issue.number, ticks, write = TicksNotSent request}
            Posted _ -> do
                wrote $ TicksWritten issue.number
                back <- after context FinishGitHubUnread $ getIssue context.input.repository issue.number
                let backLines = bodyLines back.body
                    holds tick = take 1 (drop (tick.lineNumber - 1) backLines) == [tickedLine tick]
                unless (all holds ticks) $ stopWith context $ FinishTickReadBack issue.number
                pure IssueTicks {issue = issue.number, ticks, write = TicksReplaced}


-- | One pull request's local writes under 'Post', as its plan says:
-- none for a failed merge proof; the base's move alone for a failed
-- branch proof; else each scratch file copied and removed, the worktree
-- removed or the main checkout switched, the branch deleted when
-- carried, then the base moved; a write git declines ends the pull
-- request there. Under 'DryRun' the plan as it is.
closeOne :: (GitWorktree :> es, Files :> es) => Context -> PullClosing -> Writing es PullClosing
closeOne context closing = case (context.input.mode, closing.outcome) of
    (DryRun, _) -> pure closing
    (Post, ClosingKept KeptByMergeProof) -> pure closing
    (Post, ClosingKept KeptByBranchProof) -> withMove closing.outcome
    (Post, _) -> do
        for_ closing.copies $ copiedAside context
        removed <- case closing.worktree of
            RemoveLinked path -> written StepRemoveWorktree (WorktreeRemoved path) $ removeWorktree mainRoot path
            SwitchMain _ ->
                written StepSwitch (MainSwitched closing.base) $ case closing.baseMove of
                    NoLocalBase -> switchToNewBranch mainRoot closing.base
                    _ -> switchToBranch mainRoot closing.base
            NoWorktree -> pure $ Right ()
        deleted <- case (removed, closing.branchProof) of
            (Right (), BranchCarried _) ->
                written StepDeleteBranch (BranchDeleted closing.head) $ deleteBranch mainRoot closing.head
            (other, _) -> pure other
        case deleted of
            Left declined -> pure closing {outcome = ClosingDeclined declined}
            Right () -> withMove ClosingDone
  where
    mainRoot = context.mainTree.path
    withMove outcome = do
        moved <- movedBase context closing
        pure closing {outcome = either ClosingDeclined (const outcome) moved}
    written step write action = do
        answer <- after context FinishWorktreeGitFailed action
        case answer of
            WriteTaken -> wrote write >> pure (Right ())
            WriteDeclined output -> pure $ Left StepDeclinedData {step, output}


-- | A scratch file copied to its copy, then removed, then read back
-- gone.
copiedAside :: (Files :> es) => Context -> ScratchCopy -> Writing es ()
copiedAside context scratch = do
    after context FinishFileFailed $ copyFile scratch.path scratch.copy
    wrote $ ScratchCopied scratch.copy
    after context FinishFileFailed $ deleteFile scratch.path
    stayed <- lift $ lift $ pathExists scratch.path
    if stayed then stopWith context $ FinishFileStayed scratch.path else wrote $ ScratchRemoved scratch.path


-- | The base's fast-forward, when the plan has one and the base is not
-- at its target already (an earlier pull request of the run moved it):
-- by @git merge --ff-only@ in the worktree that has it, else its ref
-- moved from the tip read; git declining it ends the pull request.
movedBase :: (GitWorktree :> es) => Context -> PullClosing -> Writing es (Either StepDeclinedData ())
movedBase context closing = case closing.baseMove of
    BaseFastForward move -> do
        now <- after context FinishWorktreeGitFailed $ revisionCommit mainRoot (LocalBranch closing.base)
        if now == Just move.to
            then pure $ Right ()
            else do
                answer <- after context FinishWorktreeGitFailed $ case move.holder of
                    Just tree -> fastForwardBranch tree closing.base
                    Nothing -> moveBranchRef mainRoot closing.base move.to move.from
                case answer of
                    WriteTaken -> wrote (BaseMoved closing.base) >> pure (Right ())
                    WriteDeclined output -> pure $ Left StepDeclinedData {step = StepMoveBase, output}
    BaseUnchanged _ -> pure $ Right ()
    NoLocalBase -> pure $ Right ()
    BaseDiverged _ -> pure $ Right ()
    BaseHeldByChange _ -> pure $ Right ()
    BaseNotOnRemote -> pure $ Right ()
  where
    mainRoot = context.mainTree.path


-- | A read before any write, lifted into the run's error.
before :: (Monad m) => (failure -> FinishFailure) -> m (Either failure a) -> ExceptT PullFinishError m a
before wrap reading =
    ExceptT $ first (\failure -> PullFinishError {failure = wrap failure, writes = [], cd = Nothing}) <$> reading


-- | A read or a write after the pre-checks, lifted into the run's error
-- with every write made so far and the @cd@ line they call for.
after
    :: (Monad m)
    => Context
    -> (failure -> FinishFailure)
    -> m (Either failure a)
    -> StateT [FinishWrite] (ExceptT PullFinishError m) a
after context wrap reading = do
    answered <- lift $ lift reading
    either (stopWith context . wrap) pure answered


-- | Stop the run with the failure, every write made so far and the
-- @cd@ line they call for.
stopWith :: (Monad m) => Context -> FinishFailure -> StateT [FinishWrite] (ExceptT PullFinishError m) a
stopWith context failure = do
    made <- get
    lift $
        throwE
            PullFinishError
                { failure
                , writes = reverse made
                , cd = cdAfter context.input.directory context.mainTree.path $ removedIn made
                }


-- | One more write made.
wrote :: (Monad m) => FinishWrite -> StateT [FinishWrite] m ()
wrote write = modify' (write :)
