{- | The text of the @pr@ reports: one verdict line per write carrying
the same five facts (the number, the readiness, the head's commit, the
base and the url, through 'writtenWords'); a body left unchanged as one
line, nothing sent; under @--dry-run@, two lines, the verdict then the
request; the body read by @--current@ as an indented block after its
verdict, cut at 'currentBodyShown' with the state file named for the
rest; the files as aligned columns after their count and line totals. The
tool's own words are ASCII; what it echoes (a body's line, a path, the
base branch, the url) goes through 'plainText' (a control that would
break a line is shown as @?@), and a body's lines through 'bodyLines',
which drops a line end's carriage return; the JSON form keeps them
exact. No report here names a next command.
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
    , Sha (unSha)
    , Url (..)
    , numberText
    , readinessName
    )
import AgentSessionTools.GitHub.Write (WriteRequest, writeRequestLine)
import AgentSessionTools.Pull.Types
    ( PullBodyCurrentReport (..)
    , PullBodyReport (..)
    , PullFilesReport (..)
    , PullOpenReport (..)
    , PullReadyReport (..)
    , WrittenPull (..)
    , currentBodyShown
    )
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (count, plainText, showText)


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
    (shown, rest) = takeWithin currentBodyShown block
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


-- | The lines that fit within the limit, counted with their newlines,
-- and the rest: the cut falls before the first line that would carry
-- the total past the limit, the first line like any other. From a
-- limit of 4 and the lines @a@, @b@, @c@ (one character and a newline
-- each) the shown are @a@, @b@ (2, then 4) and the rest is @c@ (6
-- would pass).
takeWithin :: Int -> [Text] -> ([Text], [Text])
takeWithin limit = go 0
  where
    go _ [] = ([], [])
    go used (line : rest)
        | used' <= limit = let (shown, left) = go used' rest in (line : shown, left)
        | otherwise = ([], line : rest)
      where
        used' = used + T.length line + 1
