{- | The @mutate@ command's stop builders: one stop line per refusal
('mutateRefusalStops': one per refused mutant, in the file's order, then
one for a worktree in use, none with a next command, since each fix is
an edit of the mutants file or the checkout, or a wait), and the stop
line of an error ('mutateStop'): the mutants file unread or malformed,
a read of the checkout git could not make (with @doctor@ next), a git
call in the worktree that failed or a worktree's path that is no
worktree of this checkout (each with the way out in its why: the
unlock, the removal, or @rm -r@), a file unread or unwritten, a suite
that could not start (its program, or the log it could not open, as the
site, the why saying what of it failed), an unmutated run that failed,
the leftovers unread, a restore that read back differently, or a
removal that did not take (with the removal by hand next). Each in the one stop-line form of
"AgentSessionTools.Render.Stop", whose 'renderStop' folds the @what@,
the @site@ and the @why@ as it folds any echoed text.
-}
module AgentSessionTools.Render.Stop.Mutate
    ( mutateRefusalStops
    , mutateStop
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import System.FilePath ((</>))

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Git (describeGitFailure)
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Mutate (unmutatedLimit)
import AgentSessionTools.Mutate.Failure
    ( MutantRefusal (..)
    , MutateError (..)
    , MutateRefusal (..)
    , RefusalReason (..)
    , RestoreDiffersData (..)
    , RestoreReadBack (..)
    , UnmutatedFailedData (..)
    , UnmutatedFailure (..)
    , WorktreeGitFailedData (..)
    , WorktreeNotIsolatedData (..)
    )
import AgentSessionTools.Mutate.Types (MutantName (..))
import AgentSessionTools.Process (LogFileUnopenedData (..), ProcessFailure (..), ProgramNotStartedData (..))
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Ps.Render (processCount, processLine)
import AgentSessionTools.Render.Stop (Stop (..), doctorNext, removeNext)
import AgentSessionTools.Render.Stop.Ps (psStop)
import AgentSessionTools.Text (showText)


-- | One stop per refusal, in order, for the command's text, the checkout
-- root (@/w@ below) and the worktree's path: a refused mutant's stop
-- names the mutant and what its pre-check found, at its file under the
-- root; a worktree in use names the processes. @mutate@ refusing @typo@,
-- whose text is not in @src/a.hs@, in the checkout root @/w@ prints
-- @agent-session-tools: mutate: mutant typo's text to replace is not in
-- the file (/w/src/a.hs); the text to replace is no longer in the file,
-- or the mutant names the wrong file: fix from or file in the mutants
-- file.@
mutateRefusalStops :: Text -> FilePath -> FilePath -> NonEmpty MutateRefusal -> NonEmpty Stop
mutateRefusalStops command root worktree = fmap itemStop
  where
    itemStop = \case
        MutantRefused refused -> reasonStop command root refused
        WorktreeInUse running ->
            Stop
                { command
                , what = "the worktree is in use"
                , site = T.pack worktree
                , why =
                    processCount (length running)
                        <> (if length running == 1 then " runs" else " run")
                        <> " under it ("
                        <> T.intercalate ", " (map processLine $ NE.toList running)
                        <> "): another run, or a suite a stopped run left; wait for them or end them, then run again"
                , next = Nothing
                }


-- | A refused mutant's stop, for the command's text and the checkout
-- root: the mutant and its reason as the what, its file under the root
-- as the site, the fix as the why, no next command. From the mutant @a@
-- over @src/a.hs@ with an empty text to replace, under @/w@, the what is
-- @mutant a has an empty text to replace@ and the site @/w/src/a.hs@.
reasonStop :: Text -> FilePath -> MutantRefusal -> Stop
reasonStop command root refused = Stop {command, what, site = T.pack $ root </> refused.file, why, next = Nothing}
  where
    (what, why) = case refused.reason of
        TextEmpty -> (mutant <> " has an empty text to replace", "give from a text the file holds once")
        TextAbsent ->
            ( mutant <> "'s text to replace is not in the file"
            , "the text to replace is no longer in the file, or the mutant names the wrong file: fix from or file "
                <> "in the mutants file"
            )
        TextNotUnique times ->
            ( mutant <> "'s text to replace occurs " <> showText times <> " times in the file"
            , "give from a text the file holds once: widen it"
            )
        TextUnchanged ->
            ( mutant <> "'s replacement equals its text to replace"
            , "a mutant that changes nothing would read as a survivor: give to another text"
            )
        FileNotInTree ->
            ( mutant <> "'s file is not a regular file git tracks or lists untracked"
            , "name a file of the checkout as git spells it from the root; a link, a submodule, a directory or an "
                <> "ignored file is not one"
            )
        FileNotText offset ->
            ( mutant <> "'s file is not UTF-8"
            , "its bytes stop being UTF-8 at offset " <> showText offset <> "; a mutant edits text"
            )
        NameRepeated ->
            ( mutant <> "'s name is repeated in the mutants file"
            , "give each mutant a name of its own, since the report has one line per name"
            )
    mutant = "mutant " <> refused.mutant.unMutantName


-- | An error's stop line, for the command's text, the profile named on
-- the command line (which the @doctor@ next command carries), the
-- checkout root, the mutants file as given and the gate log dir (@/tmp/l@
-- below, under which the unmutated run's log is). An unmutated run that
-- exited 3 in the worktree @/s/mutate/worktree@ reads
-- @agent-session-tools: mutate: the unmutated run failed
-- (/tmp/l/mutate/unmutated.log); the suite exited 3 with no mutant
-- applied, so no mutant can be judged: read the log, and fix the suite or
-- the checkout's changed files, which were copied into the worktree; the
-- worktree /s/mutate/worktree is kept.@
mutateStop :: Text -> Maybe ProfileName -> FilePath -> FilePath -> FilePath -> MutateError -> Stop
mutateStop command profile root mutantsFile logDir = \case
    MutantsFileUnread failure ->
        stop "the mutants file could not be read" (T.pack failure.path) (describeFileProblem failure.problem) Nothing
    MutantsFileMalformed why -> stop "the mutants file does not parse" (T.pack mutantsFile) why Nothing
    GitFailed failure ->
        stop "git could not answer" (T.pack root) (describeGitFailure failure) $ Just $ doctorNext profile
    WorktreeGitFailed failed ->
        stop
            "git could not answer in the worktree"
            (T.pack failed.worktree)
            (describeGitFailure failed.failure <> "; " <> removal)
            Nothing
    WorktreeNotIsolated held ->
        stop
            "the worktree's path is not a worktree of this checkout"
            (T.pack held.worktree)
            ( "its own root read names "
                <> T.pack held.root
                <> ", so the suite's git calls would reach that checkout; "
                <> removal
            )
            Nothing
    FileFailed failure ->
        stop "a file could not be read, copied or written" (T.pack failure.path) (problemOf failure) Nothing
    SuiteNotStarted failure ->
        stop "the suite command could not be started" (startSite failure) (startWhy failure) Nothing
    UnmutatedFailed failed ->
        stop "the unmutated run failed" (T.pack $ logDir </> failed.logFile) (unmutatedWords failed) Nothing
    LeftoversUnread failure -> let held = psStop failure in stop unlisted held.site held.why Nothing
    RestoreDiffers differs ->
        stop
            "the restore read back differently"
            (T.pack $ differs.worktree </> differs.file)
            ( "after the mutant "
                <> differs.mutant.unMutantName
                <> " "
                <> foundWords differs.found
                <> "; the worktree is kept: check the file by hand, then run again, which resets the worktree"
            )
            Nothing
    StillThere path ->
        stop
            "a file is still there after its removal"
            (T.pack path)
            "the run removed it and read it back still there; run again after the removal"
            (Just $ removeNext path)
  where
    stop what site why next = Stop {command, what, site, why, next}
    -- The stop's site and its why, read from the failure, the site named once: the program it names, the log
    -- it could not open, or, for a child whose process-table line was unread (which a bounded run never
    -- answers, since it reads no such line), the suite command itself.
    startSite = \case
        ProgramNotFound program -> T.pack program
        ProgramNotStarted failed -> T.pack failed.program
        LogFileUnopened failed -> T.pack failed.path
        ChildIdentityUnread _ -> "the suite command"
    startWhy = \case
        ProgramNotFound _ -> "it is not installed or not on the PATH; install it"
        ProgramNotStarted failed -> "it could not be started: " <> failed.why
        LogFileUnopened failed -> "the log file could not be opened: " <> describeFileProblem failed.problem
        ChildIdentityUnread why -> "its process-table line could not be read: " <> why
    unlisted = "the processes under the worktree could not be listed"
    removal =
        "clear the path by hand (a worktree git lists as locked, which its line names: git worktree unlock on it, "
            <> "after which the next run's forced add takes the path again; a worktree git lists: git worktree remove "
            <> "--force; anything else at the path: rm -r), then run again, which makes it afresh"
    problemOf failure = describeFileProblem failure.problem
    foundWords = \case
        OtherBytes -> "the file's bytes are not what was restored"
        OtherKind -> "the file's kind (plain or executable) is not what it had"
        Unread failure -> "the file could not be read back (" <> describeFileProblem failure.problem <> ")"
    unmutatedWords failed =
        ( case failed.failure of
            UnmutatedExited code -> "the suite exited " <> showText code <> " with no mutant applied"
            UnmutatedTimedOut ->
                "the suite ran past the unmutated run's own limit of "
                    <> showText unmutatedLimit.unSeconds
                    <> " s with no mutant applied and was ended"
        )
            <> ", so no mutant can be judged: read the log, and fix the suite or the checkout's changed files, which "
            <> "were copied into the worktree; the worktree "
            <> T.pack failed.worktree
            <> " is kept"
