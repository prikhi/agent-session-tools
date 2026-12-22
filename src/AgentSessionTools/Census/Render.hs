{- | The text of the @census@ reports: the first line is the verdict.
The scripts report prints its verdict with the file and block counts
under the root, then the rows per class and per run dir and one aligned
line per row. The commands report prints its verdict with the command,
session, dropped and unmatched counts (and the empty files passed over,
when any), then one aligned line per procedure, then @samples:@ and,
per procedure with any, its name and its samples as indented lines,
each cut to 'sampleLength' characters. A report without the profile's
@[census]@ table opens @WARN@ and says so on its second line: the
profile's rows and the notes-root row are not in the table, so no row
is Project. The tool's own words are ASCII; a path, a run dir, a hint,
a procedure's name and a sample, which it echoes, are folded by
'plainText' (a control that would break a line, a sample's newline
among them, is shown as @?@), while the JSON form keeps them exact.
-}
module AgentSessionTools.Census.Render
    ( renderScripts
    , renderCommands
    ) where

import Data.List (transpose)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Census.Types
    ( ClassCount (..)
    , CommandsReport (..)
    , ProcedureRow (..)
    , ProfileTable (..)
    , RunDirCount (..)
    , ScriptKind (..)
    , ScriptRow (..)
    , ScriptsReport (..)
    , classWord
    , coveringCommandWords
    )
import AgentSessionTools.Profile (ProcedureName (..))
import AgentSessionTools.Text (count, plainText, showText)


-- | The scripts report as text. The first line is the verdict: @OK:
-- \<n\> script files and \<m\> blocks under \<root\>@, @WARN:@ in place
-- of @OK:@ without the profile's @[census]@ table, then the one line
-- saying so. Then the heading @class  rows@ and one line per class, in
-- the report's order (the class sum's: @GenericShell@,
-- @GenericGitHub@, @Project@, @OneOff@); the heading @run dir  rows@
-- and one line per run dir, @(root)@ for the rows directly under the
-- root; then the heading @location  run dir  class  hint@ and one line
-- per row, where a block's location is its file and the line of its
-- opening fence as @file:line@, and an empty hint prints @(none)@.
-- From one row, the file @/n/a/x.sh@ of class @GenericShell@ with the
-- hint @echo a@, the text is @OK: 1 script file and 0 blocks under
-- /n@, the four class lines, @a  1@ under its heading, and @/n/a/x.sh
-- a  GenericShell  echo a@ under its heading, the columns padded.
renderScripts :: ScriptsReport -> Text
renderScripts report = T.unlines $ verdict : tableLines <> classLines <> runDirLines <> rowLines
  where
    files = length $ filter (\row -> row.kind == WholeFile) report.rows
    blocks = length report.rows - files
    verdict =
        verdictOpening report.profileTable
            <> count files "script file"
            <> " and "
            <> count blocks "block"
            <> " under "
            <> plainText (T.pack report.root)
    tableLines = case report.profileTable of
        ProfileTableUsed -> []
        NoProfileTable -> [noTableLine <> ", and no skip-dirs pattern passed a directory over"]
    classLines =
        aligned [PadRight, PadLeft] $
            ["class", "rows"]
                : [[classWord classCount.scriptClass, showText classCount.count] | classCount <- report.byClass]
    runDirLines =
        aligned [PadRight, PadLeft] $
            ["run dir", "rows"]
                : [[runDirWord runDirCount.runDir, showText runDirCount.count] | runDirCount <- report.byRunDir]
    rowLines =
        aligned [PadRight, PadRight, PadRight, NoPad] $
            ["location", "run dir", "class", "hint"]
                : [ [location row, runDirWord row.runDir, classWord row.scriptClass, hintWord row.hint]
                  | row <- report.rows
                  ]
    location row = plainText $ T.pack row.file <> lineSuffix row.kind
    lineSuffix = \case
        WholeFile -> ""
        FencedBlock line -> ":" <> showText line
    runDirWord = maybe "(root)" plainText
    hintWord hint = if T.null hint then "(none)" else plainText hint


-- | The commands report as text. The first line is the verdict: @OK:
-- \<c\> commands in \<s\> sessions, \<d\> dropped as
-- credential-looking, \<u\> unmatched@, then @, \<e\> empty files
-- passed over@ when the count is not 0, @WARN:@ in place of @OK:@
-- without the profile's @[census]@ table, then the one line saying so.
-- Then the heading @procedure  class  sessions  commands  covered by@
-- and one line per row, in the report's order, @(none)@ for a row no
-- command covers; then @samples:@ and, per row with any sample, its
-- name and each sample indented four spaces, cut to 'sampleLength'
-- characters and folded. From one row @git-read@ of class
-- @GenericShell@ with 1 session, 2 commands and the sample @git
-- status@, the text is @OK: 2 commands in 1 session, 0 dropped as
-- credential-looking, 0 unmatched@, the heading, @git-read
-- GenericShell  1  2  (none)@ with its columns padded, @samples:@,
-- @git-read@ and @    git status@.
renderCommands :: CommandsReport -> Text
renderCommands report = T.unlines $ verdict : tableLines <> rowLines <> sampleLines
  where
    verdict =
        verdictOpening report.profileTable
            <> count report.commands "command"
            <> " in "
            <> count report.sessions "session"
            <> ", "
            <> showText report.dropped
            <> " dropped as credential-looking, "
            <> showText report.unmatched
            <> " unmatched"
            <> emptyWords
    emptyWords
        | report.emptyFiles == 0 = ""
        | otherwise = ", " <> count report.emptyFiles "empty file" <> " passed over"
    tableLines = case report.profileTable of
        ProfileTableUsed -> []
        NoProfileTable -> [noTableLine]
    rowLines =
        aligned [PadRight, PadRight, PadLeft, PadLeft, NoPad] $
            ["procedure", "class", "sessions", "commands", "covered by"]
                : [ [ name row
                    , classWord row.procedureClass
                    , showText row.sessions
                    , showText row.commands
                    , maybe "(none)" coveringCommandWords row.coveredBy
                    ]
                  | row <- report.rows
                  ]
    sampleLines =
        "samples:" : concat [name row : map sampleLine row.samples | row <- report.rows, not $ null row.samples]
    sampleLine sample = "    " <> plainText (T.take sampleLength sample)
    name row = plainText row.procedure.unProcedureName


-- | How a verdict opens: @OK: @ with the profile's table, @WARN: @
-- without it (no row is then Project).
verdictOpening :: ProfileTable -> Text
verdictOpening = \case
    ProfileTableUsed -> "OK: "
    NoProfileTable -> "WARN: "


-- | The line under a @WARN@ verdict saying why: no @[census]@ table is
-- in use, so the profile's rows and the notes-root row are not in the
-- table and no row is Project.
noTableLine :: Text
noTableLine =
    "WARN: no [census] table in use: the profile's rows and the notes-root row are not in the table, "
        <> "so no row is Project"


-- | How many characters of a sample the text form prints: 200.
sampleLength :: Int
sampleLength = 200


-- | How a column's cells are padded.
data Padding
    = -- | Padded on the right to the column's width: a word.
      PadRight
    | -- | Padded on the left: a count.
      PadLeft
    | -- | As it is: a last column that may be long.
      NoPad


-- | Rows in aligned columns, two spaces between: each column as wide as
-- its widest cell, each cell padded as its column says. From the
-- paddings @[PadRight, PadLeft]@ over the rows @[["a", "1"], ["bb",
-- "10"]]@ the lines are @a    1@ and @bb  10@.
aligned :: [Padding] -> [[Text]] -> [Text]
aligned paddings rows = map layout rows
  where
    widths = map (maximum . map T.length) $ transpose rows
    layout cells = T.intercalate "  " $ zipWith3 pad paddings widths cells
    pad padding width cell = case padding of
        PadRight -> T.justifyLeft width ' ' cell
        PadLeft -> T.justifyRight width ' ' cell
        NoPad -> cell
