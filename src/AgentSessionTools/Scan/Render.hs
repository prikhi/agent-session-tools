{- | The text of the @scan@ report: the verdict with the counts, then one
aligned line per hit: its kind, its site and the term as configured;
then one line per allow entry: its files, its term and the hits it let
stand. The tool's own words are ASCII; the first line answers; a path
and a term are echoed, a control in them shown as @?@.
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
-- line per allow entry. From a report of one hit in @src/a.hs@ line 12
-- over three files and two commits the text is @FAIL: 1 private term hit
-- in 3 files and 2 commits@, then @file    src/a.hs:12  secret-host@;
-- with an entry that let two hits of @me@ stand in @a.cabal@, then
-- @allowed a.cabal  me  2 hits let stand@.
renderScan :: ScanReport -> Text
renderScan report = T.unlines $ verdict : map hitLine report.hits <> map allowedLine report.allowed
  where
    verdict
        | null report.hits = "OK: no private term in " <> scanned
        | otherwise = "FAIL: " <> count (length report.hits) "private term hit" <> " in " <> scanned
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
    -- A path and a term are echoed (git's index and the profile write
    -- them), so each is folded as every echoed line is.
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
            InAddedLine inLine -> inLine.commit.unSha <> ":" <> T.pack inLine.file <> ":" <> showText inLine.lineNumber
