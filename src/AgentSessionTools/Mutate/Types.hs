{- | The @mutate@ types: what the command takes ('MutateOptions',
'MutateInput'), a mutant (one planned edit of one file: a name, the
file, the text to replace, its replacement) with its name's and its
repeat count's parsers, the mutants file, what each suite run did, a
mutant's verdict, a path the overlay skipped with why ('SkippedPath',
'OverlaySkipReason'), the report with its verdict ('mutateVerdict') and its
exit ('mutateExit'), and the helpers over these sums' constructors
('outcomeCaught', 'verdictFails', 'verdictReruns'). Why a run refused
or stopped, with the exit function beside each, is
"AgentSessionTools.Mutate.Failure".
-}
module AgentSessionTools.Mutate.Types
    ( MutateOptions (..)
    , MutateInput (..)
    , Mutant (..)
    , MutantName (..)
    , parseMutantName
    , Repeats (unRepeats)
    , parseRepeats
    , repeatsOnce
    , MutantsFile (..)
    , SuiteOutcome (..)
    , outcomeCaught
    , SuiteRun (..)
    , MutantVerdict (..)
    , mutantVerdict
    , verdictFails
    , verdictReruns
    , MutantRun (..)
    , UnmutatedRun (..)
    , OverlaySkipReason (..)
    , SkippedPath (..)
    , MutateReport (..)
    , MutateVerdict (..)
    , mutateVerdict
    , mutateExit
    ) where

import Data.Aeson (ToJSON)
import Data.Char (isAsciiLower, isAsciiUpper, isDigit)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (nameLengthMax)
import AgentSessionTools.GitHub.Types (Seconds)
import AgentSessionTools.Profile (MutateProfile)
import AgentSessionTools.Ps (RunningProcess)
import AgentSessionTools.State (StateDir)
import AgentSessionTools.Text (showText)


-- | What @mutate@ takes: @FILE@, the mutants file, as given (relative to
-- the working directory, or absolute).
newtype MutateOptions = MutateOptions {mutantsFile :: FilePath}
    deriving stock (Eq, Show)


-- | What a run reads, runs and writes.
data MutateInput = MutateInput
    { root :: FilePath
    -- ^ The checkout root, where git runs and the mutants' files are.
    , mutantsFile :: FilePath
    -- ^ The mutants file, as given.
    , profile :: MutateProfile
    -- ^ The suite command and the failed-test line form.
    , logDir :: FilePath
    -- ^ The gate log dir, under which @mutate/@ holds the run's logs.
    , stateDir :: StateDir
    -- ^ The checkout's state dir, under which @mutate/worktree@ is the
    -- worktree.
    }
    deriving stock (Eq, Show)


-- | One mutant: a file of the checkout and the one text to replace in it.
data Mutant = Mutant
    { name :: MutantName
    -- ^ The mutant's name, as parsed; the pre-checks refuse a name another
    -- mutant of the mutants file has (@NameRepeated@), since the report has
    -- one line per name and the logs are named by it.
    , file :: FilePath
    -- ^ The file, relative to the checkout root, as git spells it; the
    -- pre-checks refuse one that is not a regular file git tracks or lists
    -- untracked (@FileNotInTree@), or whose bytes are not UTF-8
    -- (@FileNotText@).
    , from :: Text
    -- ^ The text to replace, as parsed; the pre-checks refuse an empty one
    -- (@TextEmpty@), one the file lacks (@TextAbsent@) and one it holds
    -- more than once (@TextNotUnique@).
    , to :: Text
    -- ^ The replacement, as parsed; the pre-checks refuse one equal to the
    -- text replaced (@TextUnchanged@).
    , arguments :: [Text]
    -- ^ Arguments appended to the suite command for this mutant alone (a test
    -- filter); none by default.
    , repeats :: Repeats
    -- ^ How many times the suite runs under this mutant; one by default.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Mutant


-- | A mutant's name: one safe file-name part of ASCII letters, digits,
-- @-@ and @_@, non-empty, at most 'nameLongest' characters, as
-- 'parseMutantName' admits it; the report carries it, so it has a JSON
-- form.
newtype MutantName = MutantName {unMutantName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A mutant's name from its text: not empty, ASCII letters, digits, @-@
-- and @_@ alone, so a name is never a path or a part of one, and at most
-- 'nameLongest' characters, so its log's name fits a file name. From
-- @guard-dropped@ it is that name; @a/b@, @a b@, the empty text and a
-- name of 232 characters are refused.
parseMutantName :: Text -> Either Text MutantName
parseMutantName raw
    | T.null raw = Left "give a name, not an empty one"
    | not (T.all safe raw) = Left $ "a mutant's name has only ASCII letters, digits, dash and underscore: " <> raw
    | T.length raw > nameLongest =
        Left $
            "a mutant's name has at most "
                <> showText nameLongest
                <> " characters, since its logs are named <name>-<n>.log: "
                <> raw
    | otherwise = Right $ MutantName raw
  where
    safe character =
        isAsciiLower character || isAsciiUpper character || isDigit character || character `elem` ("-_" :: String)


-- | The most characters a mutant's name may hold: the longest file name
-- ('nameLengthMax', 255) less the longest log suffix, @-<n>.log@ with
-- @<n>@ up to 'Int''s nineteen digits (24), so 231.
nameLongest :: Int
nameLongest = nameLengthMax - length ("-" <> show (maxBound :: Int) <> ".log")


-- | A count of suite runs, one or more, as 'parseRepeats' admits it (the
-- one way in; 'repeatsOnce' is the default); the report carries it, so
-- it has a JSON form.
newtype Repeats = Repeats {unRepeats :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A repeat count from a whole number: 1 or more, fitting an 'Int'. From
-- 3 it is 3; 0 and a negative number are refused.
parseRepeats :: Integer -> Either Text Repeats
parseRepeats number
    | number < 1 || number > fromIntegral (maxBound :: Int) =
        Left $ "give a whole number above 0, not " <> showText number
    | otherwise = Right $ Repeats $ fromInteger number


-- | One run, the default.
repeatsOnce :: Repeats
repeatsOnce = Repeats 1


-- | The mutants file, parsed: one or more mutants in the file's order,
-- reached through its accessor.
newtype MutantsFile = MutantsFile {unMutantsFile :: NonEmpty Mutant}
    deriving stock (Eq, Show)


-- | What one suite run did under a mutant; the first constructor that fits
-- wins, in this order.
data SuiteOutcome
    = -- | The time limit elapsed and the suite's process group was ended.
      TimedOut
    | -- | The suite exited 0: every test it ran passed under the mutant.
      Survived
    | -- | The suite exited nonzero and lines of its output named failed
      -- tests: their leaf names, as the suite printed them, in the output's
      -- order.
      Caught (NonEmpty Text)
    | -- | The suite exited nonzero and no line of its output named a failed
      -- test, so no test is known to have run: a build failure, or a runner
      -- that stopped before its tests.
      Untested
    deriving stock (Eq, Show, Generic)


instance ToJSON SuiteOutcome


-- | Whether a run counts as caught: caught, or ended at the limit.
outcomeCaught :: SuiteOutcome -> Bool
outcomeCaught = \case
    Caught _ -> True
    TimedOut -> True
    Survived -> False
    Untested -> False


-- | One run of the suite under a mutant.
data SuiteRun = SuiteRun
    { outcome :: SuiteOutcome
    -- ^ What the suite did.
    , elapsed :: Seconds
    -- ^ The run's wall time, from two clock reads.
    , logFile :: FilePath
    -- ^ The suite's output, relative to the gate log dir.
    , leftovers :: [RunningProcess]
    -- ^ The processes under the worktree after the run; none was ended.
    , unreadable :: Int
    -- ^ The count of the machine's processes whose files the account
    -- running the tool could not read while listing the leftovers, as
    -- @ps@ counts them: anywhere on the machine, not under the worktree,
    -- so it never moves the verdict.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SuiteRun


-- | A mutant's verdict over its runs; which fits is 'mutantVerdict''s,
-- its first clause winning, so each text below names the runs that
-- reach it.
data MutantVerdict
    = -- | No run was untested, not every run survived, not every run
      -- timed out, and every run caught it or timed out.
      MutantCaught
    | -- | Every run ended at the limit.
      MutantTimedOut
    | -- | Every run's tests passed under it.
      MutantSurvived
    | -- | No run was untested, and the runs disagree: some caught it or
      -- timed out, some survived.
      MutantFlaky
    | -- | Any run had no test known to have run.
      MutantUntested
    deriving stock (Eq, Show, Bounded, Enum)


-- | A mutant's verdict from its runs; the first clause that fits wins. From
-- runs that caught, survived and caught, the verdict is flaky.
mutantVerdict :: NonEmpty SuiteRun -> MutantVerdict
mutantVerdict runs
    | any ((== Untested) . (.outcome)) runs = MutantUntested
    | all ((== Survived) . (.outcome)) runs = MutantSurvived
    | all ((== TimedOut) . (.outcome)) runs = MutantTimedOut
    | all (outcomeCaught . (.outcome)) runs = MutantCaught
    | otherwise = MutantFlaky


-- | Whether a verdict fails the run: survived, flaky or untested.
verdictFails :: MutantVerdict -> Bool
verdictFails = \case
    MutantSurvived -> True
    MutantFlaky -> True
    MutantUntested -> True
    MutantCaught -> False
    MutantTimedOut -> False


-- | Whether the survivors file carries the mutant: survived or flaky.
verdictReruns :: MutantVerdict -> Bool
verdictReruns = \case
    MutantSurvived -> True
    MutantFlaky -> True
    MutantCaught -> False
    MutantTimedOut -> False
    MutantUntested -> False


-- | One mutant's runs.
data MutantRun = MutantRun
    { mutant :: Mutant
    -- ^ The mutant these runs applied.
    , runs :: NonEmpty SuiteRun
    -- ^ Its suite runs, in order, as many as its repeats.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON MutantRun


-- | The suite run in the worktree with no mutant applied, before any mutant.
data UnmutatedRun = UnmutatedRun
    { elapsed :: Seconds
    -- ^ Its wall time, from two clock reads.
    , logFile :: FilePath
    -- ^ Its output, relative to the gate log dir.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON UnmutatedRun


-- | Why the overlay (the checkout's changed files copied into the
-- worktree) left a changed path as the worktree's checkout of @HEAD@
-- has it.
data OverlaySkipReason
    = -- | Another kind on disk than a regular file: a link, a directory, a
      -- submodule's path, a socket.
      SkipAnotherKind
    | -- | Gone from the checkout since the status read.
      SkipGoneSinceStatusRead
    | -- | A removed path with a directory at it in the worktree (a staged
      -- submodule removal), so it was not removed.
      SkipDirectoryAtRemovedPath
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON OverlaySkipReason


-- | A changed path of the checkout the overlay skipped, with why.
data SkippedPath = SkippedPath
    { path :: FilePath
    -- ^ The path, relative to the checkout root, as git spells it.
    , reason :: OverlaySkipReason
    -- ^ Why it was left as the worktree's checkout has it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SkippedPath


-- | A run's report: the worktree, what the overlay (the checkout's
-- changed files copied into the worktree) skipped, the unmutated run,
-- each mutant's runs and the survivors file.
data MutateReport = MutateReport
    { worktree :: FilePath
    -- ^ The worktree under the state dir, kept after the run.
    , skipped :: [SkippedPath]
    -- ^ The checkout's changed paths the overlay left as the worktree's
    -- checkout has them, each with why.
    , unmutated :: UnmutatedRun
    -- ^ The run with no mutant applied.
    , mutants :: NonEmpty MutantRun
    -- ^ One per mutant of the file, in the file's order.
    , survivorsFile :: Maybe FilePath
    -- ^ The mutants file of the survived and flaky mutants, relative to the
    -- gate log dir, when there is one.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON MutateReport


-- | The verdict line's word: the subject failed when a mutant's verdict
-- fails the run; a warning when every mutant was caught but a run left a
-- process under the worktree or a changed path was skipped; else done.
data MutateVerdict
    = -- | A mutant survived, was flaky or was untested.
      VerdictFail
    | -- | Every mutant was caught, but a run left a process under the
      -- worktree, or a changed path of the checkout was skipped.
      VerdictWarn
    | -- | Every mutant was caught, nothing left, nothing skipped.
      VerdictOk
    deriving stock (Eq, Show, Bounded, Enum)


-- | A report's verdict, the first clause that fits: 'VerdictFail' when any
-- mutant's verdict fails the run ('verdictFails'), else 'VerdictWarn' when
-- a run left a process or a path was skipped, else 'VerdictOk'.
mutateVerdict :: MutateReport -> MutateVerdict
mutateVerdict report
    | any (verdictFails . mutantVerdict . (.runs)) report.mutants = VerdictFail
    | any leftSomething (concatMap (NE.toList . (.runs)) report.mutants) = VerdictWarn
    | not (null report.skipped) = VerdictWarn
    | otherwise = VerdictOk
  where
    leftSomething run = not (null run.leftovers)


-- | The exit a report means: the subject failed when its verdict is
-- 'VerdictFail' (a mutant survived, was flaky or was untested); else done.
mutateExit :: MutateReport -> Exit
mutateExit report = case mutateVerdict report of
    VerdictFail -> SubjectFailed
    VerdictWarn -> Done
    VerdictOk -> Done
