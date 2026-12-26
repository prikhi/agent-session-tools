{- | The text of the @pr update@ report: one line per pull request, then
the blocks of what each base gained, cut at 'gainedShown', then its
next line ('renderPullUpdate'), and the report a failed save prints, its
verdict naming the save ('renderPullUpdateUnsaved'). The tool's own words are ASCII; what it
echoes (a path, a branch, a subject, a definition's line, git's output)
goes through 'plainText' (a control that would break a line is shown as
@?@); the JSON form keeps them exact. Composed by
"AgentSessionTools.Render" beside the other @pr@ reports'
"AgentSessionTools.Pull.Render".
-}
module AgentSessionTools.Pull.Update.Render
    ( renderPullUpdate
    , renderPullUpdateUnsaved
    ) where

import Control.Applicative ((<|>))
import Data.Foldable (toList)
import Data.Function (on)
import Data.List (sortOn)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Maybe (listToMaybe)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Commit.Types (TermOnLine (..))
import AgentSessionTools.Exit (Exit (Done))
import AgentSessionTools.Git (GitDeclinedData (..))
import AgentSessionTools.Git.Push (PushDeclinedData (..), pushCommand)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , MergeStateStatus (MergeUnknown)
    , NextCommand (..)
    , NonZeroExit (unNonZeroExit)
    , Sha (unSha)
    , mergeStateStatusName
    , numberText
    , shortSha
    )
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.GitNextCommand (fetchBaseNext, gitNextCommand)
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (pullUpdateDryRunJsonNext, pullUpdateNext, pullUpdateSetNext)
import AgentSessionTools.Pull.Internal.Shown (showHead, showTail)
import AgentSessionTools.Pull.Update.Types
    ( BaseGained (..)
    , ChangedSides (..)
    , CommitHeldData (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , Definitions (..)
    , GainedFile (..)
    , HeldCommit (..)
    , MergeLeft (..)
    , NoMergeBaseData (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RuleFiles (..)
    , ShowPrinted (..)
    , ShownData (..)
    , UnsavedReport (..)
    , UpdateOutcome (..)
    , UpdatedData (..)
    , WouldUpdateData (..)
    , gainedShown
    , pullUpdateExit
    , showReadOf
    )
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Watch.Types (WaitSettings (..), WakeRule (DecisionsOnly), watchWaitSetNext)


-- | The update report as text: the verdict (@FAIL@ when a pull request's
-- merge stopped, a commit its push would send holds a term, its push was
-- refused or it has no merge base here, else @OK@; under @--dry-run@ the
-- words @dry run, nothing merged, pushed or saved@; then the count of
-- each outcome), one line per pull request in aligned columns (its
-- number, its outcome's word, what happened, with each next step as a
-- whole command run in its worktree), the unmerged paths and git's
-- output indented under their line, then a block per show of what the
-- base gained as its 'ShowPrinted' says ('showHead', then 'showTail', a
-- cut tail ending in one line naming where the whole is: the state file,
-- or, under @--dry-run@, which saves none, the dry run's @--json@), then
-- the next line, the first that fits: @pr update N...@ over the pull
-- requests shown (and under @--dry-run@ those it would update), without
-- @--dry-run@; the fetch of the base for one with no merge base; @watch
-- N... --wait@ over the ones updated; none. From one pull request 7
-- skipped at @CLEAN@ the text is @OK: 1 skipped@, then @#7  skipped
-- merge state CLEAN@.
renderPullUpdate :: Maybe ProfileName -> PullUpdateReport -> Text
renderPullUpdate profile = renderWith profile Nothing


-- | The report a failed save prints, as 'renderPullUpdate' prints a
-- report, but for its verdict, @FAIL@ naming the save that failed and the
-- saves not tried, and the cut line of each unsaved show, which names no
-- state file. From 7's show and 9's, 7's save failing, the verdict is
-- @FAIL: #7's show could not be saved and the saves after it (#9) were
-- not tried; 2 shown@.
renderPullUpdateUnsaved :: Maybe ProfileName -> UnsavedReport -> Text
renderPullUpdateUnsaved profile unsaved = renderWith profile (Just unsaved) unsaved.report


-- | The update report as text, with the failed save when one ended the
-- run ('renderPullUpdate', 'renderPullUpdateUnsaved').
renderWith :: Maybe ProfileName -> Maybe UnsavedReport -> PullUpdateReport -> Text
renderWith profile unsaved report = T.unlines $ verdict : pullLines <> blocks <> nextLine
  where
    outcomes = map (.outcome) report.pulls
    verdict = case report.pulls of
        [] -> "OK: no pull request to update"
        _ ->
            marker
                <> dryRunWords
                <> T.intercalate ", " [showText (length kind) <> " " <> kindWord (NE.head kind) | kind <- kinds]
    marker = case unsaved of
        Just failed ->
            "FAIL: #"
                <> numberText failed.failedSave
                <> "'s show could not be saved"
                <> ( if null failed.untried
                        then ""
                        else
                            " and the saves after it ("
                                <> T.intercalate ", " (map (("#" <>) . numberText) failed.untried)
                                <> ") were not tried"
                   )
                <> "; "
        Nothing -> if pullUpdateExit report == Done then "OK: " else "FAIL: "
    -- The shows a failed save left unsaved.
    unsavedNumbers = maybe [] (\failed -> failed.failedSave : failed.untried) unsaved
    dryRunWords = case report.mode of
        DryRun -> "dry run, nothing merged, pushed or saved; "
        Post -> ""
    -- The outcomes found, one group per kind, in the verdict's order.
    kinds = NE.groupBy ((==) `on` kindRank) $ sortOn kindRank outcomes
    numberWidth = foldl' max 0 [T.length $ "#" <> numberText one.number | one <- report.pulls]
    kindWidth = foldl' max 0 $ map (T.length . kindWord) outcomes
    pullLines = concatMap pullLine report.pulls
    pullLine one =
        ( T.justifyLeft numberWidth ' ' ("#" <> numberText one.number)
            <> "  "
            <> T.justifyLeft kindWidth ' ' (kindWord one.outcome)
            <> "  "
            <> detail one.number one.outcome
        )
            : map ("    " <>) (indented one.outcome)
    blocks = concat [blockLines one.number shownData | one <- report.pulls, Shown shownData <- [one.outcome]]
    -- A show's lines as its printed part says.
    blockLines number shownData = case shownData.printed of
        PrintedWhole -> showHead number shown <> showTail shown
        TailCut left ->
            let tailLines = showTail shown
             in showHead number shown
                    <> take (length tailLines - left) tailLines
                    <> [ "the "
                            <> count left "line"
                            <> " left out of #"
                            <> numberText number
                            <> "'s block "
                            <> wholeIn number left
                       ]
        HeadLeftOut -> []
      where
        shown = showReadOf shownData
    -- Where a cut block is whole: the state file a call saves, or, under
    -- --dry-run, which saves none, the dry run's JSON; a show a failed save
    -- left unsaved is whole nowhere, and the next call shows it again.
    wholeIn number left
        | number `elem` unsavedNumbers =
            verb <> " in no state file, since the show was not saved; the next call shows it again"
        | otherwise = case report.mode of
            Post -> verb <> " in updates/" <> numberText number <> ".json under the state dir"
            DryRun ->
                verb
                    <> " in the JSON of "
                    <> run (pullUpdateDryRunJsonNext profile number)
                    <> ", which merges, pushes and saves nothing"
      where
        verb = if left == 1 then "is" else "are"
    nextLine = maybe [] (\next -> ["next: " <> next.unNextCommand]) $ nextOf profile report
    -- A whole command, as it runs.
    run command = command.unNextCommand
    again number = run $ pullUpdateNext profile number
    inWorktree worktree gitWords values = run $ gitNextCommand worktree gitWords values
    -- The words of the line after the kind.
    detail number = \case
        Updated updated ->
            "pushed "
                <> updated.head.unSha
                <> ( if null updated.merged
                        then ", the shown local commits; nothing merged"
                        else ", merged " <> remotes updated.merged
                   )
        UpToDate state ->
            "HEAD holds the base's tip and is the remote branch's tip; GitHub's merge state "
                <> mergeStateStatusName state
                <> " has not caught up"
        Skipped state ->
            "merge state "
                <> mergeStateStatusName state
                <> (if state == MergeUnknown then ": GitHub cannot determine it yet; call again later" else "")
        Shown shownData ->
            "what origin/"
                <> plainText shownData.base.unBranch
                <> " gained: "
                <> gainedCounts shownData
                <> case (shownData.printed, report.mode) of
                    (HeadLeftOut, Post) ->
                        "; its block did not fit the "
                            <> showText gainedShown
                            <> " characters printed, so it was not saved and the next call shows it again"
                    (HeadLeftOut, DryRun) ->
                        "; its block did not fit the "
                            <> showText gainedShown
                            <> " characters printed; "
                            <> run (pullUpdateDryRunJsonNext profile number)
                            <> " holds it whole"
                    (PrintedWhole, _) -> ""
                    (TailCut _, _) -> ""
        Conflicted conflict ->
            "merging origin/"
                <> plainText conflict.stopped.unBranch
                <> " stopped on "
                <> count (length conflict.unmerged) "unmerged path"
                <> " in "
                <> plainText (T.pack conflict.worktree)
                <> mergedBefore conflict.merged
                <> "; resolve each path, then "
                <> inWorktree conflict.worktree ["add", "--"] (map T.pack $ toList conflict.unmerged)
                <> " and "
                <> inWorktree conflict.worktree ["commit", "--no-edit"] []
                <> " end the merge; "
                <> again number
                <> " then shows what is left to merge and the commits to push; or "
                <> inWorktree conflict.worktree ["merge", "--abort"] []
        MergeDeclined declined ->
            "git declined merging origin/"
                <> plainText declined.stopped.unBranch
                <> " in "
                <> plainText (T.pack declined.worktree)
                <> " (exit "
                <> showText declined.output.code.unNonZeroExit
                <> ")"
                <> mergedBefore declined.merged
                <> case declined.left of
                    MergeLeftInProgress ->
                        "; a merge is left in progress: mend what git's output names, then "
                            <> inWorktree declined.worktree ["commit", "--no-edit"] []
                            <> " ends it and "
                            <> again number
                            <> " shows what is left; or "
                            <> inWorktree declined.worktree ["merge", "--abort"] []
                    NoMergeLeft ->
                        "; no merge is in progress: mend what git's output names in "
                            <> plainText (T.pack declined.worktree)
                            <> ", then "
                            <> again number
        PushRefused refused ->
            "the push of "
                <> plainText refused.branch.unBranch
                <> " from "
                <> plainText (T.pack refused.worktree)
                <> " was refused ("
                <> maybe
                    "exit 0, no line for the ref read as pushed"
                    (("exit " <>) . showText . (.unNonZeroExit))
                    refused.output.code
                <> ")"
                <> (if null refused.merged then "" else "; merged here and not pushed: " <> remotes refused.merged)
                <> "; read git's output below and mend what it names, then "
                <> again number
                <> " fetches again: it shows again when a tip or HEAD moved, else it pushes on the show already saved"
        WouldUpdate would ->
            (if null would.merges then "" else "merge " <> remotes would.merges)
                <> case would.push of
                    Just push ->
                        (if null would.merges then "" else ", then ") <> "push: " <> run (pushCommand push)
                    Nothing -> " (a fast-forward to its tip); no push: origin holds the result"
        CommitHeld held ->
            T.intercalate "; " (map heldWords $ toList held.held)
                <> " in "
                <> plainText (T.pack held.worktree)
                <> (if null held.merged then "" else "; merged here and not pushed: " <> remotes held.merged)
                <> "; nothing pushed; a message may be git's own merge message, whose branch names can hold a term,"
                <> " or a hook's, which puts its term back on every rewrite until the hook is mended; only commits no"
                <> " origin/* ref holds are named, so rewording them rewrites nothing pushed: "
                <> case held.held of
                    _ :| [] -> "reword it by hand, then " <> again number <> " shows it again"
                    _ -> "reword each by hand, then " <> again number <> " shows them again"
        NoMergeBaseHere missing ->
            "HEAD in "
                <> plainText (T.pack missing.worktree)
                <> " has no merge base with origin/"
                <> plainText missing.base.unBranch
                <> ": "
                <> run (fetchBaseNext missing.worktree missing.base)
                <> " deepens a shallow clone; while "
                <> inWorktree missing.worktree ["rev-parse", "--is-shallow-repository"] []
                <> " prints true, fetch the history whole from the remote it came from and never merge; once it"
                <> " prints false, the branch shares no history with its base and "
                <> inWorktree
                    missing.worktree
                    ["merge", "--allow-unrelated-histories"]
                    ["origin/" <> missing.base.unBranch]
                <> " gives it one; then "
                <> again number
    heldWords one =
        "the commit "
            <> shortSha one.commit
            <> " holds "
            <> T.intercalate
                ", "
                [ "term " <> plainText (renderTerm found.term) <> " on line " <> showText found.line
                | found <- toList one.terms
                ]
    -- The lines echoed under a pull request's line.
    indented = \case
        Conflicted conflict -> map (plainText . T.pack) $ toList conflict.unmerged
        MergeDeclined declined -> outputLines declined.output.stderr declined.output.stdout
        PushRefused refused -> outputLines refused.output.stderr refused.output.stdout
        _ -> []
    outputLines standardError standardOutput =
        map plainText $ filter (not . T.null) $ T.lines standardError <> T.lines standardOutput
    remotes = T.intercalate ", " . map (\branch -> "origin/" <> plainText branch.unBranch)
    mergedBefore merged = if null merged then "" else " (merged before it: " <> remotes merged <> ")"


-- | An outcome's word, the second column of its line.
kindWord :: UpdateOutcome -> Text
kindWord = \case
    Updated _ -> "updated"
    Shown _ -> "shown"
    WouldUpdate _ -> "would update"
    UpToDate _ -> "up to date"
    Skipped _ -> "skipped"
    Conflicted _ -> "conflict"
    MergeDeclined _ -> "merge declined"
    CommitHeld _ -> "term in commit"
    PushRefused _ -> "push refused"
    NoMergeBaseHere _ -> "no merge base"


-- | An outcome's place in the verdict's counts.
kindRank :: UpdateOutcome -> Int
kindRank = \case
    Updated _ -> 0
    Shown _ -> 1
    WouldUpdate _ -> 2
    UpToDate _ -> 3
    Skipped _ -> 4
    Conflicted _ -> 5
    MergeDeclined _ -> 6
    CommitHeld _ -> 7
    PushRefused _ -> 8
    NoMergeBaseHere _ -> 9


-- | The counts of what the base gained, as a show's line prints them:
-- the local commits to push and the remote head's commits to merge first
-- when there are any, then the base's. From one commit, two files, one
-- of them on both sides, no rule paths and no definition found it is @1
-- commit, 2 files, 1 changed on both sides, rule files not checked (no
-- rule-paths in the profile), 0 definitions@.
gainedCounts :: ShownData -> Text
gainedCounts shownData = T.intercalate ", " $ localCount <> remoteCount <> baseCounts
  where
    gained = shownData.gained
    localCount = [count (length gained.localCommits) "local commit" <> " to push" | not $ null gained.localCommits]
    remoteCount =
        [ count (length gained.remoteCommits) "commit"
            <> " on origin/"
            <> plainText shownData.headBranch.unBranch
            <> " to merge first"
        | not $ null gained.remoteCommits
        ]
    baseCounts =
        [ count (length gained.baseCommits) "commit"
        , count (length gained.files) "file"
        , showText (length $ filter ((== BothSides) . (.sides)) gained.files) <> " changed on both sides"
        , case gained.ruleFiles of
            RulePathsUnset -> "rule files not checked (no rule-paths in the profile)"
            RuleFilesNamed named -> count (length named) "rule file"
        , case gained.definitions of
            DefinitionsUnset -> "definitions not checked (no definitions in the profile)"
            DefinitionsFound found -> count (length found) "definition"
        ]


-- | The update's next line, the first that fits: @pr update N...@ over the
-- pull requests shown, which merges what was shown, and over the ones a
-- dry run would update, never with @--dry-run@; the fetch of the base for
-- the first with no merge base; @watch N... --wait@ over the ones
-- updated, the wait after the push; none. From 7 shown and 9 updated it
-- is @agent-session-tools pr update 7@.
nextOf :: Maybe ProfileName -> PullUpdateReport -> Maybe NextCommand
nextOf profile report =
    (pullUpdateSetNext profile <$> nonEmpty [one.number | one <- report.pulls, againAfter one.outcome])
        <|> listToMaybe
            [ fetchBaseNext missing.worktree missing.base
            | one <- report.pulls
            , NoMergeBaseHere missing <- [one.outcome]
            ]
        <|> ( (\numbers -> watchWaitSetNext profile numbers WaitSettings {bound = Nothing, wake = DecisionsOnly})
                <$> nonEmptyList [one.number | one <- report.pulls, Updated _ <- [one.outcome]]
            )
  where
    nonEmptyList numbers = if null numbers then Nothing else Just numbers
    againAfter = \case
        Shown _ -> True
        WouldUpdate _ -> True
        Updated _ -> False
        UpToDate _ -> False
        Skipped _ -> False
        Conflicted _ -> False
        MergeDeclined _ -> False
        CommitHeld _ -> False
        PushRefused _ -> False
        NoMergeBaseHere _ -> False
