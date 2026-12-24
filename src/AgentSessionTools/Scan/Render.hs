{- | The text of the @scan@ report. An allow entry is one
@[[private.allow]]@ table of the profile in use: a term and the tracked
files it may appear in. The hits it allows are left out of the report's
hits: they neither fail the verdict nor print a hit line. The text is
the verdict with the counts, then one aligned line per hit: its kind,
its site and the term as configured; then one aligned line per scratch
file the branch adds: @scratch@, its path and the pattern its name
matched; then one aligned line per allow
entry: its files, its term and how many hits it allowed, 0 included. An
entry's count covers the files on disk and the lines commits added to
them, so one occurrence can count twice, and the verdict's allowed
count is those counts summed. The verdict's terms clause reads by
whether a hit is left: when the entries' total is not 0 it counts the
allowed hits before the files and commits, with no hit left every hit
was allowed (@all allowed@), and with hits left the allowed hits are
counted apart from the hits listed (@plus N allowed@); at 0, with no
hit left it reads @no private term@, and with hits left it counts them
alone. The marker is OK when no hit is left and no scratch file is
found, else FAIL; when the branch adds one or more scratch files the
verdict opens with their count (@FAIL: 1 scratch file added by the
branch; @), whatever the terms clause after it reads. With no merge
base with the base ref the verdict ends, after the counts, with
@; no merge base with \<ref\> here, so the commits HEAD reaches in this clone were scanned@,
with @ and every file of HEAD counted as added@ after it when the
scratch check ran, the marker decided as with a merge base, and when the base is a branch the report's last
line is the fetch of it (@next: git -C ...@). The tool's own
words are ASCII, and the first line says whether the scan found a
private term that no allow entry allows. A path and a term come from
git or the profile, not the tool: a character in them that would break
the line (the line separator U+2028, the paragraph separator U+2029, or
any control but the tab) is shown as @?@.
-}
module AgentSessionTools.Scan.Render
    ( renderScan
    ) where

import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Git (BaseRef (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), Sha (..))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Scan
    ( AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , MergeBaseLookup (..)
    , MergeBaseMissingData (..)
    , PrivateTermHit (..)
    , ScanReport (..)
    , ScratchCheck (..)
    )
import AgentSessionTools.ScratchFiles (ScratchFile (..), renderScratchPattern)
import AgentSessionTools.Text (count, plainText, showText)


-- | The verdict, then one line per hit: where, and the term; then one
-- line per scratch file: its path and the pattern; then one
-- line per allow entry: its files, its term, and how many hits it
-- allowed (not counted as hits, so they do not fail the scan). With
-- @msg2.txt@ found by @msg*.txt@ and no hit over one file and one
-- commit, the text is
-- @FAIL: 1 scratch file added by the branch; no private term in 1 file and 1 commit@,
-- then @scratch msg2.txt  msg*.txt@. From a
-- report of one hit of @secret-host@ in @src/a.hs@ line 12 over three
-- files and two commits, with an entry for the term @me@ in @a.cabal@
-- that allowed two hits, the text is
-- @FAIL: 1 private term hit, plus 2 allowed, in 3 files and 2 commits@,
-- then @file    src/a.hs:12  secret-host@, then
-- @allowed a.cabal  me  2 hits@. With no merge base with
-- @origin/main@ over one file and one commit in @\/w\/repo@, the text is
-- @OK: no private term in 1 file and 1 commit@ with
-- @; no merge base with origin/main here, so the commits HEAD reaches in this clone were scanned@
-- after it on the one line, then
-- @next: git -C \'\/w\/repo\' fetch --deepen=2147483647 origin \'+refs\/heads\/main:refs\/remotes\/origin\/main\'@.
renderScan :: ScanReport -> Text
renderScan report =
    T.unlines $
        [verdict <> mergeBaseClause]
            <> map hitLine report.hits
            <> map scratchLine report.scratchFiles
            <> map allowedLine report.allowed
            <> fetchLine
  where
    -- A scratch file fails the scan, so when one is found the verdict
    -- opens FAIL with their count before the terms clause, whatever the
    -- terms found.
    verdict = case report.scratchFiles of
        [] -> marker <> ": " <> termsClause
        found -> "FAIL: " <> count (length found) "scratch file" <> " added by the branch; " <> termsClause
    -- With no merge base the commits counted are every one HEAD reaches
    -- in this clone, and, when the scratch check ran, every file of HEAD
    -- counted as added; the verdict says so after the counts, under OK
    -- and FAIL alike, and the fetch of a branch base is the report's last
    -- line.
    (mergeBaseClause, fetchLine) = case report.mergeBase of
        MergeBaseFound _ -> ("", [])
        MergeBaseMissing missing ->
            ( "; no merge base with "
                <> plainText missing.ref.unBaseRef
                <> " here, so the commits HEAD reaches in this clone were scanned"
                <> filesCounted missing.scratchCheck
            , ["next: " <> fetch.unNextCommand | Just fetch <- [missing.fetch]]
            )
    filesCounted = \case
        ScratchCheckRan -> " and every file of HEAD counted as added"
        NoScratchPattern -> ""
    marker = if null report.hits then "OK" else "FAIL"
    -- The allowed hits go on the verdict line when their total is not 0,
    -- so the first line alone shows that allowed terms are still in the
    -- files, even on OK; the line says "no private term" only when none
    -- was found.
    termsClause = case (length report.hits, sum $ map (.hitsAllowed) report.allowed) of
        (0, 0) -> "no private term in " <> scanned
        (0, total) -> count total "private term hit" <> ", all allowed, in " <> scanned
        (found, 0) -> count found "private term hit" <> " in " <> scanned
        (found, total) ->
            count found "private term hit"
                <> ", plus "
                <> showText total
                <> " allowed, in "
                <> scanned
    scanned =
        count report.filesScanned "file"
            <> " and "
            <> count report.commitsScanned "commit"
            <> skipped
    skipped = case skippedCounts of
        [] -> ""
        counts -> " (" <> T.intercalate ", " counts <> " skipped)"
    skippedCounts =
        [ count number noun
        | (number, noun) <-
            [ (report.binariesSkipped, "binary file")
            , (report.symlinksSkipped, "symbolic link")
            , (report.submodulesSkipped, "submodule")
            ]
        , number > 0
        ]
    hitLine hit =
        T.justifyLeft 8 ' ' (kind hit.site)
            <> T.justifyLeft siteWidth ' ' (site hit.site)
            <> "  "
            <> termText hit.term
    scratchLine found =
        T.justifyLeft 8 ' ' "scratch"
            <> T.justifyLeft scratchWidth ' ' (plainText $ T.pack found.path)
            <> "  "
            <> plainText (renderScratchPattern found.matchedBy)
    scratchWidth = maximum $ 1 : map (T.length . plainText . T.pack . (.path)) report.scratchFiles
    allowedLine entry =
        T.justifyLeft 8 ' ' "allowed"
            <> T.justifyLeft filesWidth ' ' (files entry)
            <> "  "
            <> T.justifyLeft termWidth ' ' (termText entry.term)
            <> "  "
            <> count entry.hitsAllowed "hit"
    -- The hit lines align among themselves and the allowed lines among
    -- themselves: one entry's long path list widens no hit line. An
    -- allowed line pads its files and its term, so the counts align too.
    siteWidth = maximum $ 1 : map (T.length . site . (.site)) report.hits
    filesWidth = maximum $ 1 : map (T.length . files) report.allowed
    termWidth = maximum $ 1 : map (T.length . termText . (.term)) report.allowed
    -- A path and a term come from git or the profile, not the tool, so
    -- the files, the term and the site each go through 'plainText', which
    -- shows a line-breaking character as @?@.
    files entry = plainText $ T.intercalate ", " $ map T.pack $ NE.toList entry.paths
    termText = plainText . renderTerm
    kind = \case
        InFile _ -> "file"
        InCommit _ -> "commit"
        InAddedLine _ -> "added"
    site =
        plainText . \case
            InFile inFile -> T.pack inFile.file <> ":" <> showText inFile.lineNumber
            InCommit inCommit -> inCommit.commit.unSha <> ":" <> showText inCommit.lineNumber
            InAddedLine inLine ->
                inLine.commit.unSha <> ":" <> T.pack inLine.file <> ":" <> showText inLine.lineNumber
