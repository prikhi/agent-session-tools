{- | The text of the @pr@ reports: one verdict line per write with the
number, the readiness, the head's commit, the base and the url (two
lines under @--dry-run@, the request second); the body read by
@--current@ as an indented block after its verdict; the files as
aligned columns after their count. The tool's own words are ASCII; a
body's line and a path, which it echoes, are folded by 'plainText' (a
control that would break a line shown as @?@, a line end's carriage
return dropped), while the JSON form keeps them exact. No report here
names a next command.
-}
module AgentSessionTools.Pull.Render
    ( renderPullOpen
    , renderPullReady
    , renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Pull (PullFile (..), fileStatusName)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , Sha (unSha)
    , Url (..)
    )
import AgentSessionTools.GitHub.Write (WriteRequest, writeRequestLine)
import AgentSessionTools.Pull.Types
    ( PullBodyCurrentReport (..)
    , PullBodyReport (..)
    , PullFilesReport (..)
    , PullOpenReport (..)
    , PullReadyReport (..)
    , Written (..)
    )
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (count, plainText, showText)


-- | The open report as text: @OK: opened #N ready \<sha\> into \<base\>
-- \<url\>@ (@draft@ for a draft); under @--dry-run@, @OK: dry run,
-- nothing sent@ then the request line. From pull request 7 opened ready
-- at commit @a@ into @main@ the first line is @OK: opened #7 ready
-- a... into main https://...@.
renderPullOpen :: PullOpenReport -> Text
renderPullOpen = \case
    Opened held -> T.unlines ["OK: opened " <> writtenWords held]
    WouldOpen request -> dryRunLines request


-- | The ready report as text: @OK: #N is ready for review \<sha\> into
-- \<base\> \<url\>@; under @--dry-run@, the dry-run verdict then the
-- request line naming the mutation.
renderPullReady :: PullReadyReport -> Text
renderPullReady = \case
    Readied held -> T.unlines ["OK: #" <> numberText held.number <> " is ready for review " <> placeWords held]
    WouldReady request -> dryRunLines request


-- | The body report as text: @OK: the body of #N replaced \<sha\> into
-- \<base\> \<url\>@; @OK: the body of #N is unchanged; nothing sent@;
-- under @--dry-run@, the dry-run verdict then the request line.
renderPullBody :: PullBodyReport -> Text
renderPullBody = \case
    BodyEdited held -> T.unlines ["OK: the body of #" <> numberText held.number <> " replaced " <> placeWords held]
    BodyUnchanged number -> T.unlines ["OK: the body of #" <> numberText number <> " is unchanged; nothing sent"]
    WouldEdit request -> dryRunLines request


-- | The current body as text: @OK: the body of #N read, \<n\> lines,
-- saved@, then the body as an indented block, each line through the
-- echoed-text fold with the line end's carriage return dropped
-- ('bodyLines'). From a body @"a\\r\\nb"@ of pull request 7 the text is
-- @OK: the body of #7 read, 2 lines, saved@, @    a@, @    b@.
renderPullBodyCurrent :: PullBodyCurrentReport -> Text
renderPullBodyCurrent report = T.unlines $ verdict : lines'
  where
    lines' = bodyLines report.body
    verdict = "OK: the body of #" <> numberText report.number <> " read, " <> count (length lines') "line" <> ", saved"


-- | The files report as text: @OK: \<n\> files on #N, +\<a\> -\<d\>@ (the
-- additions and deletions summed), then one line per file in aligned
-- columns: the vendor's status word, @+\<a\>@, @-\<d\>@ and the path
-- (echoed, so folded). From one file @src/a.hs@ added with 3 lines on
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
    widest column = maximum $ 1 : map (T.length . column) report.files


-- | The two lines of a dry run: the verdict, then the request.
dryRunLines :: WriteRequest -> Text
dryRunLines request = T.unlines ["OK: dry run, nothing sent", "request: " <> writeRequestLine request]


-- | The number, the readiness, the commit, the base and the url, as the
-- open verdict prints them: @#7 ready \<sha\> into main \<url\>@.
writtenWords :: Written -> Text
writtenWords held = "#" <> numberText held.number <> " " <> readinessWord held.readiness <> " " <> placeWords held


-- | The commit, the base and the url: @\<sha\> into main \<url\>@.
placeWords :: Written -> Text
placeWords held = held.headSha.unSha <> " into " <> plainText held.base.unBranch <> " " <> plainText held.url.unUrl


-- | @draft@ or @ready@.
readinessWord :: Readiness -> Text
readinessWord = \case
    Draft -> "draft"
    Ready -> "ready"


-- | A number as the verdicts print it.
numberText :: PullNumber -> Text
numberText number = showText number.unPullNumber
