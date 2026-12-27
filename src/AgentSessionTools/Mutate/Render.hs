{- | The text of the @mutate@ report: a verdict line (the counts by
verdict, caught including timed out, whose count prints again in
parentheses; the unmutated run's time and the limit derived from it;
the worktree), then one line per mutant in the file's order (its
marker, its name, its verdict with how many of its runs caught it
where it ran more than once, its runs' wall times summed, its logs, the
processes its runs left, each once, and the last run's count of the
machine's processes @ps@ could not read), the names of the tests that
caught it indented under its line, then one line per skipped path, in
aligned columns, with why it was skipped, and the survivors file when
there is one. The
markers: @OK@ for a mutant caught or timed out,
@FAIL@ for one survived, flaky or untested; the verdict line's word is
'mutateVerdict''s: @FAIL@ when any mutant's marker is, else @WARN@ when
a run left a process or a path was skipped, else @OK@ (the unreadable
count prints on the line and never moves the verdict, since it is not
placed under the worktree). The tool's own words are ASCII; what it
echoes (a name, a test's name, a path, an argv) goes through
'plainText'; the JSON form keeps them exact.
-}
module AgentSessionTools.Mutate.Render
    ( renderMutate
    ) where

import Data.Function (on)
import Data.List (nub, nubBy)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Mutate.Internal.Limit (timeLimit)
import AgentSessionTools.Mutate.Types
    ( Mutant (..)
    , MutantName (..)
    , MutantRun (..)
    , MutantVerdict (..)
    , MutateReport (..)
    , MutateVerdict (..)
    , OverlaySkipReason (..)
    , SkippedPath (..)
    , SuiteOutcome (..)
    , SuiteRun (..)
    , UnmutatedRun (..)
    , mutantVerdict
    , mutateVerdict
    , outcomeCaught
    , verdictFails
    )
import AgentSessionTools.Ps (RunningProcess (..))
import AgentSessionTools.Ps.Render (processCount, processLine)
import AgentSessionTools.Text (count, plainText, showText)


-- | The report as text. From one mutant @guard-dropped@ caught in 38 s
-- by one test after an unmutated run of 142 s in the worktree @/w@, the
-- text is @OK: 1 mutant: 1 caught, 0 survived, 0 flaky, 0 untested (0
-- timed out); the unmutated run 142s, the limit 426s; the worktree /w@,
-- then @OK    guard-dropped  caught  38s  mutate/guard-dropped-1.log@,
-- then the test's name indented under it.
renderMutate :: MutateReport -> Text
renderMutate report =
    T.unlines $
        verdictLine
            : concatMap mutantLines lines'
                <> map skippedLine report.skipped
                <> maybe [] (pure . survivorsLine) report.survivorsFile
  where
    lines' = map mutantLine $ NE.toList report.mutants
    verdictLine =
        verdictWord (mutateVerdict report)
            <> ": "
            <> count (length lines') "mutant"
            <> ": "
            <> showText (countOf MutantCaught + countOf MutantTimedOut)
            <> " caught, "
            <> showText (countOf MutantSurvived)
            <> " survived, "
            <> showText (countOf MutantFlaky)
            <> " flaky, "
            <> showText (countOf MutantUntested)
            <> " untested ("
            <> showText (countOf MutantTimedOut)
            <> " timed out); the unmutated run "
            <> seconds report.unmutated.elapsed
            <> ", the limit "
            <> seconds (timeLimit report.unmutated.elapsed)
            <> "; the worktree "
            <> plainText (T.pack report.worktree)
    countOf wanted = length [() | line <- lines', line.verdict == wanted]
    mutantLines line =
        T.intercalate
            "  "
            [ line.marker <> padding (4 - T.length line.marker)
            , pad nameWidth line.name
            , pad wordWidth line.word
            , T.justifyRight timeWidth ' ' line.time
            , line.logs <> line.leftoverClause
            ]
            : map (("        " <>) . plainText) line.failed
    nameWidth = maximum $ map (T.length . (.name)) lines'
    wordWidth = maximum $ map (T.length . (.word)) lines'
    timeWidth = maximum $ map (T.length . (.time)) lines'
    pad width text = text <> padding (width - T.length text)
    padding width = T.replicate (max 0 width) " "
    -- The skipped paths padded to the widest, as the mutant lines pad their names.
    skipWidth = maximum $ 0 : map (T.length . plainText . T.pack . (.path)) report.skipped
    skippedLine held =
        "SKIP  "
            <> pad skipWidth (plainText $ T.pack held.path)
            <> "  "
            <> skipWords held.reason
            <> "; left as the worktree's checkout of HEAD has it"
    skipWords = \case
        SkipAnotherKind -> "not a regular file"
        SkipGoneSinceStatusRead -> "gone from the checkout since the status read"
        SkipDirectoryAtRemovedPath -> "a directory at its path in the worktree, not removed"
    survivorsLine file =
        "survivors: "
            <> plainText (T.pack file)
            <> " under the gate log dir, the survived and flaky mutants as a mutants file; mutate on it reruns them"


-- | The verdict line's word, by enumeration.
verdictWord :: MutateVerdict -> Text
verdictWord = \case
    VerdictFail -> "FAIL"
    VerdictWarn -> "WARN"
    VerdictOk -> "OK"


-- | One mutant's line, in parts.
data MutantLine = MutantLine
    { marker :: Text
    -- ^ @OK@ or @FAIL@.
    , name :: Text
    -- ^ The mutant's name.
    , verdict :: MutantVerdict
    -- ^ Its verdict.
    , word :: Text
    -- ^ The verdict's word and, where there were several runs, how many
    -- of them caught it (timed out counted as caught): @flaky, 1 of 2
    -- caught@.
    , time :: Text
    -- ^ The runs' wall times summed, in seconds.
    , logs :: Text
    -- ^ The runs' logs, relative to the gate log dir.
    , leftoverClause :: Text
    -- ^ The processes the runs left, each once by identity, and the last
    -- run's count of the machine's processes @ps@ could not read, after
    -- the logs; empty when none.
    , failed :: [Text]
    -- ^ The names of the tests that caught it, each once, in the order
    -- the logs printed them.
    }


-- | A mutant's line from its runs. From a mutant @m@ caught once in 38 s
-- the marker is @OK@, the word @caught@, the time @38s@; from @m@ caught
-- in one of two runs the marker is @FAIL@ and the word @flaky, 1 of 2
-- caught@.
mutantLine :: MutantRun -> MutantLine
mutantLine held =
    MutantLine
        { marker = if verdictFails verdict then "FAIL" else "OK"
        , name = plainText held.mutant.name.unMutantName
        , verdict
        , word = verdictName verdict <> runsCount
        , time = seconds $ Seconds $ sum $ map (.elapsed.unSeconds) runs
        , logs = T.unwords $ map (plainText . T.pack . (.logFile)) runs
        , leftoverClause = leftoverWords
        , failed = nub $ concatMap failedOf runs
        }
  where
    runs = NE.toList held.runs
    verdict = mutantVerdict held.runs
    runsCount
        | length runs > 1 = ", " <> showText caughtRuns <> " of " <> showText (length runs) <> " caught"
        | otherwise = ""
    caughtRuns = length $ filter (outcomeCaught . (.outcome)) runs
    failedOf run = case run.outcome of
        Caught names -> NE.toList names
        TimedOut -> []
        Survived -> []
        Untested -> []
    -- Each leftover once, by identity: a process two runs outlived is one process.
    leftovers = nubBy ((==) `on` (.identity)) $ concatMap (.leftovers) runs
    -- The last run's count: it is machine-wide, so a sum over the runs would count one state several times.
    unreadable = (NE.last held.runs).unreadable
    leftoverWords =
        T.concat $
            [ "; " <> processCount (length leftovers) <> " left: " <> T.intercalate ", " (map processLine leftovers)
            | not (null leftovers)
            ]
                <> ["; " <> processCount unreadable <> " of the machine could not be read" | unreadable > 0]


-- | A verdict's word on the mutant's line, by enumeration.
verdictName :: MutantVerdict -> Text
verdictName = \case
    MutantCaught -> "caught"
    MutantTimedOut -> "timed out"
    MutantSurvived -> "survived"
    MutantFlaky -> "flaky"
    MutantUntested -> "untested"


-- | Whole seconds with their unit: @38s@.
seconds :: Seconds -> Text
seconds held = showText held.unSeconds <> "s"
