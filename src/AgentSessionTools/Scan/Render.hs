{- | The text of the @scan@ report. An allow entry is one
@[[private.allow]]@ table of the profile in use: a term and the tracked
files it may appear in; the hits it allows are left out of the report's
hits: they neither fail the verdict nor print a hit line. The text is
the verdict with the counts (and, when it is not 0, how many hits the
allow entries allowed), then one aligned line per hit: its kind, its
site and the term as configured; then one line per allow entry: its
files, its term and how many hits it allowed, 0 included. The tool's
own words are ASCII, and the first line says whether the scan found a
private term. A path and a term come from git or the profile, not the
tool: a character in them that would break the line (the line separator
U+2028, the paragraph separator U+2029, or any control but the tab) is
shown as @?@.
-}
module AgentSessionTools.Scan.Render
    ( renderScan
    ) where

import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Sha (..))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Scan
    ( AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanReport (..)
    )
import AgentSessionTools.Text (count, plainText, showText)


-- | The verdict, then one line per hit: where, and the term; then one
-- line per allow entry: its files, its term, and how many hits it
-- allowed (not counted as hits, so they do not fail the scan). From a
-- report of one hit of @secret-host@ in @src/a.hs@ line 12 over three
-- files and two commits, with an entry for @me@ in @a.cabal@ that
-- allowed two hits, the text is
-- @FAIL: 1 private term hit in 3 files and 2 commits, 2 hits allowed@,
-- then @file    src/a.hs:12  secret-host@, then
-- @allowed a.cabal  me  2 hits@.
renderScan :: ScanReport -> Text
renderScan report =
    T.unlines $ [verdict] <> map hitLine report.hits <> map allowedLine report.allowed
  where
    verdict
        | null report.hits = "OK: no private term in " <> scanned <> allowedTotal
        | otherwise =
            "FAIL: " <> count (length report.hits) "private term hit" <> " in " <> scanned <> allowedTotal
    -- The total the allow entries allowed goes on the verdict line when it
    -- is not 0, so the first line alone shows that allowed terms are still
    -- in the files, even on OK.
    allowedTotal = case sum $ map (.hitsAllowed) report.allowed of
        0 -> ""
        total -> ", " <> count total "hit" <> " allowed"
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
    allowedLine entry =
        T.justifyLeft 8 ' ' "allowed"
            <> T.justifyLeft filesWidth ' ' (files entry)
            <> "  "
            <> termText entry.term
            <> "  "
            <> count entry.hitsAllowed "hit"
    -- The hit lines align among themselves and the allowed lines among
    -- themselves: one entry's long path list widens no hit line.
    siteWidth = maximum $ 1 : map (T.length . site . (.site)) report.hits
    filesWidth = maximum $ 1 : map (T.length . files) report.allowed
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
