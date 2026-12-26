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
import Data.List (nub, sortOn)
import Data.List.NonEmpty (nonEmpty)
import Data.Maybe (listToMaybe)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (Done))
import AgentSessionTools.Git (GitDeclinedData (..), RangeCommit (..))
import AgentSessionTools.GitHub.Pull (PullFile (..), fileStatusName)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , MergeStateStatus (MergeUnknown)
    , NextCommand (..)
    , NonZeroExit (unNonZeroExit)
    , Path (..)
    , PullNumber
    , Sha (unSha)
    , Url (..)
    , mergeStateStatusName
    , numberText
    , readinessName
    )
import AgentSessionTools.GitHub.Write (WriteRequest, writeRequestLine)
import AgentSessionTools.GitNextCommand (fetchBaseNext)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (pullUpdateSetNext)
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
    , DefinitionChange (..)
    , DefinitionLine (..)
    , Definitions (..)
    , GainedFile (..)
    , MergeLeft (..)
    , NoMergeBaseData (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RuleFiles (..)
    , ShownData (..)
    , UpdateOutcome (..)
    , UpdatedData (..)
    , gainedShown
    , pullUpdateExit
    )
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (count, plainText, quoted, showText)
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
-- merge stopped, its push was refused or it has no merge base here, else
-- @OK@, then the count of each outcome), one line per pull request in
-- aligned columns (its number, its outcome's word, what happened), the
-- unmerged paths and git's output indented under their line, then a
-- block per show of what the base gained (the rule files, the files both
-- sides changed, the commits, the other files, the definitions), the
-- blocks cut on a line boundary at 'gainedShown' with the state files
-- named for the rest, then the next line, the first that fits: @pr
-- update N...@ over the pull requests shown; the fetch of the base for
-- one with no merge base; @watch N... --wait@ over the ones updated; none.
-- From one pull request 7 skipped at @CLEAN@ the text is
-- @OK: 1 skipped@, then @#7  skipped  merge state CLEAN@.
renderPullUpdate :: Maybe ProfileName -> PullUpdateReport -> Text
renderPullUpdate profile report = T.unlines $ verdict : pullLines <> map snd shown <> leftOut <> nextLine
  where
    outcomes = map (.outcome) report.pulls
    verdict = case report.pulls of
        [] -> "OK: no pull request to update"
        _ ->
            (if pullUpdateExit report == Done then "OK: " else "FAIL: ")
                <> T.intercalate ", " [showText (kindCount word) <> " " <> word | word <- kinds]
    kindCount word = length $ filter ((== word) . kindWord) outcomes
    -- The words of the outcomes found, in the verdict's order.
    kinds = nub $ map kindWord $ sortOn kindRank outcomes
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
    blocks = [(one.number, gainedLines one.number shownData) | one <- report.pulls, Shown shownData <- [one.outcome]]
    (shown, rest) = takeWithin snd gainedShown [(number, line) | (number, lines') <- blocks, line <- lines']
    leftOutNumbers = nub $ map fst rest
    leftOut =
        [ "the "
            <> count (length rest) "line"
            <> " left out "
            <> (if length rest == 1 then "is" else "are")
            <> " in "
            <> T.intercalate ", " ["updates/" <> numberText number <> ".json" | number <- leftOutNumbers]
            <> " under the state dir, and under --json"
        | not $ null rest
        ]
    nextLine = maybe [] (\next -> ["next: " <> next.unNextCommand]) $ nextOf profile report
    -- The words of the line after the kind.
    detail number = \case
        Updated updated ->
            "pushed "
                <> updated.head.unSha
                <> (if null updated.merged then ", a merge made here before" else ", merged " <> remotes updated.merged)
        UpToDate state ->
            "HEAD holds the base's tip and is the remote branch's; GitHub's merge state "
                <> mergeStateStatusName state
                <> " has not caught up"
        Skipped state ->
            "merge state "
                <> mergeStateStatusName state
                <> (if state == MergeUnknown then ": GitHub is computing it; call again later" else "")
        Shown shownData -> "what origin/" <> plainText shownData.base.unBranch <> " gained: " <> gainedCounts shownData
        Conflicted conflict ->
            "merging origin/"
                <> plainText conflict.stopped.unBranch
                <> " stopped on "
                <> count (length conflict.unmerged) "unmerged path"
                <> " in "
                <> plainText (T.pack conflict.worktree)
                <> mergedBefore conflict.merged
                <> "; resolve each path, git add it and git commit to end the merge, then run pr update "
                <> numberText number
                <> " again to push; or git merge --abort"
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
                    MergeLeftInProgress -> "; a merge is left in progress: git merge --abort ends it"
                    NoMergeLeft -> "; no merge is in progress"
        PushRefused refused ->
            "the push of "
                <> plainText refused.branch.unBranch
                <> " was refused (exit "
                <> showText refused.output.code.unNonZeroExit
                <> ")"
                <> (if null refused.merged then "" else "; merged here and not pushed: " <> remotes refused.merged)
        NoMergeBaseHere missing ->
            "HEAD has no merge base with origin/"
                <> plainText missing.base.unBranch
                <> " here; the next command fetches the base and deepens the history, which mends a shallow clone;"
                <> " a branch with no history shared with the base needs git merge --allow-unrelated-histories "
                <> plainText (quoted $ "origin/" <> missing.base.unBranch)
                <> ", then pr update "
                <> numberText number
                <> " again"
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
    UpToDate _ -> "up to date"
    Skipped _ -> "skipped"
    Conflicted _ -> "conflict"
    MergeDeclined _ -> "merge declined"
    PushRefused _ -> "push refused"
    NoMergeBaseHere _ -> "no merge base"


-- | An outcome's place in the verdict's counts.
kindRank :: UpdateOutcome -> Int
kindRank = \case
    Updated _ -> 0
    Shown _ -> 1
    UpToDate _ -> 2
    Skipped _ -> 3
    Conflicted _ -> 4
    MergeDeclined _ -> 5
    PushRefused _ -> 6
    NoMergeBaseHere _ -> 7


-- | The counts of what the base gained, as a show's line prints them.
-- From one commit, two files, one of them on both sides, no rule paths
-- and no definition found it is @1 commit, 2 files, 1 changed on both
-- sides, rule files not checked (no rule-paths in the profile), 0
-- definitions@.
gainedCounts :: ShownData -> Text
gainedCounts shownData = T.intercalate ", " $ remoteCount <> baseCounts
  where
    gained = shownData.gained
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


-- | A show's block: its heading, then the rule files, the files both
-- sides changed (the rule files aside), the remote head's commits, the
-- base's commits, the other files and the definitions, each under its
-- heading when it holds any; every echoed value through 'plainText'. A
-- commit prints by its first 12 hex digits and its subject; a
-- definition by its path, its line, how it changed and its line.
gainedLines :: PullNumber -> ShownData -> [Text]
gainedLines number shownData =
    ("== #" <> numberText number <> " what origin/" <> plainText shownData.base.unBranch <> " gained")
        : concat
            [ section "rule files" ruleSection
            , section "changed on both sides" [plainPath file.path | file <- bothSides]
            , section ("commits on origin/" <> plainText shownData.headBranch.unBranch <> " to merge first") $
                map commitLine gained.remoteCommits
            , section ("commits on origin/" <> plainText shownData.base.unBranch) $ map commitLine gained.baseCommits
            , section "other files" [plainPath file.path | file <- others]
            , definitionSection
            ]
  where
    gained = shownData.gained
    ruleNamed = case gained.ruleFiles of
        RulePathsUnset -> []
        RuleFilesNamed named -> named
    ruleSection = case gained.ruleFiles of
        RulePathsUnset -> []
        RuleFilesNamed named -> map plainPath named
    bothSides = [file | file <- gained.files, file.sides == BothSides, file.path `notElem` ruleNamed]
    others = [file | file <- gained.files, file.sides == BaseAlone, file.path `notElem` ruleNamed]
    definitionSection = case gained.definitions of
        DefinitionsUnset -> ["  definitions: not checked (no definitions in the profile)"]
        DefinitionsFound found -> section "definitions" $ map definitionLine found
    section heading = \case
        [] -> []
        items -> ("  " <> heading <> ":") : map ("    " <>) items
    commitLine commit = T.take 12 commit.sha.unSha <> "  " <> plainText commit.subject
    definitionLine found =
        plainPath found.path
            <> ":"
            <> showText found.lineNumber
            <> "  "
            <> changeWord found.change
            <> "  "
            <> plainText found.text
    changeWord = \case
        DefinitionAdded -> "added"
        DefinitionBodyChanged -> "body changed"
    plainPath = plainText . T.pack


-- | The update's next line, the first that fits: @pr update N...@ over the
-- pull requests shown, which merges what was shown; the fetch of the base
-- for the first with no merge base; @watch N... --wait@ over the ones
-- updated, the wait after the push; none.
nextOf :: Maybe ProfileName -> PullUpdateReport -> Maybe NextCommand
nextOf profile report =
    (pullUpdateSetNext profile <$> nonEmpty [one.number | one <- report.pulls, Shown _ <- [one.outcome]])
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


-- | The items whose lines (each read by the function given) fit within
-- the limit, counted with their newlines, and the rest: the cut falls
-- before the first line that would carry the total past the limit, the
-- first line like any other. From a limit of 4 and the lines @a@, @b@,
-- @c@ (one character and a newline each) the shown are @a@, @b@ (2, then
-- 4) and the rest is @c@ (6 would pass).
takeWithin :: (item -> Text) -> Int -> [item] -> ([item], [item])
takeWithin lineOf limit = go 0
  where
    go _ [] = ([], [])
    go used (item : rest)
        | used' <= limit = let (shown, left) = go used' rest in (item : shown, left)
        | otherwise = ([], item : rest)
      where
        used' = used + T.length (lineOf item) + 1
