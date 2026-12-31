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
remote-tracking refs and @FETCH_HEAD@. The worktrees are listed from the root the wiring
located, which may be a linked worktree the run removes; every call
after that names a path the listing gave: the main checkout's root for
the fetch, the reads of refs and commits and every write, the worktree
it reads for a status or a gitlinks read, and the base's worktree for a
fast-forward. Each pull request's local writes are
"AgentSessionTools.Pull.Finish.LocalWrites"'s: before them the worktrees,
the head branch's tip and the base are read again, so a write an earlier
pull request of the run made reads as made and is skipped, the base's
move is decided again from what is read, and a fact an earlier one
moved that nothing read can decide again stops that pull request, none
of its local writes made. The types are
"AgentSessionTools.Pull.Finish.Types".
-}
module AgentSessionTools.Pull.Finish
    ( finishPulls
    ) where

import Control.Monad (filterM, unless)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT, throwE)
import Control.Monad.Trans.State.Strict (evalStateT, get)
import Data.Bifunctor (first)
import Data.Foldable (find, toList)
import Data.List (nub, sort)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (isJust)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (Files, pathExists, pathKind)
import AgentSessionTools.Git (Git, StatusLetter (..), StatusRow (..), isAncestor)
import AgentSessionTools.Git.Worktree
    ( GitWorktree
    , PullFetchRefs (..)
    , Revision (..)
    , Worktree (..)
    , WorktreeList (..)
    , aheadCommits
    , fetchPullRefs
    , gitlinkPaths
    , listWorktrees
    , revisionCommit
    , statusWithIgnored
    )
import AgentSessionTools.GitHub.Effect.IssueWrites (IssueWrites, replaceIssueBody)
import AgentSessionTools.GitHub.Effect.Issues (Issues, getIssue)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getPullWithMerge)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullWithMerge (..), isMergedPull)
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Pull.Finish.LocalWrites
    ( Context (..)
    , Writing
    , afterChecks
    , baseReadBy
    , finishOne
    , holderBy
    , stopWith
    , wrote
    )
import AgentSessionTools.Pull.Finish.Types
    ( IssueTicks (..)
    , PullFinishEntry (..)
    , PullFinishError (..)
    , PullFinishFailure (..)
    , PullFinishInput (..)
    , PullFinishOutcome (..)
    , PullFinishRefusedPull
    , PullFinishReport (..)
    , PullFinishWrite (..)
    , RemoteHead (..)
    , ScratchCopies (..)
    , Tick
    , TickWriteData (..)
    , TicksWrite (..)
    , copiesDirectory
    , removedIn
    )
import AgentSessionTools.Pull.Internal.Finish
    ( BaseFacts (..)
    , BranchFacts (..)
    , CarriedRead (..)
    , CommitRead (..)
    , HeadRead (..)
    , LocalBranchRead (..)
    , MergeFacts (..)
    , RemoteBaseRead (..)
    , ancestryOf
    , baseHolderSourceOf
    , baseMoveOf
    , branchProofOf
    , cdAfter
    , issueWriteOf
    , keptBy
    , mergeProofOf
    , partOfIssuesWithoutTicks
    , readBackHolds
    , scratchCopiesOf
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
        submodules <- filterM (\sub -> lift $ pathExists (tree.path </> sub </> ".git")) gitlinks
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
    baseRead <- baseReadBy revision ancestor base
    let mergeProof = mergeProofOf MergeFacts {commit = each.commit, base, remote}
        branchProof = branchProofOf BranchFacts {headSha = headCommit, local}
        kept = keptBy mergeProof branchProof
        step = worktreeStepOf each.candidate.holder
        copiesDir = copiesDirectory context.input.stateRoot mainRoot pull.number
        (copies, ignored) = scratchCopiesOf context.input.scratch copiesDir each.candidate.holder
    holder <- holderBy status context.worktrees base $ baseHolderSourceOf step kept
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
    status = beforeWrites PullFinishWorktreeGitFailed . statusWithIgnored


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


-- | A read before any write, lifted into the run's error.
beforeWrites :: (Monad m) => (failure -> PullFinishFailure) -> m (Either failure a) -> ExceptT PullFinishError m a
beforeWrites wrap reading = ExceptT $ first (unwritten . wrap) <$> reading


-- | A failure with no write made, so no @cd@ line.
unwritten :: PullFinishFailure -> PullFinishError
unwritten failure = PullFinishError {failure, writes = [], cd = Nothing}
