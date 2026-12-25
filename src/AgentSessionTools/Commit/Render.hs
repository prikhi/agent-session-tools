{- | The text of the @commit@ report: a verdict line, then one indented
line per path; the named paths with no change as @unchanged@ lines; the
paths still staged after the commit (or, with nothing to commit, the
named ones staged), counted under a @WARN@ line, at
most 'stillStagedShown' of them listed; for a commit whose read-back
differs, one line per difference, then a @committed:@ line over the
paths; for a write git declined, git's
stderr, then its stdout, as an indented block, then the paths this run
staged. The tool's own words are ASCII; what it echoes (a path, the
subject, git's output) goes through 'plainText', and git's output
through 'bodyLines' (a control that would break a line is shown as
@?@); the JSON form keeps them exact.
-}
module AgentSessionTools.Commit.Render
    ( renderCommit
    , stillStagedShown
    ) where

import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Commit.Types
    ( CommitDeclinedData (..)
    , CommitDifference (..)
    , CommitDiffersData (..)
    , CommitReport (..)
    , CommittedData (..)
    , Decline (..)
    , DeclinedWrite (..)
    , NothingToCommitData (..)
    , TermOnLine (..)
    )
import AgentSessionTools.Git (GitDeclinedData (..))
import AgentSessionTools.GitHub.Types (NonZeroExit (unNonZeroExit), Sha (unSha))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (count, plainText, showText)


-- | The report as text. From a commit at @a0b1c2d...@ holding @a.txt@
-- with the subject @Add a@ and nothing else staged, the text is
-- @OK: committed a0b1c2d with 1 path: Add a@ then @    a.txt@.
renderCommit :: CommitReport -> Text
renderCommit = \case
    Committed landed ->
        T.unlines $
            ( "OK: committed "
                <> shortSha landed.sha
                <> " with "
                <> count (length landed.paths) "path"
                <> ": "
                <> plainText landed.subject
            )
                : committedLines landed
    CommitDiffers differs ->
        T.unlines $
            ("FAIL: committed " <> shortSha differs.committed.sha <> ", but the read-back differs")
                : map differenceLine (NE.toList differs.differences)
                    <> ["committed:"]
                    <> committedLines differs.committed
    NotCommitted decline -> T.unlines $ case decline.write of
        StageDeclined -> declinedLines "add" decline.declined
        CommitDeclined committing ->
            declinedLines "commit" decline.declined
                <> ["staged by this run: " <> plainText (T.pack path) | path <- committing.stagedByRun]
    NothingToCommit nothing ->
        T.unlines $
            "OK: nothing to commit; every named path is unchanged"
                : map pathLine (NE.toList nothing.unchanged)
                    <> stagedLines "with no change on disk to commit" nothing.stillStaged


-- | The verdict of a write git declined, then git's stderr and stdout as
-- one indented block. From @add@, exit 1 and the stderr @lint failed@,
-- @FAIL: git did not commit (git add exited 1)@ then @    lint failed@.
declinedLines :: Text -> GitDeclinedData -> [Text]
declinedLines write declined =
    ("FAIL: git did not commit (git " <> write <> " exited " <> showText declined.code.unNonZeroExit <> ")")
        : bodyLines declined.stderr
            <> bodyLines declined.stdout


-- | The lines under a commit's verdict: each path it holds, each named
-- path that had no change, then the paths still staged. From the paths
-- @a.txt@, the unchanged @t.txt@ and nothing staged, @    a.txt@ then
-- @unchanged: t.txt@.
committedLines :: CommittedData -> [Text]
committedLines landed =
    map pathLine landed.paths
        <> ["unchanged: " <> plainText (T.pack path) | path <- landed.unchanged]
        <> stagedLines "left out of this commit" landed.stillStaged


-- | The paths still staged: none, or a @WARN@ line with their count and
-- the reason given, at most 'stillStagedShown' paths, and a line
-- counting the rest. From @left out of this commit@ and @b.txt@ alone,
-- @WARN: 1 path still staged, left out of this commit@ then @    b.txt@.
stagedLines :: Text -> [FilePath] -> [Text]
stagedLines _ [] = []
stagedLines reason staged =
    ("WARN: " <> count (length staged) "path" <> " still staged, " <> reason)
        : map pathLine shown
            <> ["    and " <> showText (length rest) <> " more (--json lists every one)" | not (null rest)]
  where
    (shown, rest) = splitAt stillStagedShown staged


-- | How many still-staged paths the text form lists: 10, as @gate
-- launch@'s report lists a dirty tree's rows
-- ('AgentSessionTools.Gate.Render.dirtyRowsShown'); @--json@ holds every
-- one.
stillStagedShown :: Int
stillStagedShown = 10


-- | One difference of the read-back. From @MissingPath "a"@, @missing
-- a@; from @NotNamedPath "c"@, @also committed, not named: c@.
differenceLine :: CommitDifference -> Text
differenceLine = \case
    MissingPath path -> "missing " <> plainText (T.pack path)
    NotNamedPath path -> "also committed, not named: " <> plainText (T.pack path)
    StagedAfterCommit path -> "staged again after the commit: " <> plainText (T.pack path)
    TermInCommittedMessage found -> "term " <> renderTerm found.term <> " on line " <> showText found.line


-- | A path, indented.
pathLine :: FilePath -> Text
pathLine path = "    " <> plainText (T.pack path)


-- | A commit's sha cut to seven characters, as the tool prints a head
-- elsewhere.
shortSha :: Sha -> Text
shortSha sha = T.take 7 sha.unSha
