{- | What @pr finish@ refuses before any write: 'pullFinishRefusals' over
each pull request's 'PullFinishCandidate' (the worktree that holds its
head, 'HolderFacts', and its @Ticks:@ lines' refusals and ticks), the
refusals and the ticks a pull request's @Ticks:@ lines make
('tickRefusalsOf', over each 'PullTickName'), and each issue read with
the run's ticks on it ('issueTicksOf'). Split by topic from
"AgentSessionTools.Pull.Internal.Finish", which holds the proofs, the
base's move and the writes' decisions. Pure; the reads that give the
facts are "AgentSessionTools.Pull.Finish"'s.
-}
module AgentSessionTools.Pull.Internal.FinishRefusals
    ( PullFinishCandidate (..)
    , HolderFacts (..)
    , LinkedFacts (..)
    , MainFacts (..)
    , MergedCandidate (..)
    , pullFinishRefusals
    , PullTickName (..)
    , tickRefusalsOf
    , issueTicksOf
    ) where

import Data.Foldable (toList)
import Data.List (sortOn)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Map.Strict (Map)

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (PathKind, isFileKind)
import AgentSessionTools.Git (StatusLetter (..), StatusRow (..), isTrackedRow)
import AgentSessionTools.Git.Worktree (WorktreeLock (..))
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullHeadRepository (..), PullMergeState (..), PullWithMerge (..))
import AgentSessionTools.GitHub.Types (PullNumber, Sha)
import AgentSessionTools.Pull.Finish.Types
    ( BaseInLinkedData (..)
    , PullFinishRefusal (..)
    , PullFinishRefusedPull (..)
    , ScratchKindData (..)
    , ScratchSetting (..)
    , Tick (..)
    , TickOtherPullData (..)
    , TickSeveralData (..)
    , TickWordsData (..)
    , UntrackedData (..)
    , WorktreePathData (..)
    , WorktreeRowData (..)
    )
import AgentSessionTools.Pull.Internal.Ticks
    ( Box (..)
    , TickName (..)
    , TickProblem (..)
    , boxesOf
    , matchTick
    , sharedTicks
    )
import AgentSessionTools.ScratchFiles (ScratchFile (..), ScratchPattern, scratchFilesAmong)


-- | One pull request's facts for the pre-checks: the pull request as
-- read, the worktree that holds its head, what its @Ticks:@ lines refused
-- and the ticks they make.
data PullFinishCandidate = PullFinishCandidate
    { pull :: PullWithMerge
    -- ^ The pull request as read for its merge.
    , holder :: HolderFacts
    -- ^ The worktree that holds its head branch.
    , tickRefusals :: [PullFinishRefusal]
    -- ^ Its @Ticks:@ lines' refusals, in the body's order.
    , ticks :: [(IssueNumber, Tick)]
    -- ^ The ticks its @Ticks:@ lines make, each with its issue.
    }


-- | Which worktree holds a pull request's head branch, with what the
-- pre-checks read there.
data HolderFacts
    = -- | A linked worktree.
      HeldByLinked LinkedFacts
    | -- | The main checkout.
      HeldByMain MainFacts
    | -- | None: no worktree has the branch, or the pull request is not
      -- merged, so no worktree was read.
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
    -- ^ The submodules checked out there: its gitlinks with a @.git@
    -- entry at their path.
    , kinds :: Map FilePath PathKind
    -- ^ The kind of each untracked or ignored path a scratch pattern
    -- names, by its path from the root.
    }


-- | The main checkout's facts, when it holds the head.
data MainFacts = MainFacts
    { path :: FilePath
    -- ^ Its root.
    , rows :: [StatusRow]
    -- ^ Its status rows.
    , baseInLinked :: Maybe FilePath
    -- ^ The linked worktree that has the base checked out, if one does.
    }


-- | Every refusal of the run, by pull request in number order: for a
-- pull request not merged, open or closed unmerged alone; for a merged
-- one, its head in a fork or its head's repository gone; for a linked
-- worktree holding it, each tracked change, each untracked file no
-- scratch pattern names, each scratch-named path that is not a plain or
-- an executable file, each checked-out submodule, then its lock; for the
-- main checkout holding it, each tracked change, then the base checked
-- out in a linked worktree; then its @Ticks:@ lines' refusals, then each
-- box an earlier pull request of the run ticks too ('sharedTicks').
-- When nothing refuses, every pull request is merged, and each is
-- answered with the commit GitHub put on the base, in number order.
pullFinishRefusals
    :: [ScratchPattern]
    -> NonEmpty PullFinishCandidate
    -> Either (NonEmpty PullFinishRefusedPull) (NonEmpty MergedCandidate)
pullFinishRefusals patterns candidates = case fmap checkOne sorted of
    first' :| rest -> foldl combine first' rest
  where
    sorted = NE.sortOn (.pull.number) candidates
    shared = sharedTicks [tick | candidate <- toList sorted, tick <- candidate.ticks]
    -- One pull request: its refusals, or, with none, the merged candidate.
    checkOne candidate = case candidate.pull.merge of
        MergeStateOpen -> refused candidate (PullStillOpen :| [])
        MergeStateClosed -> refused candidate (PullClosedUnmerged :| [])
        MergeStateMerged commit -> case nonEmpty (mergedRefusals candidate) of
            Just refusals -> refused candidate refusals
            Nothing -> Right $ MergedCandidate {candidate, commit} :| []
    refused candidate =
        Left . fmap (\refusal -> PullFinishRefusedPull {number = candidate.pull.number, refusal})
    -- Refusals gather across pull requests; the merged ones gather only
    -- while none refuses.
    combine (Left these) (Left those) = Left (these <> those)
    combine (Left these) (Right _) = Left these
    combine (Right _) (Left those) = Left those
    combine (Right these) (Right those) = Right (these <> those)
    mergedRefusals candidate =
        forkOf candidate.pull
            <> holderRefusals candidate.pull.base candidate.holder
            <> candidate.tickRefusals
            <> [TickSharedInRun data' | (later, data') <- shared, later == candidate.pull.number]
    forkOf pull = case pull.headRepository of
        HeadInBase -> []
        HeadInFork _ -> [HeadInOtherRepository pull.head.branch]
        HeadForkGone -> [HeadRepositoryGone pull.head.branch]
    holderRefusals base = \case
        HeldByNone -> []
        HeldByMain facts ->
            [MainTrackedChange WorktreeRowData {worktree = facts.path, row} | row <- facts.rows, isTrackedRow row]
                <> [BaseInLinkedWorktree BaseInLinkedData {base, worktree} | Just worktree <- [facts.baseInLinked]]
        HeldByLinked facts ->
            let untracked = [row.path | row <- facts.rows, row.index == Untracked]
                namedPaths = map (.path) $ scratchFilesAmong patterns untracked
             in [LinkedTrackedChange WorktreeRowData {worktree = facts.path, row} | row <- facts.rows, isTrackedRow row]
                    <> [ UnnamedUntracked UntrackedData {worktree = facts.path, path, setting = settingOf}
                       | path <- untracked
                       , path `notElem` namedPaths
                       ]
                    <> [ ScratchNotAFile ScratchKindData {worktree = facts.path, path, kind}
                       | path <- namedPaths
                       , Just kind <- [Map.lookup path facts.kinds]
                       , not (isFileKind kind)
                       ]
                    <> [SubmoduleCheckedOut WorktreePathData {worktree = facts.path, path} | path <- facts.submodules]
                    <> [WorktreeLocked facts.path | facts.lock == Locked]
    settingOf = if null patterns then NoPatternInUse else PatternsInUse


-- | A merged pull request's candidate, with the commit GitHub put on
-- the base.
data MergedCandidate = MergedCandidate
    { candidate :: PullFinishCandidate
    -- ^ Its pre-check facts.
    , commit :: Sha
    -- ^ The commit on the base.
    }


-- | A pull request's @Ticks:@ line, with the pull request.
data PullTickName = PullTickName
    { pull :: PullNumber
    -- ^ The pull request whose body holds the line.
    , name :: TickName
    -- ^ The line's issue and words.
    }


-- | A pull request's @Ticks:@ lines' refusals and the ticks they make,
-- against the issues read ('Nothing' for one GitHub does not have), in
-- the body's order: an issue GitHub lacks refused as 'TickIssueAbsent';
-- else the line's match ('matchTick'), refused by why it ticks no box.
-- From one line naming a box of issue 34 not ticked it is no refusal and
-- one tick of issue 34.
tickRefusalsOf :: Map IssueNumber (Maybe Issue) -> [PullTickName] -> ([PullFinishRefusal], [(IssueNumber, Tick)])
tickRefusalsOf issues = foldr gather ([], [])
  where
    gather named (refusals, ticks) = case Map.lookup named.name.issue issues of
        Just (Just issue) -> case matchTick named.pull named.name (boxesOf issue.body) of
            Left problem -> (refusalOf named.name problem : refusals, ticks)
            Right tick -> (refusals, (named.name.issue, tick) : ticks)
        _ -> (TickIssueAbsent (wordsOf named.name) : refusals, ticks)
    wordsOf name = TickWordsData {issue = name.issue, words = name.words}
    refusalOf name = \case
        NoBoxMatches -> TickMatchesNone (wordsOf name)
        SeveralBoxesMatch lineNumbers ->
            TickMatchesSeveral TickSeveralData {issue = name.issue, words = name.words, lineNumbers}
        BoxTickedElsewhere box ->
            TickTakenElsewhere TickOtherPullData {issue = name.issue, lineNumber = box.lineNumber, line = box.line}


-- | Each issue read with the ticks every pull request of the run makes
-- on it, by line number, the issues with none left out. From issue 34
-- read and one tick of it on line 4 it is issue 34 with that tick.
issueTicksOf :: Map IssueNumber (Maybe Issue) -> [(IssueNumber, Tick)] -> [(Issue, [Tick])]
issueTicksOf issues ticks =
    [ (issue, sortOn (.lineNumber) onIssue)
    | Just issue <- Map.elems issues
    , let onIssue = [tick | (number, tick) <- ticks, number == issue.number]
    , not (null onIssue)
    ]
