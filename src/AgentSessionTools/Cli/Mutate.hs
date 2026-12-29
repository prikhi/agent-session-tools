{- | The @mutate@ spec: its summary, its help, its exit list, its request
count (none)
and the command's text a stop line prints ('mutateCommand'). The one
choice here: @FILE@, the mutants file, is a positional argument, a path
not empty, refused in the tool's words at the spec's finish step (the
line's end) when missing.
-}
module AgentSessionTools.Cli.Mutate
    ( mutate
    , mutateRequests
    , mutateExitHelp
    , mutateCommand
    ) where

import Data.Bifunctor (first)
import Data.Text (Text)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), leaf, nonEmptyText, pageLine)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Mutate.Types (MutateOptions (..))
import AgentSessionTools.Page.Types (UsePage (..))


-- | The @mutate@ command line so far: @FILE@, once read.
newtype MutateLine = MutateLine {mutantsFile :: Maybe FilePath}


-- | @mutate FILE@.
mutate :: Node
mutate =
    leaf
        Spec
            { name = mutateWord
            , summary = "Prove a test can fail: run the suite under each planned edit"
            , help =
                "Run it after writing a test, to prove the test can fail: each mutant of FILE (a planned edit of "
                    <> "one file: a name, the file, the text to replace, its replacement) is applied in a worktree of "
                    <> "the checkout under the state dir, the suite runs there, and the report says which tests "
                    <> "caught it; each run resets the worktree to HEAD and copies in the checkout's uncommitted "
                    <> "changes (its changed and untracked files; its deleted and renamed-away paths removed), so "
                    <> "the suite runs the checkout as it is on disk, an uncommitted test included; the checkout's "
                    <> "files are never written and nothing runs in the checkout (the worktree is registered in the "
                    <> "repository: git worktree list shows it). Run it through gate launch NAME -- "
                    <> "agent-session-tools mutate FILE, then gate wait NAME --bound SECS, "
                    <> "called again while it exits 4 (NAME a "
                    <> "word of your own; mutate's exit is the gate's EXIT line, and after a stop of the tool by a "
                    <> "signal that line reads 128 plus the signal: 143, 130 or 129 after TERM, INT or HUP, the "
                    <> "next run resetting the worktree; 137 or 131 after KILL or QUIT, which leave the suite's "
                    <> "group running, below), since the suite runs once with no mutant applied (the unmutated "
                    <> "run), then, per mutant, as many times as its repeats key says (once by default), each run "
                    <> "under a time limit of a fixed multiple of the unmutated run's wall time, never under a "
                    <> "floor, and the unmutated run under a limit of its own; the worktree's first build "
                    <> "is cold. SECS's cap and when a wait runs in the background are in "
                    <> pageLine GateAndPsPage "The three rules under a tool timeout" "gate"
                    <> " FILE is a TOML mutants file, a path from the current "
                    <> "directory (the checkout root under gate launch): one or more [[mutant]] tables with six "
                    <> "keys, two optional: name (one safe file-name part of ASCII letters, digits, dash and "
                    <> "underscore, unique across the file), file (a path from the checkout root as git spells it, "
                    <> "a regular file git tracks or lists untracked), from (the text to replace, in the file "
                    <> "exactly once), to (the replacement, different from from; it may be empty, which deletes the "
                    <> "text), arguments (optional: strings "
                    <> "appended to the suite command for this mutant alone, a test filter; none by default) and "
                    <> "repeats (optional: how many times the suite runs under it; one by default); a from or to "
                    <> "holding quotes or backslashes goes in a ''' literal string. Every mutant is checked against "
                    <> "the checkout's files as they are on disk before anything runs, and any failed check refuses "
                    <> "the run whole (exit 3), every refusal printed. The report opens with its verdict, the first "
                    <> "line, which gate log NAME shows when gate wait's last lines do not reach it: FAIL when a "
                    <> "mutant survived, was flaky or was untested; WARN when every mutant was caught (a timed-out "
                    <> "one counts as caught) but a run left a process under the worktree (listed on the mutant's "
                    <> "line, none ended) or a changed path of the checkout was skipped (a link, a directory or a "
                    <> "submodule's path; a path gone since the status read; a removed path with a directory at it "
                    <> "in the worktree; each listed with why): read those lines, end each listed process before "
                    <> "the next run, which refuses (exit 3) while one runs, and know that the suite ran without a "
                    <> "skipped path's change; OK otherwise. When any mutant survived or was flaky, those mutants "
                    <> "are written as a mutants file to mutate/survivors.toml under the gate log dir (the directory "
                    <> "doctor's gate log dir line prints), and agent-session-tools mutate on that path reruns them "
                    <> "alone; survived means the suite exited 0 with the mutant applied (an arguments filter that "
                    <> "selects no test reads survived too), so before the rerun check in the mutant's log that its "
                    <> "test ran, then strengthen the test (survived) or make it deterministic (flaky); an untested "
                    <> "mutant is not in that file: read its log (a build failure: change the mutant; no line "
                    <> "matching failed-test: check the pattern), then run the mutants file again. A stop of the "
                    <> "tool by TERM, INT or HUP (a run under gate launch is stopped by TERM to "
                    <> "the pid gate launch printed: kill PID) ends the suite's process group, and the tool then "
                    <> "dies by that signal, the worktree holding the mutant until the next run's reset; any other "
                    <> "signal (KILL, QUIT) leaves the group running, and the next run refuses (exit 3) naming the "
                    <> "processes it left. "
                    <> "The worktree's first build is cold and later runs incremental; a build directory outside "
                    <> "the worktree (one shared across worktrees) takes the mutant's build and is not reset by the "
                    <> "tool, so give the suite a build directory inside the worktree (a relative path in the "
                    <> "suite's argv). The profile's [mutate] table holds suite (the argv that builds and runs the "
                    <> "suite) and failed-test (a regex in regex-tdfa syntax over one line of the suite's output "
                    <> "naming a failed test, its first group the name, with POSIX classes such as [[:space:]], as "
                    <> "the example profile's value uses them; a regex with no group is refused when the profile is "
                    <> "read), and its [gate] table "
                    <> "the log-dir the logs go under; each line of the report names its log relative to the gate "
                    <> "log dir. The worktree is <state dir>/mutate/worktree, kept between runs for its build tree "
                    <> "and reset at each; remove it with git worktree remove --force on that path. The request "
                    <> "count is the tool's own; the suite's requests are not counted."
            , exits = mutateExitHelp
            , requests = mutateRequests
            , stateFiles =
                "none; the worktree <state dir>/mutate/worktree is kept between runs and reset at each, and each "
                    <> "run, at its start, removes every file under <gate log dir>/mutate/ at any depth but "
                    <> "survivors.toml and the FILE given when it lies there (a link there is removed as an entry, "
                    <> "nothing under its target), so nothing of your own belongs there"
            , start = MutateLine {mutantsFile = Nothing}
            , flags = []
            , arguments = ([fileArgument], Nothing)
            , finish = \_ line -> do
                mutantsFile <- maybe (Left "give FILE, the mutants file") Right line.mutantsFile
                Right $ Mutate MutateOptions {mutantsFile}
            }


-- | @FILE@, through 'parseFile', set into the line. Not required at
-- cmdargs' level, so the line's end names what is missing in the tool's
-- words.
fileArgument :: Arg MutateLine
fileArgument =
    Arg
        { argValue = \raw _ -> (\file -> MutateLine {mutantsFile = Just file}) <$> parseFile raw
        , argType = "FILE"
        , argRequire = False
        }


-- | @FILE@: a path, refused when empty with the words @FILE is the
-- mutants file's path, not an empty name@.
parseFile :: Parse FilePath
parseFile raw = first (const "FILE is the mutants file's path, not an empty name") $ T.unpack <$> nonEmptyText raw


-- | The command's word.
mutateWord :: String
mutateWord = "mutate"


-- | @mutate@ as one text, as the stop lines print a command's name.
mutateCommand :: Text
mutateCommand = T.pack mutateWord


-- | The requests one @mutate@ run makes: none of the tool's own; the
-- suite's are not counted.
mutateRequests :: Int
mutateRequests = 0


-- | @mutate@'s exits beyond 2 and 6 (which every command shares) with
-- what each means here: the one list, which
-- 'AgentSessionTools.Mutate.Types.mutateExit',
-- 'AgentSessionTools.Mutate.Failure.mutateRefusalExit' and
-- 'AgentSessionTools.Mutate.Failure.mutateErrorExit' map a report, a
-- refusal or an error to. Exit 1 is also 'mutateErrorExit''s for an
-- unmutated run that failed; 2 is a mutants file not there or malformed
-- (a name too long for its log's name, or a repeat count below one,
-- among the malformed, since both are the file's parse:
-- 'parseMutantName' and 'parseRepeats' run inside it), or a profile
-- without [mutate] or [gate]; 6 is a mutants file the disk would not
-- read, or a git, worktree, copy, log, suite-start or leftovers failure.
mutateExitHelp :: [(Exit, String)]
mutateExitHelp =
    [ (Done, "the report printed, every mutant caught or timed out, under OK or under WARN")
    ,
        ( SubjectFailed
        , "a mutant survived, was caught in only some of its runs (flaky) or was untested (its suite exited nonzero "
            <> "with no line the failed-test pattern matched: a build failure, or a runner that stopped before its "
            <> "tests), or the unmutated run failed or ran past its own limit"
        )
    ,
        ( Refused
        , "refused before any write: a mutant's from empty, absent from its file or in it more than once, its "
            <> "replacement unchanged, its file not in the checkout's tree (not a regular file git tracks or lists "
            <> "untracked) or not text, a name repeated; or a process under the worktree (another run, or a suite "
            <> "a stopped run left): wait for it or end it, then run again; a mutants file that does not parse "
            <> "exits two, not three: its faults are the file's parse's, never refusals (a name empty, outside "
            <> "ASCII letters, digits, dash and underscore, or too long, the fault's line printing the bound; a "
            <> "repeats below one)"
        )
    ,
        ( ReadBackDiffers
        , "the worktree's file restored after a mutant's run read back differently (its bytes or its kind, plain "
            <> "or executable) or could not be read back, or a file the run removes (a previous run's log, the "
            <> "stale survivors file, a path the checkout deleted or renamed away, removed in the worktree) is "
            <> "still there; the worktree is kept: after a restore that read back otherwise, read the file the "
            <> "stop line names, then run again, which resets the worktree; after a file still there, remove it "
            <> "(the stop's next line), then run again"
        )
    ]
