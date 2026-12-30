{- | What @pr finish@ decides: what it refuses before any write
('finishRefusals' over each pull request's 'ClosingCandidate'), the
merge proof ('mergeProofOf'), the branch proof ('branchProofOf'), the
base's move ('baseMoveOf'), which proof keeps a pull request's local
state ('keptBy'), whether the tool's working directory went with a
removed worktree ('cdAfter'), and the issues a body names after @Part
of@ with no @Ticks:@ line ('unnamedIssues'). Pure; the reads that give
the facts are "AgentSessionTools.Pull.Finish"'s.
-}
module AgentSessionTools.Pull.Internal.Finish
    ( ClosingCandidate (..)
    , HolderFacts (..)
    , LinkedFacts (..)
    , MainFacts (..)
    , finishRefusals
    , tickRefusal
    , MergeFacts (..)
    , mergeProofOf
    , BranchFacts (..)
    , branchProofOf
    , BaseFacts (..)
    , BaseHolder (..)
    , baseMoveOf
    , keptBy
    , cdAfter
    , unnamedIssues
    ) where

import Data.List (isPrefixOf, sortOn)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Map.Strict (Map)
import Data.Text (Text)
import System.FilePath (addTrailingPathSeparator)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (PathKind (..))
import AgentSessionTools.Git (RangeCommit, StatusLetter (..), StatusRow (..))
import AgentSessionTools.Git.Worktree (WorktreeLock (..))
import AgentSessionTools.GitHub.Pull (CloseOutStanding (..), PullCloseOut (..), PullHead (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository, Sha)
import AgentSessionTools.Pull.Finish.Types
    ( BaseDivergedData (..)
    , BaseElsewhereData (..)
    , BaseFastForwardData (..)
    , BaseMove (..)
    , BranchAheadData (..)
    , BranchProof (..)
    , FinishRefusal (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , RefusedFinish (..)
    , ScratchKindData (..)
    , ScratchSetting (..)
    , TickElsewhereData (..)
    , TickSeveralData (..)
    , TickWordsData (..)
    , UnnamedIssue (..)
    , UntrackedData (..)
    , WorktreePathData (..)
    , WorktreeRowData (..)
    )
import AgentSessionTools.Pull.Internal.Ticks (Box (..), TickName (..), TickProblem (..), partOfIssues, tickNames)
import AgentSessionTools.ScratchFiles (ScratchFile (..), ScratchPattern, scratchFilesAmong)


-- | One pull request's facts for the pre-checks: the pull request as
-- read, the worktree that holds its head, and what its @Ticks:@ lines
-- refused ('tickRefusal').
data ClosingCandidate = ClosingCandidate
    { closeOut :: PullCloseOut
    -- ^ The pull request as its close-out reads it.
    , holder :: HolderFacts
    -- ^ The worktree that holds its head branch.
    , tickProblems :: [FinishRefusal]
    -- ^ Its @Ticks:@ lines' refusals, in the body's order.
    }


-- | Which worktree holds a pull request's head branch, with what the
-- pre-checks read there.
data HolderFacts
    = -- | A linked worktree.
      HeldByLinked LinkedFacts
    | -- | The main checkout.
      HeldByMain MainFacts
    | -- | None.
      HeldByNone


-- | A linked worktree's facts.
data LinkedFacts = LinkedFacts
    { path :: FilePath
    -- ^ Its root.
    , lock :: WorktreeLock
    -- ^ Whether it is locked.
    , rows :: [StatusRow]
    -- ^ Its status rows, each untracked file and each ignored entry
    -- among them.
    , submodules :: [FilePath]
    -- ^ The submodules checked out there.
    , kinds :: Map FilePath PathKind
    -- ^ The kind of each untracked path a scratch pattern names, by its
    -- path from the root.
    }


-- | The main checkout's facts, when it holds the head.
data MainFacts = MainFacts
    { path :: FilePath
    -- ^ Its root.
    , rows :: [StatusRow]
    -- ^ Its status rows.
    , baseElsewhere :: Maybe FilePath
    -- ^ The linked worktree that has the base checked out, if one does.
    }


-- | Every refusal of the run, by pull request in number order, in this
-- order within one: not merged (open, or closed unmerged, which ends its
-- checks); its head in another repository (the head's repository not
-- the profile's, or gone); for a linked worktree holding the head, each
-- tracked change, each untracked file no scratch pattern names, each
-- scratch-named path that is not a plain or an executable file, each
-- checked-out submodule, then its lock; for the main checkout holding it,
-- each tracked change, then the base checked out in a linked worktree;
-- then its @Ticks:@ lines' refusals. 'Nothing' when nothing refuses.
finishRefusals :: Repository -> [ScratchPattern] -> [ClosingCandidate] -> Maybe (NonEmpty RefusedFinish)
finishRefusals repository patterns candidates =
    nonEmpty
        [ RefusedFinish {number = candidate.closeOut.number, refusal}
        | candidate <- sortOn (.closeOut.number) candidates
        , refusal <- refusalsOf candidate
        ]
  where
    refusalsOf candidate = case candidate.closeOut.standing of
        StandingOpen -> [PullStillOpen]
        StandingClosed -> [PullClosedUnmerged]
        StandingMerged _ ->
            forkOf candidate.closeOut
                <> holderRefusals candidate.closeOut.base candidate.holder
                <> candidate.tickProblems
    forkOf closeOut = [HeadInOtherRepository closeOut.head.branch | closeOut.headRepository /= Just repository]
    holderRefusals base = \case
        HeldByNone -> []
        HeldByMain facts ->
            [MainTrackedChange WorktreeRowData {worktree = facts.path, row} | row <- facts.rows, tracked row]
                <> [BaseInLinkedWorktree BaseElsewhereData {base, worktree} | Just worktree <- [facts.baseElsewhere]]
        HeldByLinked facts ->
            let untracked = [row.path | row <- facts.rows, row.index == Untracked]
                named = scratchFilesAmong patterns untracked
                namedPaths = map (.path) named
             in [LinkedTrackedChange WorktreeRowData {worktree = facts.path, row} | row <- facts.rows, tracked row]
                    <> [ UnnamedUntracked UntrackedData {worktree = facts.path, path, setting = settingOf}
                       | path <- untracked
                       , path `notElem` namedPaths
                       ]
                    <> [ ScratchNotAFile ScratchKindData {worktree = facts.path, path, kind}
                       | path <- namedPaths
                       , Just kind <- [Map.lookup path facts.kinds]
                       , not (plainOrExecutable kind)
                       ]
                    <> [SubmoduleCheckedOut WorktreePathData {worktree = facts.path, path} | path <- facts.submodules]
                    <> [WorktreeLocked facts.path | facts.lock == Locked]
    settingOf = if null patterns then NoPatternInUse else PatternsInUse
    tracked row = row.index `notElem` [Untracked, Ignored]
    plainOrExecutable = \case
        PlainPath -> True
        ExecutablePath -> True
        LinkPath -> False
        DirectoryPath -> False
        OtherPath -> False


-- | A @Ticks:@ line's refusal from why it ticks no box. From the words
-- @Ship@ on issue 34 matching no box it is 'TickMatchesNone' with them.
tickRefusal :: TickName -> TickProblem -> FinishRefusal
tickRefusal name = \case
    NoBoxMatches -> TickMatchesNone TickWordsData {issue = name.issue, words = name.words}
    SeveralBoxesMatch lineNumbers ->
        TickMatchesSeveral TickSeveralData {issue = name.issue, words = name.words, lineNumbers}
    BoxTickedElsewhere box ->
        TickTakenElsewhere TickElsewhereData {issue = name.issue, lineNumber = box.lineNumber, line = box.line}


-- | What the merge proof reads after the fetch.
data MergeFacts = MergeFacts
    { commit :: Sha
    -- ^ The commit GitHub put on the base.
    , base :: Branch
    -- ^ The base.
    , remoteBase :: Maybe Sha
    -- ^ @origin/\<base\>@'s tip; 'Nothing' when it is not there.
    , commitHere :: Bool
    -- ^ Whether the commit is in this clone.
    , onBase :: Maybe Bool
    -- ^ Whether the commit is @origin/\<base\>@'s tip or an ancestor of
    -- it; 'Nothing' when either is not here, so it was not read.
    }


-- | The merge proof, the first that fits: no @origin/\<base\>@, the
-- commit not here, on the base, not on it.
mergeProofOf :: MergeFacts -> MergeProof
mergeProofOf facts = case (facts.remoteBase, facts.commitHere, facts.onBase) of
    (Nothing, _, _) -> MergeUnreadableHere $ NoRemoteBase facts.base
    (Just _, False, _) -> MergeUnreadableHere $ MergeCommitAbsent facts.commit
    (Just _, True, Just True) -> MergeOnBase facts.commit
    (Just _, True, _) -> MergeNotOnBase facts.commit


-- | What the branch proof reads after the fetch.
data BranchFacts = BranchFacts
    { localTip :: Maybe Sha
    -- ^ The local branch named like the head; 'Nothing' when none is.
    , headSha :: Sha
    -- ^ The head commit the pull request carried.
    , headHere :: Bool
    -- ^ Whether that commit is in this clone.
    , carried :: Maybe Bool
    -- ^ Whether the local tip is the head commit or an ancestor of it;
    -- 'Nothing' when it was not read.
    , ahead :: [RangeCommit]
    -- ^ The local branch's commits the head commit lacks, read when it
    -- was not carried.
    }


-- | The branch proof, the first that fits: no local branch, the head
-- commit not here, carried, ahead.
branchProofOf :: BranchFacts -> BranchProof
branchProofOf facts = case (facts.localTip, facts.headHere, facts.carried) of
    (Nothing, _, _) -> NoLocalBranch
    (Just _, False, _) -> BranchUnreadable facts.headSha
    (Just tip, True, Just True) -> BranchCarried tip
    (Just tip, True, _) -> BranchAhead BranchAheadData {tip, commits = facts.ahead}


-- | What the base's move reads after the fetch.
data BaseFacts = BaseFacts
    { remoteBase :: Maybe Sha
    -- ^ @origin/\<base\>@'s tip; 'Nothing' when it is not there.
    , localBase :: Maybe Sha
    -- ^ The local base's tip; 'Nothing' when there is none.
    , holder :: Maybe BaseHolder
    -- ^ The worktree that has the base checked out when it moves.
    , localInRemote :: Maybe Bool
    -- ^ Whether the local tip is an ancestor of @origin/\<base\>@'s;
    -- 'Nothing' when it was not read.
    }


-- | The worktree that has the base checked out.
data BaseHolder = BaseHolder
    { path :: FilePath
    -- ^ Its root.
    , changed :: Bool
    -- ^ Whether it has a tracked change.
    }


-- | The base's move, the first that fits: no @origin/\<base\>@, no local
-- base, its worktree with a tracked change, at the remote tip already, a
-- fast-forward, diverged.
baseMoveOf :: BaseFacts -> BaseMove
baseMoveOf facts = case (facts.remoteBase, facts.localBase) of
    (Nothing, _) -> BaseNotOnRemote
    (Just _, Nothing) -> NoLocalBase
    (Just remote, Just local)
        | Just held <- facts.holder, held.changed -> BaseHeldByChange held.path
        | local == remote -> BaseUnchanged local
        | facts.localInRemote == Just True ->
            BaseFastForward BaseFastForwardData {from = local, to = remote, holder = (.path) <$> facts.holder}
        | otherwise -> BaseDiverged BaseDivergedData {local, remote}


-- | Which proof keeps a pull request's local state: the merge proof
-- unless the commit is on the base; else the branch proof when the
-- branch is ahead or unreadable; else none.
keptBy :: MergeProof -> BranchProof -> Maybe KeptBy
keptBy merge branch = case merge of
    MergeOnBase _ -> case branch of
        NoLocalBranch -> Nothing
        BranchCarried _ -> Nothing
        BranchAhead _ -> Just KeptByBranchProof
        BranchUnreadable _ -> Just KeptByBranchProof
    MergeNotOnBase _ -> Just KeptByMergeProof
    MergeUnreadableHere _ -> Just KeptByMergeProof


-- | The main checkout's root when the working directory (the first path)
-- is a removed worktree or under one; else 'Nothing'. From @\/wt\/sub@,
-- the main checkout @\/w@ and the removed @\/wt@ it is @\/w@; from
-- @\/wt2@ it is 'Nothing'.
cdAfter :: FilePath -> FilePath -> [FilePath] -> Maybe FilePath
cdAfter directory mainRoot removed
    | any inside removed = Just mainRoot
    | otherwise = Nothing
  where
    inside path = directory == path || addTrailingPathSeparator path `isPrefixOf` directory


-- | The issues the pull request's body names after @Part of@ that no
-- @Ticks:@ line of it names, each once. From a body with @Part of #11@
-- and no tick line it is #11.
unnamedIssues :: PullNumber -> Text -> [UnnamedIssue]
unnamedIssues pull body =
    [UnnamedIssue {pull, issue} | issue <- partOfIssues body, issue `notElem` map (.issue) (tickNames body)]
