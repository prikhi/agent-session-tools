{- | What the table says of a text: which rows match it and what class
it is. 'matchingRows' is every row whose pattern matches it (the
multi-label match, since a chained command counts for every procedure
it holds). 'classOf' is the class of a script file or a block from its
content: 'Project' when any profile row (or the notes-root row)
matches, else 'GenericGitHub' when any GitHub row does, else
'GenericShell' when any shell row does, else 'OneOff'; the first
clause that fits winning. Pure.
-}
module AgentSessionTools.Census.Internal.Classify
    ( matchingRows
    , classOf
    ) where

import Data.Text (Text)

import AgentSessionTools.Census.Internal.Table (TableRow (..), rowClass)
import AgentSessionTools.Census.Types (ProcedureClass (..))
import AgentSessionTools.Profile (patternMatches)


-- | Every row whose pattern matches the text, in the table's order. From
-- a table of @git-read@ and @git-push@ over @git status && git push@,
-- both rows.
matchingRows :: [TableRow] -> Text -> [TableRow]
matchingRows table text = [row | row <- table, patternMatches row.rowPattern text]


-- | The class of a text by the rows that match it, the first clause that
-- fits winning: 'Project' when a profile row or the notes-root row
-- matches; 'GenericGitHub' when a GitHub row does; 'GenericShell' when
-- a shell row does; 'OneOff' when none does. A text that both a shell
-- row and a profile row match is 'Project'.
classOf :: [TableRow] -> Text -> ProcedureClass
classOf table text
    | matchesClass Project = Project
    | matchesClass GenericGitHub = GenericGitHub
    | matchesClass GenericShell = GenericShell
    | otherwise = OneOff
  where
    matched = matchingRows table text
    matchesClass wanted = any (\row -> rowClass row.source == wanted) matched
