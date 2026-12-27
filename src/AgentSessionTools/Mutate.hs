{- | @agent-session-tools mutate@: a mutants file run against the suite
in a worktree of the checkout (git's own word for a second checkout of
the repository, git-worktree(1); here the detached one under the state
dir, 'worktreePath', kept between runs), the checkout never written. In
order: the mutants file read and parsed; the checkout read (@HEAD@, the
tracked files, the status rows with each untracked file its own row);
the pre-checks over every mutant at once, each file's bytes read once,
beside the read of the processes running under the worktree, every
refusal of either kind printed
at once (a refusal here leaves the worktree untouched); the worktree:
its own root read first where it exists (the isolation receipt: the
read, both paths canonical, must name the worktree, so the suite's git
calls cannot reach the checkout, else the run stops before any reset),
then reset to @HEAD@ and cleaned; added detached at @HEAD@ where it does
not exist (under @--force@, since a directory removed by hand stays
registered and the forced add takes the path again), then its root
read; then the status
rows overlaid on it (the overlay: the checkout's changed files copied
into the worktree, a regular file with its bytes and permissions, a
deleted path removed where a file or a link is at it in the worktree,
any other kind, a path gone since the status read and a directory at a
removed path skipped and listed with why); the run's logs under @\<gate
log dir\>/mutate/@ emptied (the survivors file and the mutants file
given spared, so a rerun that stops keeps its input; each removal read
back);
the unmutated run (the suite with no mutant applied, under the
unmutated run's own limit), whose wall time sets each mutant's limit;
then each mutant, as
many times as its repeat count: the worktree's file written with the
mutant, the suite run under the limit, the file restored from the bytes
read at the pre-checks and read back (bytes and kind), the processes
left under the worktree listed; the survived and flaky mutants written
as a mutants file for a rerun (a stale one removed when none survived);
the report. The types are "AgentSessionTools.Mutate.Types" and, for why
a run refused or stopped, "AgentSessionTools.Mutate.Failure"; the pure
decisions it calls are "AgentSessionTools.Mutate.Internal.Plan" (whether
a mutant's file is one the tool may mutate, and what its kind read
makes of it; the pre-checks' verdict joined with the read of the
processes running under the worktree; the overlay's step per row and
per removal; the restore's read-back),
"AgentSessionTools.Mutate.Internal.File" (the file's parse),
"AgentSessionTools.Mutate.Internal.Apply" (the one-occurrence
replacement), "AgentSessionTools.Mutate.Internal.Outcome" (what a run
did) and "AgentSessionTools.Mutate.Internal.Limit" (the limits; the
unmutated run's own, 'unmutatedLimit', re-exported here).
-}
module AgentSessionTools.Mutate
    ( mutate
    , worktreePath
    , logsDirectory
    , unmutatedLimit
    ) where

import Control.Monad (forM, forM_, unless, when)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT, throwE)
import Data.Bifunctor (first)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Map.Strict (Map)
import Data.Time (diffUTCTime)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Clock (Clock, now)
import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , canonicalPath
    , copyFile
    , listFiles
    , pathExists
    , pathKind
    , readBytes
    , removeFile
    , writeBytes
    )
import AgentSessionTools.Git
    ( Git
    , StatusRow (..)
    , TrackedFile
    , checkoutRoot
    , cleanUntracked
    , headSha
    , resetHard
    , statusRowsEachFile
    , trackedFiles
    , worktreeAddDetached
    )
import AgentSessionTools.GitHub.Types (NonZeroExit (..), Seconds (..))
import AgentSessionTools.Mutate.Failure
    ( MutateError (..)
    , MutateRefusal
    , RestoreDiffersData (..)
    , UnmutatedFailedData (..)
    , UnmutatedFailure (..)
    , WorktreeGitFailedData (..)
    , WorktreeNotIsolatedData (..)
    )
import AgentSessionTools.Mutate.Internal.Apply (applyMutant)
import AgentSessionTools.Mutate.Internal.File (parseMutantsFile, renderMutantsFile)
import AgentSessionTools.Mutate.Internal.Limit (timeLimit, unmutatedLimit)
import AgentSessionTools.Mutate.Internal.Outcome (suiteOutcome)
import AgentSessionTools.Mutate.Internal.Plan
    ( OverlayStep (..)
    , ReadyMutant (..)
    , RemovalStep (..)
    , Source (..)
    , SourceReading (..)
    , SourceStep (..)
    , inTree
    , overlayStep
    , refusalsAtStart
    , removalStep
    , restoreReadBack
    , sourceStep
    )
import AgentSessionTools.Mutate.Types
    ( Mutant (..)
    , MutantName (..)
    , MutantRun (..)
    , MutantsFile (..)
    , MutateInput (..)
    , MutateReport (..)
    , Repeats (unRepeats)
    , SkippedPath (..)
    , SuiteRun (..)
    , UnmutatedRun (..)
    , mutantVerdict
    , verdictReruns
    )
import AgentSessionTools.Process
    ( Argv (..)
    , BoundedOutcome (..)
    , BoundedRun (..)
    , Process
    , ProgramExit (..)
    , runBounded
    )
import AgentSessionTools.Profile (MutateProfile (..))
import AgentSessionTools.Ps (PsInput (..), PsReport (..), ps)
import AgentSessionTools.State (StateDir, stateFilePath)
import AgentSessionTools.Text (DecodedText (..), decodeLenient, decodeUtf8Text, showText)


-- | Run the mutants file against the suite. The outcomes: the refusals
-- (the inner @Left@, every 'MutateRefusal' at once: each mutant failing
-- a pre-check, and the worktree in use), nothing written to the
-- worktree; a 'MutateReport' (the inner @Right@), the exit by
-- 'AgentSessionTools.Mutate.Types.mutateExit'; a 'MutateError' (the
-- outer @Left@): every way the run stops, each constructor of that sum,
-- from the mutants file through the restore.
mutate
    :: (Git :> es, Process :> es, Files :> es, Clock :> es)
    => MutateInput -> Eff es (Either MutateError (Either (NonEmpty MutateRefusal) MutateReport))
mutate input = runExceptT $ do
    mutants <- readMutants input.mutantsFile
    mutantsFile <- orFile $ canonicalPath input.mutantsFile
    head' <- orGit $ headSha input.root
    tracked <- orGit $ trackedFiles input.root
    rows <- orGit $ statusRowsEachFile input.root
    sources <- readSources input.root tracked rows mutants.unMutantsFile
    worktree <- orFile $ canonicalPath $ worktreePath input.stateDir
    held <- orPs $ ps PsInput {root = worktree}
    case refusalsAtStart mutants.unMutantsFile sources held.processes of
        Left refused -> pure $ Left refused
        Right ready -> Right <$> run worktree mutantsFile head' rows ready
  where
    logs = logsDirectory input.logDir
    orGit = ExceptT . fmap (first GitFailed)
    orWorktreeGit worktree =
        ExceptT . fmap (first $ \failure -> WorktreeGitFailed WorktreeGitFailedData {worktree, failure})
    orFile = ExceptT . fmap (first FileFailed)
    orPs = ExceptT . fmap (first LeftoversUnread)
    run worktree mutantsFile head' rows ready = do
        there <- lift $ pathExists worktree
        if there
            then do
                receipt worktree
                orWorktreeGit worktree $ resetHard worktree head'
                orWorktreeGit worktree $ cleanUntracked worktree
            else do
                -- A worktree directory removed by hand stays registered, and git refuses an add at a registered
                -- but missing path without --force, which the add carries.
                orWorktreeGit worktree $ worktreeAddDetached input.root worktree head'
                receipt worktree
        skipped <- concat <$> mapM (overlay worktree) rows
        emptyLogs mutantsFile
        unmutated <- unmutatedRun worktree
        let limit = timeLimit unmutated.elapsed
        results <- forM ready $ runMutant worktree limit
        survivorsFile <- writeSurvivors results
        pure MutateReport {worktree, skipped, unmutated, mutants = results, survivorsFile}
    -- The isolation receipt: the worktree's own root read, canonical,
    -- must name the worktree, else the run stops before any reset or
    -- clean.
    receipt worktree = do
        ownRoot <- orWorktreeGit worktree $ checkoutRoot worktree
        root <- orFile $ canonicalPath ownRoot
        unless (root == worktree) $ throwE $ WorktreeNotIsolated WorktreeNotIsolatedData {worktree, root}
    -- One status row onto the worktree: the old path of a rename removed
    -- first; then the step the plan decides for the row's path; each
    -- answers the paths it skipped, with why.
    overlay worktree row = do
        skippedOld <- concat <$> mapM (removalOf worktree) row.renamedFrom
        kind <- lift $ pathKind $ input.root </> row.path
        skippedNew <- case overlayStep row kind of
            Left failure -> throwE $ FileFailed failure
            Right CopyOver -> orFile (copyFile (input.root </> row.path) (worktree </> row.path)) >> pure []
            Right RemoveFromWorktree -> removalOf worktree row.path
            Right (SkipPath reason) -> pure [SkippedPath {path = row.path, reason}]
        pure $ skippedOld <> skippedNew
    -- A path the overlay removes from the worktree, by what is at it
    -- there: removed and read back, or skipped and listed with why.
    removalOf worktree path = do
        kind <- lift $ pathKind $ worktree </> path
        case removalStep kind of
            Left failure -> throwE $ FileFailed failure
            Right RemovePath -> removal (worktree </> path) >> pure []
            Right (SkipRemoval reason) -> pure [SkippedPath {path, reason}]
    -- A removal read back: a path still there stops the run.
    removal path = do
        lift $ removeFile path
        still <- lift $ pathExists path
        when still $ throwE $ StillThere path
    -- The previous run's logs removed, each removal read back; the
    -- survivors file and the mutants file given are spared; a link under
    -- the logs directory is one entry, removed itself, nothing under its
    -- target touched; a logs directory not there yet holds none.
    emptyLogs mutantsFile =
        lift (listFiles logs) >>= \case
            Right files -> forM_ files $ \file -> do
                spared <- isSpared mutantsFile file
                unless spared $ removal $ logs </> file
            Left failure
                | failure.problem == Missing -> pure ()
                | otherwise -> throwE $ FileFailed failure
    isSpared mutantsFile file
        | file == survivorsName = pure True
        | otherwise = lift $ either (const False) (== mutantsFile) <$> canonicalPath (logs </> file)
    unmutatedRun worktree = do
        let logFile = logsName </> "unmutated.log"
        (ended, elapsed) <- bounded worktree logFile input.profile.suite unmutatedLimit
        let failed failure = UnmutatedFailed UnmutatedFailedData {failure, logFile, worktree}
        case ended of
            Killed -> throwE $ failed UnmutatedTimedOut
            ExitedWithin (ExitedNonZero code) -> throwE $ failed $ UnmutatedExited code.unNonZeroExit
            ExitedWithin ExitedZero -> pure UnmutatedRun {elapsed, logFile}
    -- The suite run in the worktree with its output in the log (a path
    -- under the gate log dir) under the limit, timed by two clock reads,
    -- the seconds rounded up.
    bounded worktree logFile argv limit = do
        start <- lift now
        let job = BoundedRun {argv, directory = worktree, logFile = input.logDir </> logFile, limit}
        ended <- ExceptT $ first SuiteNotStarted <$> runBounded job
        end <- lift now
        pure (ended, Seconds $ ceiling $ diffUTCTime end start)
    runMutant worktree limit ready = do
        let mutant = ready.mutant
            source = ready.source
            target = worktree </> mutant.file
            suite = input.profile.suite
            argv = Argv {program = suite.program, arguments = suite.arguments <> mutant.arguments}
        runs <- forM (1 :| [2 .. mutant.repeats.unRepeats]) $ \ordinal -> do
            orFile $ writeMutated target source mutant
            let logFile = logsName </> (T.unpack mutant.name.unMutantName <> "-" <> show ordinal <> ".log")
            (ended, elapsed) <- bounded worktree logFile argv limit
            restore worktree mutant target source
            output <- orFile $ readBytes $ input.logDir </> logFile
            listed <- orPs $ ps PsInput {root = worktree}
            pure
                SuiteRun
                    { outcome = suiteOutcome input.profile.failedTest ended $ decodeLenient output
                    , elapsed
                    , logFile
                    , leftovers = listed.processes
                    , unreadable = listed.unreadable
                    }
        pure MutantRun {mutant, runs}
    -- The restore from the bytes read at the pre-checks, read back as
    -- bytes and as a kind: a difference, or a read-back that fails, keeps
    -- the worktree and stops.
    restore worktree mutant target source = do
        orFile $ writeBytes target source.bytes
        back <- lift $ readBytes target
        kind <- lift $ pathKind target
        forM_ (restoreReadBack source back kind) $ \found ->
            throwE $ RestoreDiffers RestoreDiffersData {mutant = mutant.name, file = mutant.file, found, worktree}
    -- The survived and flaky mutants as a mutants file; with none, a
    -- previous run's file removed, so no stale list outlives the run.
    writeSurvivors results = do
        let logFile = logsName </> survivorsName
            path = input.logDir </> logFile
        case nonEmpty [held.mutant | held <- NE.toList results, verdictReruns $ mutantVerdict held.runs] of
            Nothing -> removal path >> pure Nothing
            Just survivors -> do
                orFile $ writeBytes path $ TE.encodeUtf8 $ renderMutantsFile $ MutantsFile survivors
                pure $ Just logFile


-- | The mutants file read and parsed: not there or unreadable is
-- 'MutantsFileUnread'; not UTF-8, or not the form, is
-- 'MutantsFileMalformed' with the line saying which.
readMutants :: (Files :> es) => FilePath -> ExceptT MutateError (Eff es) MutantsFile
readMutants file = do
    bytes <- ExceptT $ first MutantsFileUnread <$> readBytes file
    text <- case decodeUtf8Text bytes of
        Decoded text -> pure text
        NotUtf8At offset -> throwE $ MutantsFileMalformed $ notUtf8 <> showText offset
    except $ first MutantsFileMalformed $ parseMutantsFile text
  where
    notUtf8 = "the file is not UTF-8: its bytes stop being UTF-8 at offset "


-- | Each mutant's file read once, by path: in the tree ('inTree': git
-- tracks it as a regular or an executable file, or a status row lists
-- it untracked) and, by what its kind read on disk makes of it
-- ('sourceStep'), read as a regular file, not in the tree, or the run's
-- error; a read the disk refuses is the run's error.
readSources
    :: (Files :> es)
    => FilePath
    -> [TrackedFile]
    -> [StatusRow]
    -> NonEmpty Mutant
    -> ExceptT MutateError (Eff es) (Map FilePath SourceReading)
readSources root tracked rows mutants = Map.fromList <$> mapM reading (NE.toList $ NE.nub $ fmap (.file) mutants)
  where
    reading file = (file,) <$> readOne file
    readOne file
        | not (inTree tracked rows file) = pure SourceNotInTree
        | otherwise =
            lift (sourceStep <$> pathKind (root </> file)) >>= \case
                Left failure -> throwE $ FileFailed failure
                Right SourceNotRegular -> pure SourceNotInTree
                Right (ReadSource kind) -> do
                    bytes <- ExceptT $ first FileFailed <$> readBytes (root </> file)
                    pure $ case decodeUtf8Text bytes of
                        Decoded text -> SourceRead Source {bytes, kind, text}
                        NotUtf8At offset -> SourceNotText offset


-- | The worktree's file written with the mutant applied to the source's
-- text.
writeMutated :: (Files :> es) => FilePath -> Source -> Mutant -> Eff es (Either FileFailure ())
writeMutated target source mutant = writeBytes target $ TE.encodeUtf8 $ applyMutant mutant.from mutant.to source.text


-- | Where a checkout's worktree is: @mutate/worktree@ under the state
-- dir, one per profile and checkout, kept between runs; the run
-- resolves it to its canonical path. From the state dir @/s@ it is
-- @/s/mutate/worktree@.
worktreePath :: StateDir -> FilePath
worktreePath stateDir = stateFilePath stateDir $ "mutate" </> "worktree"


-- | Where a run's logs are: @mutate/@ under the gate log dir, the
-- previous run's files removed at each run but the survivors file and a
-- mutants file the call named that lies there. From the gate log dir
-- @/tmp/l@ it is @/tmp/l/mutate@.
logsDirectory :: FilePath -> FilePath
logsDirectory logDir = logDir </> logsName


-- | The logs' directory name under the gate log dir, which the report's
-- log paths open with.
logsName :: FilePath
logsName = "mutate"


-- | The survivors file's name under the logs: @survivors.toml@.
survivorsName :: FilePath
survivorsName = "survivors.toml"
