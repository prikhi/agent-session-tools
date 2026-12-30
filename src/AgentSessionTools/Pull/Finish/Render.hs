{- | The text of the @pr finish@ report ('renderPullFinish'): the verdict,
one block per pull request (its outcome's line, then its items one per
line: the two proofs, the worktree's step, each scratch file's copy and
the copies' dir whole, the ignored entries, the base's move, whether
GitHub kept the head branch, the commits a kept branch holds), one block
per issue ticked (its write, each tick's line as ticked, and under
@--dry-run@ the request), a @WARN@ line per issue named after @Part of@
with no @Ticks:@ line, then the @cd@ line. The tool's own words are
ASCII; what it echoes (a path, a branch, a subject, a body's line,
git's output) goes through 'plainText'; the JSON form keeps them exact.
Composed by "AgentSessionTools.Render".
-}
module AgentSessionTools.Pull.Finish.Render
    ( renderPullFinish
    , cdNext
    ) where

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
    , ClosingOutcome (..)
    , ClosingStep (..)
    , IssueTicks (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , PullClosing (..)
    , PullFinishReport (..)
    , RemoteHead (..)
    , ScratchCopy (..)
    , StepDeclinedData (..)
    , Tick (..)
    , TicksWrite (..)
    , UnnamedIssue (..)
    , WorktreeStep (..)
    , pullFinishExit
    , tickedLine
    )
import AgentSessionTools.Text (plainText, quoted, showText)


-- | The report as text. The verdict: @FAIL@ when a pull request was kept
-- or a write declined, or its base is diverged, held or not on the
-- remote; else @WARN@ when an issue named after @Part of@ has no
-- @Ticks:@ line; else @OK@; under @--dry-run@ the words @dry run,
-- nothing written@; then each outcome counted (@done@, @planned@,
-- @kept@, @declined@). Then a block per pull request, a block per issue
-- ticked, the @WARN@ lines, and @next: cd \<main checkout\>@ when the
-- run removed the tool's working directory. From pull request 7 done,
-- its worktree @\/wt@ removed and nothing else to say, the text opens
-- @OK: 1 done@, then @#7 done@ and @  worktree: \/wt removed@.
renderPullFinish :: PullFinishReport -> Text
renderPullFinish report =
    T.unlines $
        verdict
            : concatMap pullLines report.pulls
                <> concatMap issueLines report.issueTicks
                <> map unnamedLine report.unnamed
                <> ["next: " <> next.unNextCommand | Just root <- [report.cd], let next = cdNext root]
  where
    verdict = case report.pulls of
        [] -> marker <> "no pull request to finish"
        _ -> marker <> dryRunWords <> T.intercalate ", " counts
    marker
        | pullFinishExit report /= Done = "FAIL: "
        | not (null report.unnamed) = "WARN: "
        | otherwise = "OK: "
    dryRunWords = case report.mode of
        DryRun -> "dry run, nothing written; "
        Post -> ""
    counts =
        [ showText found <> " " <> word
        | word <- ["done", "planned", "kept", "declined"]
        , let found = length [() | closing <- report.pulls, outcomeWord closing.outcome == word]
        , found > 0
        ]
    unnamedLine unnamed =
        "WARN: #"
            <> numberText unnamed.pull
            <> " is part of #"
            <> issueNumberText unnamed.issue
            <> ", which no Ticks line of its body names"


-- | The @cd@ next command to the main checkout, its root through the
-- tree's shell quoting. From @\/w@ it is @cd \'\/w\'@.
cdNext :: FilePath -> NextCommand
cdNext root = NextCommand $ "cd " <> quoted (T.pack root)


-- | An outcome's word.
outcomeWord :: ClosingOutcome -> Text
outcomeWord = \case
    ClosingPlanned -> "planned"
    ClosingDone -> "done"
    ClosingKept _ -> "kept"
    ClosingDeclined _ -> "declined"


-- | One pull request's lines: its outcome's line, then its items.
pullLines :: PullClosing -> [Text]
pullLines closing =
    headLine
        : map ("  " <>) items
            <> declinedLines
  where
    pull = "#" <> numberText closing.number
    headLine = case closing.outcome of
        ClosingKept KeptByMergeProof -> pull <> " kept by the merge proof: nothing local written"
        ClosingKept KeptByBranchProof -> pull <> " kept by the branch proof: its worktree and branch kept"
        ClosingDeclined declined -> pull <> " declined: git declined " <> stepWords declined.step
        other -> pull <> " " <> outcomeWord other
    declinedLines = case closing.outcome of
        ClosingDeclined declined ->
            ("  git exited " <> showText declined.output.code.unNonZeroExit <> ":")
                : map (("    " <>) . plainText) (T.lines declined.output.stderr <> T.lines declined.output.stdout)
        _ -> []
    items =
        [mergeWords closing.mergeProof, branchWords closing.branchProof]
            <> worktreeWords closing.worktree
            <> [ "scratch: " <> plainText (T.pack copy.path) <> " -> " <> plainText (T.pack copy.copy)
               | copy <- closing.copies
               ]
            <> ["copies: " <> plainText (T.pack dir) | Just dir <- [closing.copiesDir]]
            <> ["ignored: " <> plainText (T.pack path) <> " (goes with the worktree)" | path <- closing.ignored]
            <> [baseWords closing.base closing.baseMove, headWords]
            <> aheadLines closing.branchProof
    headWords = case closing.remoteHead of
        HeadGone -> "head: origin/" <> branchWord closing.head <> " gone (GitHub deleted the branch)"
        HeadKeptOnRemote -> "head: origin/" <> branchWord closing.head <> " kept by GitHub (never deleted here)"
    mergeWords = \case
        MergeOnBase sha -> "merge proof: " <> shortSha sha <> " is on origin/" <> branchWord closing.base
        MergeNotOnBase sha -> "merge proof: FAIL " <> shortSha sha <> " is not on origin/" <> branchWord closing.base
        MergeUnreadableHere (MergeCommitAbsent sha) ->
            "merge proof: unreadable, " <> shortSha sha <> " is not in this clone after the fetch"
        MergeUnreadableHere (NoRemoteBase base) ->
            "merge proof: unreadable, origin/" <> branchWord base <> " is not here"
    branchWords = \case
        NoLocalBranch -> "branch proof: no local branch " <> branchWord closing.head
        BranchCarried tip ->
            "branch proof: " <> branchWord closing.head <> " at " <> shortSha tip <> " carried by the pull request"
        BranchAhead ahead ->
            "branch proof: FAIL "
                <> branchWord closing.head
                <> " at "
                <> shortSha ahead.tip
                <> " holds "
                <> showText (length ahead.commits)
                <> " commit(s) the pull request did not carry"
        BranchUnreadable sha ->
            "branch proof: unreadable, the head " <> shortSha sha <> " is not in this clone after the fetch"
    aheadLines = \case
        BranchAhead ahead -> ["  " <> shortSha commit.sha <> " " <> plainText commit.subject | commit <- ahead.commits]
        NoLocalBranch -> []
        BranchCarried _ -> []
        BranchUnreadable _ -> []
    worktreeWords = \case
        RemoveLinked path -> ["worktree: " <> plainText (T.pack path) <> " " <> doneOr "removed" "to remove"]
        SwitchMain path ->
            [ "worktree: the main checkout "
                <> plainText (T.pack path)
                <> " "
                <> doneOr "switched" "to switch"
                <> " to "
                <> branchWord closing.base
            ]
        NoWorktree -> ["worktree: none holds " <> branchWord closing.head]
    doneOr done planned = case closing.outcome of
        ClosingDone -> done
        _ -> planned


-- | The base's move as words, its branch named.
baseWords :: Branch -> BaseMove -> Text
baseWords base = \case
    BaseFastForward move ->
        "base: " <> branchWord base <> " fast-forward " <> shortSha move.from <> " -> " <> shortSha move.to
    BaseUnchanged sha -> "base: " <> branchWord base <> " at " <> shortSha sha <> ", unchanged"
    NoLocalBase -> "base: no local " <> branchWord base
    BaseDiverged diverged ->
        "base: FAIL "
            <> branchWord base
            <> " at "
            <> shortSha diverged.local
            <> " has diverged from origin/"
            <> branchWord base
            <> " at "
            <> shortSha diverged.remote
            <> ", left as it is"
    BaseHeldByChange path ->
        "base: FAIL "
            <> branchWord base
            <> "'s worktree "
            <> plainText (T.pack path)
            <> " has a tracked change, left as it is"
    BaseNotOnRemote -> "base: FAIL origin/" <> branchWord base <> " is not here: the remote has no such base"


-- | A write's words, as the declined line names it.
stepWords :: ClosingStep -> Text
stepWords = \case
    StepRemoveWorktree -> "the worktree's removal"
    StepSwitch -> "the switch to the base"
    StepDeleteBranch -> "the branch's deletion"
    StepMoveBase -> "the base's fast-forward"


-- | One issue's lines: its write, then each tick's line as ticked, then
-- under @--dry-run@ the request.
issueLines :: IssueTicks -> [Text]
issueLines issue =
    ("#" <> issueNumberText issue.issue <> " ticks: " <> writeWords)
        : ["  line " <> showText tick.lineNumber <> ": " <> plainText (tickedLine tick) | tick <- issue.ticks]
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
