{- | The text of the @pr@ reports: one verdict line per write carrying
the same five facts (the number, the readiness, the head's commit, the
base and the url, through 'writtenWords'); a body left unchanged as one
line, nothing sent; under @--dry-run@, two lines, the verdict then the
request; the body read by @--current@ as an indented block after its
verdict, cut at 'currentBodyShown' with the state file named for the
rest; the files as aligned columns after their count and line totals;
an update as one line per pull request, then the blocks of what each
base gained, cut at 'gainedShown', then its next line. The tool's own
words are ASCII; what it echoes (a body's line, a path, a branch, the
url, a subject, a definition's line, git's output) goes through
'plainText' (a control that would break a line is shown as @?@), and a
body's lines through 'bodyLines', which drops a line end's carriage
return; the JSON form keeps them exact. Of these reports the update's
alone names a next command.
-}
module AgentSessionTools.Pull.Render
    ( renderPullOpen
    , renderPullReady
    , renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullUpdate
    ) where

import Control.Applicative ((<|>))
import Data.Foldable (toList)
import Data.Function (on)
import Data.List (sortOn)
import Data.List.NonEmpty (nonEmpty)
import Data.Maybe (listToMaybe)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Commit.Types (TermOnLine (..))
import AgentSessionTools.Exit (Exit (Done))
import AgentSessionTools.Git (GitDeclinedData (..))
import AgentSessionTools.Git.Push (pushCommand)
import AgentSessionTools.GitHub.Pull (PullFile (..), fileStatusName)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , MergeStateStatus (MergeUnknown)
    , NextCommand (..)
    , NonZeroExit (unNonZeroExit)
    , Path (..)
    , Sha (unSha)
    , Url (..)
    , mergeStateStatusName
    , numberText
    , readinessName
    )
import AgentSessionTools.GitHub.Write (WriteMode (..), WriteRequest, writeRequestLine)
import AgentSessionTools.GitNextCommand (fetchBaseNext, gitNextCommand)
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (pullUpdateNext, pullUpdateSetNext)
import AgentSessionTools.Pull.Internal.Shown (showHead, showTail, takeWithin)
import AgentSessionTools.Pull.Types
    ( PullBodyCurrentReport (..)
    , PullBodyReport (..)
    , PullFilesReport (..)
    , PullOpenReport (..)
    , PullReadyReport (..)
    , WrittenPull (..)
    , currentBodyShown
    )
import AgentSessionTools.Pull.Update.Types
    ( BaseGained (..)
    , ChangedSides (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , Definitions (..)
    , GainedFile (..)
    , MergeLeft (..)
    , NoMergeBaseData (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RuleFiles (..)
    , ShowPrinted (..)
    , ShownData (..)
    , TermInMergeData (..)
    , UpdateOutcome (..)
    , UpdatedData (..)
    , WouldUpdateData (..)
    , gainedShown
    , pullUpdateExit
    )
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Watch.Types (WaitSettings (..), WakeRule (DecisionsOnly), watchWaitSetNext)


-- | The open report as text: @OK: opened #N ready \<sha\> into \<base\>
-- \<url\>@ (@draft@ for a draft); under @--dry-run@, @OK: dry run,
-- nothing sent@ then the request line. From pull request 7 opened ready
-- at commit @a000000000000000000000000000000000000001@ into @main@ at
-- @https://github.test/o/r/pull/7@ the line is
-- @OK: opened #7 ready a000000000000000000000000000000000000001 into main https://github.test/o/r/pull/7@.
renderPullOpen :: PullOpenReport -> Text
renderPullOpen = \case
    Opened written -> T.unlines ["OK: opened " <> writtenWords written]
    OpenNotSent {request} -> dryRunLines request


-- | The ready report as text: @OK: marked ready: #N ready \<sha\> into
-- \<base\> \<url\>@; under @--dry-run@, the dry-run verdict then the
-- request line, which names the mutation (ready's one request is a
-- GraphQL mutation, where open's and body's are REST). From pull
-- request 7 at commit @a000000000000000000000000000000000000001@ into
-- @main@ at @https://github.test/o/r/pull/7@ the line is
-- @OK: marked ready: #7 ready a000000000000000000000000000000000000001 into main https://github.test/o/r/pull/7@.
renderPullReady :: PullReadyReport -> Text
renderPullReady = \case
    MarkedReady written -> T.unlines ["OK: marked ready: " <> writtenWords written]
    ReadyNotSent {request} -> dryRunLines request


-- | The body report as text: @OK: body replaced: #N ready \<sha\> into
-- \<base\> \<url\>@; @OK: the body of #N is unchanged; nothing sent@;
-- under @--dry-run@, the dry-run verdict then the request line. From
-- pull request 7 at commit @a000000000000000000000000000000000000001@
-- into @main@ at @https://github.test/o/r/pull/7@ the line is
-- @OK: body replaced: #7 ready a000000000000000000000000000000000000001 into main https://github.test/o/r/pull/7@.
renderPullBody :: PullBodyReport -> Text
renderPullBody = \case
    BodyReplaced written -> T.unlines ["OK: body replaced: " <> writtenWords written]
    BodyUnchanged number -> T.unlines ["OK: the body of #" <> numberText number <> " is unchanged; nothing sent"]
    ReplaceNotSent {request} -> dryRunLines request


-- | The current body as text: @OK: the body of #N read, \<n\> lines,
-- saved@ (n the body's lines; saved in the state file
-- @pulls/\<pr\>.json@), then the body as an indented block through
-- 'bodyLines', cut on a line boundary before the line that would carry
-- the block printed past 'currentBodyShown' characters, and then one
-- line naming the lines left out and where the whole body is. From a
-- body @"a\\r\\nb"@ of pull request 7 the text is @OK: the body of #7
-- read, 2 lines, saved@, @    a@, @    b@.
renderPullBodyCurrent :: PullBodyCurrentReport -> Text
renderPullBodyCurrent report = T.unlines $ verdict : shown <> leftOut
  where
    block = bodyLines report.body
    verdict = "OK: the body of #" <> numberText report.number <> " read, " <> count (length block) "line" <> ", saved"
    (shown, rest) = takeWithin id currentBodyShown block
    leftOut =
        [ "the "
            <> count (length rest) "line"
            <> " left out "
            <> (if length rest == 1 then "is" else "are")
            <> " in pulls/"
            <> numberText report.number
            <> ".json under the state dir, and under --json"
        | not $ null rest
        ]


-- | The files report as text: @OK: \<n\> files on #N, +\<a\> -\<d\>@ (the
-- additions and deletions summed), then one line per file in aligned
-- columns: the vendor's status word, @+\<a\>@, @-\<d\>@ and the path
-- (echoed, so folded by 'plainText'). From one file @src/a.hs@ added
-- with 3 lines on
-- pull request 7 the text is @OK: 1 file on #7, +3 -0@ then
-- @added  +3  -0  src/a.hs@.
renderPullFiles :: PullFilesReport -> Text
renderPullFiles report = T.unlines $ verdict : map fileLine report.files
  where
    verdict =
        "OK: "
            <> count (length report.files) "file"
            <> " on #"
            <> numberText report.number
            <> ", +"
            <> showText (sum $ map (.additions) report.files)
            <> " -"
            <> showText (sum $ map (.deletions) report.files)
    fileLine file =
        T.justifyLeft statusWidth ' ' (fileStatusName file.status)
            <> "  "
            <> T.justifyLeft addedWidth ' ' (added file)
            <> "  "
            <> T.justifyLeft deletedWidth ' ' (deleted file)
            <> "  "
            <> plainText file.path.unPath
    added file = "+" <> showText file.additions
    deleted file = "-" <> showText file.deletions
    statusWidth = widest $ fileStatusName . (.status)
    addedWidth = widest added
    deletedWidth = widest deleted
    -- The widest value of the column, 0 over no files.
    widest column = foldl' max 0 $ map (T.length . column) report.files


-- | The update report as text: the verdict (@FAIL@ when a pull request's
-- merge stopped, a merge commit holds a term, its push was refused or it
-- has no merge base here, else @OK@; under @--dry-run@ the words
-- @dry run, nothing merged, pushed or saved@; then the count of each
-- outcome), one line per pull request in aligned columns (its number,
-- its outcome's word, what happened, with each next step as a whole
-- command run in its worktree), the unmerged paths and git's output
-- indented under their line, then a block per show of what the base
-- gained as its 'ShowPrinted' says ('showHead', then 'showTail', a cut
-- tail ending in one line naming its state file), then the next line,
-- the first that fits: @pr update N...@ over the pull requests shown (and
-- under @--dry-run@ those it would update), without @--dry-run@; the
-- fetch of the base for one with no merge base; @watch N... --wait@ over
-- the ones updated; none. From one pull request 7 skipped at @CLEAN@ the
-- text is @OK: 1 skipped@, then @#7  skipped  merge state CLEAN@.
renderPullUpdate :: Maybe ProfileName -> PullUpdateReport -> Text
renderPullUpdate profile report = T.unlines $ verdict : pullLines <> blocks <> nextLine
  where
    outcomes = map (.outcome) report.pulls
    verdict = case report.pulls of
        [] -> "OK: no pull request to update"
        _ ->
            (if pullUpdateExit report == Done then "OK: " else "FAIL: ")
                <> dryRunWords
                <> T.intercalate ", " [showText (length kind) <> " " <> kindWord (NE.head kind) | kind <- kinds]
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
        PrintedWhole -> showHead number shownData <> showTail shownData
        TailCut left ->
            let tailLines = showTail shownData
             in showHead number shownData
                    <> take (length tailLines - left) tailLines
                    <> [ "the "
                            <> count left "line"
                            <> " left out of #"
                            <> numberText number
                            <> "'s block "
                            <> (if left == 1 then "is" else "are")
                            <> " in updates/"
                            <> numberText number
                            <> ".json under the state dir"
                       ]
        HeadLeftOut -> []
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
                <> case shownData.printed of
                    HeadLeftOut ->
                        "; its block did not fit the "
                            <> showText gainedShown
                            <> " characters printed, so it was not saved and the next call shows it again"
                    PrintedWhole -> ""
                    TailCut _ -> ""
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
                <> " was refused (exit "
                <> showText refused.output.code.unNonZeroExit
                <> ")"
                <> (if null refused.merged then "" else "; merged here and not pushed: " <> remotes refused.merged)
                <> "; read git's output below, then "
                <> again number
                <> " fetches again and shows what moved"
        WouldUpdate would ->
            (if null would.merges then "" else "merge " <> remotes would.merges <> ", then ")
                <> "push: "
                <> (pushCommand would.push).unNextCommand
        MergeMessageHeld held ->
            "the merge commit "
                <> T.take 12 held.commit.unSha
                <> " in "
                <> plainText (T.pack held.worktree)
                <> " holds "
                <> T.intercalate
                    ", "
                    [ "term " <> plainText (renderTerm found.term) <> " on line " <> showText found.line
                    | found <- toList held.terms
                    ]
                <> "; nothing pushed; mend the commit-msg hook that added it and the message, then "
                <> again number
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
    -- The lines echoed under a pull request's line.
    indented = \case
        Conflicted conflict -> map (plainText . T.pack) $ toList conflict.unmerged
        MergeDeclined declined -> outputLines declined.output
        PushRefused refused -> outputLines refused.output
        _ -> []
    outputLines output = map plainText $ filter (not . T.null) $ T.lines output.stderr <> T.lines output.stdout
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
    MergeMessageHeld _ -> "term in merge"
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
    MergeMessageHeld _ -> 7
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
        MergeMessageHeld _ -> False
        PushRefused _ -> False
        NoMergeBaseHere _ -> False


-- | The two lines of a dry run: the verdict, then the request.
dryRunLines :: WriteRequest -> Text
dryRunLines request = T.unlines ["OK: dry run, nothing sent", "request: " <> writeRequestLine request]


-- | The five facts of a write, as every write's verdict prints them:
-- the number, the readiness, the commit, the base and the url. From
-- pull request 7 ready at commit @a000000000000000000000000000000000000001@
-- into @main@ at @https://github.test/o/r/pull/7@ it is
-- @#7 ready a000000000000000000000000000000000000001 into main https://github.test/o/r/pull/7@.
writtenWords :: WrittenPull -> Text
writtenWords written =
    "#"
        <> numberText written.number
        <> " "
        <> readinessName written.readiness
        <> " "
        <> written.headSha.unSha
        <> " into "
        <> plainText written.base.unBranch
        <> " "
        <> plainText written.url.unUrl
