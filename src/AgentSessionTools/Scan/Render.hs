{- | The text of the @scan@ report: the verdict with the counts (and,
when it is not 0, how many hits the allow entries let stand), then one
aligned line per hit: its kind, its site and the term as configured;
then one line per allow entry: its files, its term and how many hits it
let stand. An allow entry is one @[[private.allow]]@ table of the
profile in use: a term and the tracked files it may stand in; the hits
it lets stand are out of the report's hits, so they neither fail the
verdict nor print a hit line. The tool's own words are ASCII; the first
line answers; a path and a term come from git or the profile, not the
tool, so a character that would break the line (a control other than
the tab, U+2028, U+2029) is shown as @?@.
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
-- line per allow entry: its files, its term, and how many hits it let
-- stand (left out of the hits and the exit). From a report of one hit in
-- @src/a.hs@ line 12 over three files and two commits, with an entry for
-- @me@ in @a.cabal@ that let two hits stand, the text is @FAIL: 1 private
-- term hit in 3 files and 2 commits, 2 hits let stand@, then
-- @file    src/a.hs:12  secret-host@, then @allowed a.cabal  me  2 hits let stand@.
renderScan :: ScanReport -> Text
renderScan report =
    T.unlines $ [verdict] <> map hitLine report.hits <> map allowedLine report.allowed
  where
    verdict
        | null report.hits = "OK: no private term in " <> scanned <> letStand
        | otherwise =
            "FAIL: " <> count (length report.hits) "private term hit" <> " in " <> scanned <> letStand
    -- The total the allow entries let stand goes on the verdict line when
    -- it is not 0, so the first line alone says the files hold the term.
    letStand = case sum $ map (.hitsAllowed) report.allowed of
        0 -> ""
        total -> ", " <> count total "hit" <> " let stand"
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
            <> " let stand"
    -- The hit lines align among themselves and the allowed lines among
    -- themselves: one entry's long path list widens no hit line.
    siteWidth = maximum $ 1 : map (T.length . site . (.site)) report.hits
    filesWidth = maximum $ 1 : map (T.length . files) report.allowed
    -- A path and a term come from git or the profile, not the tool, so
    -- each (the files, the term, the site) goes through 'plainText', which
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
