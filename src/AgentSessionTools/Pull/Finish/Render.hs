{- | The text of the @pr finish@ report ('renderPullFinish'): the verdict
line, then one block per pull request (its outcome's line; then its
items one per line: the merge proof, the branch proof with its branch's
deletion and the commits a kept branch holds under it, the worktree's
step, each scratch file's copy, the copies' dir, its path in full, the
ignored entries, the base's move and whether GitHub kept the head
branch, each saying what became of it; then, for a write git declined,
git's exit and its output), one block per issue ticked (its write, each
tick's line as ticked, and under @--dry-run@ the request), a @WARN@ line
per issue named after @Part of@ with no @Ticks:@ line, then the @cd@
line. The tool's own words are ASCII; what it echoes (a path, a branch,
a subject, a body's line, git's output) goes through 'plainText'; the
JSON form keeps them exact. Composed by "AgentSessionTools.Render".
-}
module AgentSessionTools.Pull.Finish.Render
    ( renderPullFinish
    , cdNext
    ) where

import Data.Foldable (toList)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitDeclinedData (..), RangeCommit (..))
import AgentSessionTools.GitHub.Issue (issueNumberText)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , NextCommand (..)
    , NonZeroExit (unNonZeroExit)
    , numberText
    , shortSha
    )
import AgentSessionTools.GitHub.Write (WriteMode (..), writeRequestLine)
import AgentSessionTools.Pull.Finish.Types
    ( BaseDivergedData (..)
    , BaseFastForwardData (..)
    , BaseMove (..)
    , BranchAheadData (..)
    , BranchProof (..)
    , IssueTicks (..)
    , ItemFate (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , MovedFact (..)
    , PartOfWithoutTicks (..)
    , PullFinishEntry (..)
    , PullFinishItem (..)
    , PullFinishOutcome (..)
    , PullFinishReport (..)
    , PullFinishStep (..)
    , RemoteHead (..)
    , ScratchCopies (..)
    , ScratchCopy (..)
    , StepDeclinedData (..)
    , Tick (..)
    , TicksWrite (..)
    , TipMovedData (..)
    , VerdictKind (..)
    , WorktreeMovedData (..)
    , WorktreeStep (..)
    , itemFate
    , pullFinishExit
    , tickedLine
    , verdictKindOf
    )
import AgentSessionTools.Text (count, plainText, quoted, showText)


-- | The report as text. The verdict: @FAIL@ when a pull request was kept,
-- had a write declined, or left its base as it is; else @WARN@ when an
-- issue named after @Part of@ has no @Ticks:@ line; else @OK@; under
-- @--dry-run@ the words @dry run, nothing written but the fetch's
-- remote-tracking refs and FETCH_HEAD@; then each verdict kind counted. Then a block per
-- pull request, a block per issue ticked, the @WARN@ lines, and @next: cd
-- \<main checkout\>@ when the run removed the tool's working directory.
-- From pull request 7 done, merged as @d1@ on @main@, its branch @topic@
-- at @c1@ carried and deleted, its worktree @\/wt@ removed, @main@
-- fast-forwarded from @b0@ and @origin/topic@ gone, the text is
-- @OK: 1 done@, then @#7 done@, @  merge proof: d1 is on origin/main@,
-- @  branch proof: topic at c1 carried by the pull request, deleted@,
-- @  worktree: \/wt removed@, @  base: main fast-forward b0 -> d1, moved@
-- and @  head: origin/topic gone (GitHub deleted the branch)@.
renderPullFinish :: PullFinishReport -> Text
renderPullFinish report =
    T.unlines $
        verdict
            : concatMap (entryLines report.mode) (toList report.pulls)
                <> concatMap issueLines report.issueTicks
                <> map partOfLine report.partOfWithoutTicks
                <> [ "next: " <> next.unNextCommand
                   | report.workingDirectoryRemoved
                   , let next = cdNext report.mainCheckout
                   ]
  where
    verdict = marker <> dryRunWords <> T.intercalate ", " counts
    marker
        | pullFinishExit report /= Done = "FAIL: "
        | not (null report.partOfWithoutTicks) = "WARN: "
        | otherwise = "OK: "
    dryRunWords = case report.mode of
        DryRun -> "dry run, nothing written but the fetch's remote-tracking refs and FETCH_HEAD; "
        Post -> ""
    counts =
        [ showText found <> " " <> kindWord kind
        | kind <- [minBound .. maxBound]
        , let found = length [() | entry <- toList report.pulls, verdictKindOf entry == kind]
        , found > 0
        ]
    partOfLine named =
        "WARN: pull request #"
            <> numberText named.pull
            <> " is part of issue #"
            <> issueNumberText named.issue
            <> ", which no Ticks line of its body names (- Ticks: #"
            <> issueNumberText named.issue
            <> " <the box's opening words>)"


-- | A verdict kind's word.
kindWord :: VerdictKind -> Text
kindWord = \case
    VerdictDone -> "done"
    VerdictPlanned -> "planned"
    VerdictKept -> "kept"
    VerdictDeclined -> "declined"
    VerdictBaseLeft -> "base left as it is"
    VerdictMoved -> "stopped"


-- | The @cd@ next command to the main checkout, its root through the
-- shell quoting of "AgentSessionTools.Text" ('quoted'). From @\/w@ it is
-- @cd \'\/w\'@.
cdNext :: FilePath -> NextCommand
cdNext root = NextCommand $ "cd " <> quoted (T.pack root)


-- | One pull request's lines: its outcome's line, then its items, then
-- git's output for a write it declined.
entryLines :: WriteMode -> PullFinishEntry -> [Text]
entryLines mode entry =
    blockFirstLine
        : map ("  " <>) items
            <> declinedLines
  where
    pull = "#" <> numberText entry.number
    fate = itemFate mode entry.outcome
    blockFirstLine = case entry.outcome of
        OutcomeKept KeptByMergeProof -> pull <> " kept by the merge proof: nothing local written"
        OutcomeKept KeptByBranchProof ->
            pull <> " kept by the branch proof: this pull request removed none of its worktree, scratch files or branch"
        OutcomeKeptBaseDeclined _ ->
            pull <> " kept by the branch proof, then git declined the base's fast-forward"
        OutcomeDeclined declined -> pull <> " declined: git declined " <> stepWords declined.step
        OutcomeMoved fact ->
            pull
                <> " stopped: something other than this run moved "
                <> movedWords fact
                <> "; nothing local written"
        OutcomeDone -> pull <> " " <> kindWord (verdictKindOf entry)
        OutcomePlanned -> pull <> " " <> kindWord (verdictKindOf entry)
    declinedLines = case entry.outcome of
        OutcomeDeclined declined -> outputLines declined.output
        OutcomeKeptBaseDeclined output -> outputLines output
        OutcomeMoved _ -> []
        OutcomeKept _ -> []
        OutcomeDone -> []
        OutcomePlanned -> []
    outputLines output =
        ("  git exited " <> showText output.code.unNonZeroExit <> ":")
            : map (("    " <>) . plainText) (T.lines output.stderr <> T.lines output.stdout)
    items =
        [mergeWords entry.mergeProof, branchWords entry.branchProof]
            <> aheadLines entry.branchProof
            <> worktreeWords entry.worktree
            <> concat
                [ [ "scratch: "
                        <> plainText (T.pack copy.path)
                        <> " -> "
                        <> plainText (T.pack copy.copy)
                        <> " "
                        <> scratchFate (fate ItemScratch)
                  | copy <- toList copies.files
                  ]
                    <> ["copies: " <> plainText (T.pack copies.dir) | copiesListed (fate ItemScratch)]
                | Just copies <- [entry.copies]
                ]
            <> [ "ignored: " <> plainText (T.pack path) <> " " <> ignoredFate (fate ItemWorktree)
               | path <- entry.ignored
               ]
            <> [baseWords entry.base entry.baseMove (fate ItemBase), headWords]
    headWords = case entry.remoteHead of
        HeadGone -> "head: origin/" <> branchWord entry.head <> " gone (GitHub deleted the branch)"
        HeadKeptOnRemote ->
            "head: origin/" <> branchWord entry.head <> " kept by GitHub (the tool never deletes a remote branch)"
    mergeWords = \case
        MergeOnBase sha -> "merge proof: " <> shortSha sha <> " is on origin/" <> branchWord entry.base
        MergeNotOnBase sha -> "merge proof: FAIL " <> shortSha sha <> " is not on origin/" <> branchWord entry.base
        MergeUnreadableHere (MergeCommitAbsent sha) ->
            "merge proof: FAIL unreadable, " <> shortSha sha <> " is not in this clone after the fetch"
        MergeUnreadableHere (NoRemoteBase base) ->
            "merge proof: FAIL unreadable, origin/" <> branchWord base <> " is not here: the remote has no such base"
    branchWords = \case
        NoLocalBranch -> "branch proof: no local branch " <> branchWord entry.head
        BranchCarried tip ->
            "branch proof: "
                <> branchWord entry.head
                <> " at "
                <> shortSha tip
                <> " carried by the pull request, "
                <> deletionFate (fate ItemBranch)
        BranchAhead ahead ->
            "branch proof: FAIL "
                <> branchWord entry.head
                <> " at "
                <> shortSha ahead.tip
                <> " holds "
                <> count (length ahead.commits) "commit"
                <> " the pull request's head lacks, kept"
        BranchUnreadable sha ->
            "branch proof: FAIL unreadable, the head " <> shortSha sha <> " is not in this clone after the fetch"
    aheadLines = \case
        BranchAhead ahead -> ["  " <> shortSha commit.sha <> " " <> plainText commit.subject | commit <- ahead.commits]
        NoLocalBranch -> []
        BranchCarried _ -> []
        BranchUnreadable _ -> []
    worktreeWords = \case
        RemoveLinked path -> ["worktree: " <> plainText (T.pack path) <> " " <> removalFate (fate ItemWorktree)]
        SwitchMain path ->
            [ "worktree: the main checkout "
                <> plainText (T.pack path)
                <> " "
                <> switchFate (fate ItemWorktree)
                <> " "
                <> branchWord entry.base
            ]
        NoWorktree -> ["worktree: none holds " <> branchWord entry.head]


-- | A linked worktree's removal by its fate.
removalFate :: ItemFate -> Text
removalFate = \case
    FateMade -> "removed"
    FateToMake -> "to remove"
    FateKept -> "kept"
    FateNotReached -> "not removed, an earlier write declined"
    FateDeclined -> "not removed: git declined its removal"
    FateStopped -> "not removed, stopped"


-- | The main checkout's switch by its fate, before the base's name.
switchFate :: ItemFate -> Text
switchFate = \case
    FateMade -> "switched to"
    FateToMake -> "to switch to"
    FateKept -> "kept, not switched to"
    FateNotReached -> "not switched, an earlier write declined, to"
    FateDeclined -> "not switched: git declined the switch to"
    FateStopped -> "not switched, stopped, to"


-- | The local branch's deletion by its fate.
deletionFate :: ItemFate -> Text
deletionFate = \case
    FateMade -> "deleted"
    FateToMake -> "to delete"
    FateKept -> "kept"
    FateNotReached -> "not deleted, an earlier write declined"
    FateDeclined -> "not deleted: git declined its deletion"
    FateStopped -> "not deleted, stopped"


-- | A scratch file's copy and removal by its fate.
scratchFate :: ItemFate -> Text
scratchFate = \case
    FateMade -> "copied and removed"
    FateToMake -> "to copy and remove"
    FateKept -> "kept"
    FateNotReached -> "kept, an earlier write declined"
    FateDeclined -> "kept"
    FateStopped -> "kept, stopped"


-- | An ignored entry by its worktree's fate.
ignoredFate :: ItemFate -> Text
ignoredFate = \case
    FateMade -> "(removed with the worktree, uncopied)"
    FateToMake -> "(to go with the worktree, uncopied)"
    FateKept -> "(kept with the worktree)"
    FateNotReached -> "(kept with the worktree)"
    FateDeclined -> "(kept with the worktree)"
    FateStopped -> "(kept with the worktree)"


-- | The base's move as words, its branch named, a fast-forward with its
-- fate.
baseWords :: Branch -> BaseMove -> ItemFate -> Text
baseWords base move fate = case move of
    BaseFastForward forward ->
        "base: "
            <> branchWord base
            <> " fast-forward "
            <> shortSha forward.from
            <> " -> "
            <> shortSha forward.to
            <> ", "
            <> moveFate
    BaseUnchanged sha -> "base: " <> branchWord base <> " at " <> shortSha sha <> ", unchanged"
    NoLocalBase -> "base: no local " <> branchWord base
    BaseDiverged diverged ->
        "base: FAIL "
            <> branchWord base
            <> " at "
            <> shortSha diverged.local
            <> " has commits origin/"
            <> branchWord base
            <> " at "
            <> shortSha diverged.remote
            <> " lacks, left as it is"
    BaseHeldByChange path ->
        "base: FAIL "
            <> branchWord base
            <> "'s worktree "
            <> plainText (T.pack path)
            <> " has a tracked change, left as it is"
    BaseNotOnRemote -> "base: FAIL origin/" <> branchWord base <> " is not here: the remote has no such base"
  where
    moveFate = case fate of
        FateMade -> "moved"
        FateToMake -> "to move"
        FateKept -> "not moved"
        FateNotReached -> "not moved, an earlier write declined"
        FateDeclined -> "not moved: git declined it"
        FateStopped -> "not moved, stopped"


-- | Whether the copies' dir is listed, by the scratch files' fate: only
-- where a copy was made or, under @--dry-run@, is planned.
copiesListed :: ItemFate -> Bool
copiesListed = \case
    FateMade -> True
    FateToMake -> True
    FateKept -> False
    FateNotReached -> False
    FateDeclined -> False
    FateStopped -> False


-- | The fact something other than the run moved, as words. From
-- the head @topic@ found in @\/wt@ at the plan and in no worktree now it
-- is @the head topic (in \/wt at the plan, now in no worktree)@.
movedWords :: MovedFact -> Text
movedWords = \case
    MovedWorktree moved ->
        "the head "
            <> branchWord moved.head
            <> " (in "
            <> treeWord moved.planned
            <> " at the plan, now in "
            <> treeWord moved.now
            <> ")"
    MovedBranch moved ->
        "the branch "
            <> branchWord moved.branch
            <> " ("
            <> shortSha moved.planned
            <> " at the plan, now "
            <> shortSha moved.now
            <> ")"
  where
    treeWord = maybe "no worktree" (plainText . T.pack)


-- | A write's words, as the declined line names it.
stepWords :: PullFinishStep -> Text
stepWords = \case
    StepRemoveWorktree -> "the worktree's removal"
    StepSwitch -> "the switch to the base"
    StepDeleteBranch -> "the branch's deletion"
    StepMoveBase -> "the base's fast-forward"


-- | One issue's lines: its write, then each tick's line as ticked, the
-- carriage return that ended it dropped, then under @--dry-run@ the
-- request.
issueLines :: IssueTicks -> [Text]
issueLines issue =
    ("issue #" <> issueNumberText issue.issue <> " ticks: " <> writeWords)
        : [ "  line " <> showText tick.lineNumber <> ": " <> plainText (T.dropWhileEnd (== '\r') $ tickedLine tick)
          | tick <- issue.ticks
          ]
            <> requestLines
  where
    writeWords = case issue.write of
        TicksReplaced -> "body replaced and read back"
        TicksUnchanged -> "every tick present, nothing sent"
        TicksNotSent _ -> "not sent (dry run)"
    requestLines = case issue.write of
        TicksNotSent request -> ["request: " <> writeRequestLine request]
        TicksReplaced -> []
        TicksUnchanged -> []


-- | A branch's name, echoed.
branchWord :: Branch -> Text
branchWord branch = plainText branch.unBranch
