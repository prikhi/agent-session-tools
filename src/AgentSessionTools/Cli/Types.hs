{- | What the command line says, as types: an 'Invocation' is the shared
options (@--profile@, @--json@) and the 'Command' sum: @doctor@ and
@scan@; @gate launch@ and @run@ each with an options record (the name
and the command), and @gate wait@ with one (the name and the bound);
@gate log@ and @forget@ with the name; @gate status@ and @ps@ with none;
@threads@ with an options record (the pull request's number and which
threads to keep); @checks status@, @classify@ and @rerun@ each with an
options record (the number and the scope; the number and the job, if
named; the number, the job and whether to post); @watch@ with an
options record (the numbers, the window's start if given, and the wait
with its bound and rule when asked); @pr open@, @ready@, @body@,
@files@, @update@ and @finish@ each with an options record (the title,
the body file, the base if given, the readiness and whether to post; the
number and whether to post; the number and where the body comes from;
the number; the numbers and whether to merge and push; the numbers, one
at least, and whether to write);
@transcript usage@ and @turns@ each with an options record (the session;
the session, the time floor if given and how many newest turns if
given); @census scripts@ and @commands@ each with an options record
(the directory, if given; the sessions, where none means every
session); @commit@ with an options record (the message file and the
paths); @mutate@ with an options record (the mutants file); @page@ with
the command's word; @diagram render@ with an options record (the source
and the image's path, if given). 'Parsed' is
the outcome of a parse: run the 'Invocation', or print a text (help or
the version) and stop. The command line error and its exit function are
here too.
-}
module AgentSessionTools.Cli.Types
    ( Invocation (..)
    , Shared (..)
    , Command (..)
    , GateCommandOptions (..)
    , WaitOptions (..)
    , ThreadsOptions (..)
    , ChecksStatusOptions (..)
    , ClassifyOptions (..)
    , RerunOptions (..)
    , WatchOptions (..)
    , OpenOptions (..)
    , ReadyOptions (..)
    , BodyOptions (..)
    , FilesOptions (..)
    , UpdateOptions (..)
    , PullFinishOptions (..)
    , Parsed (..)
    , CommandLineError (..)
    , commandLineErrorExit
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Time (UTCTime)

import AgentSessionTools.Census.Types (CommandsOptions, ScriptsOptions)
import AgentSessionTools.Checks.Types (CheckScope)
import AgentSessionTools.Commit.Types (CommitOptions)
import AgentSessionTools.Diagram.Types (RenderOptions)
import AgentSessionTools.Exit (Exit (UsageError))
import AgentSessionTools.Gate.Types (GateName)
import AgentSessionTools.GitHub.Checks (JobName)
import AgentSessionTools.GitHub.Pull (Title)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Readiness, Seconds)
import AgentSessionTools.GitHub.Write (WriteMode)
import AgentSessionTools.Mutate.Types (MutateOptions)
import AgentSessionTools.Page.Types (CommandWord)
import AgentSessionTools.Process (Argv)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Types (BodySource)
import AgentSessionTools.Threads.Types (ThreadSelection)
import AgentSessionTools.Transcript.Types (TurnsOptions, UsageOptions)
import AgentSessionTools.Watch.Types (WaitMode)


-- | What to run, and the options every command shares.
data Invocation = Invocation
    { shared :: Shared
    -- ^ The shared options as given.
    , command :: Command
    -- ^ The command to run.
    }
    deriving stock (Eq, Show)


-- | The options every command takes.
data Shared = Shared
    { profile :: Maybe ProfileName
    -- ^ @--profile NAME@: this profile, instead of the one matching the
    -- checkout's origin.
    , json :: Bool
    -- ^ @--json@: the report as JSON instead of text.
    }
    deriving stock (Eq, Show)


-- | The commands.
data Command
    = -- | Whether this machine can run the tool here, one line per check.
      Doctor
    | -- | The private-terms scan over the tracked files and the commits
      -- since the merge base, and the scratch-file check over the files
      -- the branch adds against the merge base.
      Scan
    | -- | @gate launch NAME -- CMD ARGS...@: start a gate detached.
      GateLaunch GateCommandOptions
    | -- | @gate run NAME -- CMD ARGS...@: the supervisor @launch@ starts.
      GateRun GateCommandOptions
    | -- | @gate wait NAME [--bound SECS]@: wait on a gate's log.
      GateWait WaitOptions
    | -- | @gate status@: every gate with a record.
      GateStatus
    | -- | @gate log NAME@: a gate's log, whole.
      GateLog GateName
    | -- | @gate forget NAME@: remove a gate's record and log.
      GateForget GateName
    | -- | @ps@: every process whose working directory is at or under the
      -- checkout root, with the TCP ports it listens on.
      Ps
    | -- | @threads N [--unresolved]@: every review thread of a pull
      -- request whole, with the review bodies and the conversation
      -- comments beside them.
      Threads ThreadsOptions
    | -- | @checks status N [--all]@: the head's required checks, and
      -- under @--all@ the optional ones.
      ChecksStatus ChecksStatusOptions
    | -- | @checks classify N [JOB]@: the red jobs classified from their
      -- evidence.
      ChecksClassify ClassifyOptions
    | -- | @checks rerun N JOB [--dry-run]@: one rerun of the job, guarded.
      ChecksRerun RerunOptions
    | -- | @watch [N...] [--since TIME] [--wait [--bound SECS] [--wake
      -- all|decisions]]@: what changed on the watched pull requests, with
      -- a bounded wait.
      Watch WatchOptions
    | -- | @pr open --title T --body FILE [--base B] [--draft] [--dry-run]@:
      -- a pull request opened from the current branch after the
      -- pre-checks, and read back.
      PullOpen OpenOptions
    | -- | @pr ready N [--dry-run]@: one of the logged-in user's draft pull
      -- requests marked ready for review, and read back.
      PullReady ReadyOptions
    | -- | @pr body N (FILE | --current) [--dry-run]@: a pull request's
      -- body replaced from a file after the pre-checks, or read and
      -- saved.
      PullBody BodyOptions
    | -- | @pr files N@: every file a pull request changes.
      PullFiles FilesOptions
    | -- | @pr update [N...]@: the base merged into each pull request's
      -- branch in its worktree and pushed, after what the base gained was
      -- shown.
      PullUpdate UpdateOptions
    | -- | @pr finish N... [--dry-run]@: each merged pull request closed
      -- out in this checkout, the boxes its body names ticked in any
      -- number of issues.
      PullFinish PullFinishOptions
    | -- | @transcript usage SESSION@: a session's tokens and cost per
      -- model, and each subagent's tokens and cost beneath it.
      TranscriptUsage UsageOptions
    | -- | @transcript turns SESSION [--since TIME] [--last N]@: the
      -- user's turns from the three channels (user, queued_command,
      -- enqueue), narrowed by @--since@ and @--last@.
      TranscriptTurns TurnsOptions
    | -- | @census scripts [DIR]@: the script files, and the fenced shell
      -- blocks of Markdown files that a procedure row matches, under
      -- DIR or under the profile's notes root, one row each with the
      -- counts per class and per run dir.
      CensusScripts ScriptsOptions
    | -- | @census commands [SESSION...]@: every Bash command of the
      -- sessions' transcripts matched against the procedure table, one
      -- row per procedure ranked by distinct sessions.
      CensusCommands CommandsOptions
    | -- | @commit --message-file FILE PATH...@: the named paths committed
      -- alone after the pre-checks, and read back.
      CommitPaths CommitOptions
    | -- | @mutate FILE@: the mutants file run against the suite in a
      -- worktree of the checkout, each mutant's verdict reported.
      Mutate MutateOptions
    | -- | @page COMMAND@: the @docs/use/@ page of the command, printed as
      -- the shipped file holds it.
      Page CommandWord
    | -- | @diagram render SRC [-o OUT]@: a Mermaid source rendered with the
      -- profile's init line when it carries no style of its own, and the
      -- image read back.
      DiagramRender RenderOptions
    deriving stock (Eq, Show)


-- | A gate and the command it runs: @NAME -- CMD ARGS...@.
data GateCommandOptions = GateCommandOptions
    { name :: GateName
    -- ^ The gate's name.
    , command :: Argv
    -- ^ The command after @--@, its first word the program.
    }
    deriving stock (Eq, Show)


-- | What @gate wait@ takes.
data WaitOptions = WaitOptions
    { name :: GateName
    -- ^ The gate's name.
    , bound :: Maybe Seconds
    -- ^ @--bound SECS@, instead of the profile's @bound-seconds@.
    }
    deriving stock (Eq, Show)


-- | What @threads@ takes.
data ThreadsOptions = ThreadsOptions
    { number :: PullNumber
    -- ^ @N@, the pull request's number.
    , selection :: ThreadSelection
    -- ^ Which review threads the report keeps.
    }
    deriving stock (Eq, Show)


-- | What @checks status@ takes.
data ChecksStatusOptions = ChecksStatusOptions
    { number :: PullNumber
    -- ^ @N@, the pull request's number.
    , scope :: CheckScope
    -- ^ The required checks alone, or every check under @--all@.
    }
    deriving stock (Eq, Show)


-- | What @checks classify@ takes.
data ClassifyOptions = ClassifyOptions
    { number :: PullNumber
    -- ^ @N@, the pull request's number.
    , job :: Maybe JobName
    -- ^ @JOB@, the one job to classify; every red required job when
    -- none is named.
    }
    deriving stock (Eq, Show)


-- | What @checks rerun@ takes.
data RerunOptions = RerunOptions
    { number :: PullNumber
    -- ^ @N@, the pull request's number.
    , job :: JobName
    -- ^ @JOB@, the job to rerun.
    , mode :: WriteMode
    -- ^ Post the rerun, or print it under @--dry-run@.
    }
    deriving stock (Eq, Show)


-- | What @watch@ takes.
data WatchOptions = WatchOptions
    { numbers :: [PullNumber]
    -- ^ @N...@, the pull requests to watch; none for the logged-in
    -- user's open pull requests.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@, a window start earlier than each last poll's.
    , mode :: WaitMode
    -- ^ One poll, or a wait with its bound and rule under @--wait@.
    }
    deriving stock (Eq, Show)


-- | What @pr open@ takes.
data OpenOptions = OpenOptions
    { title :: Title
    -- ^ @--title T@, parsed.
    , bodyFile :: FilePath
    -- ^ @--body FILE@.
    , base :: Maybe Branch
    -- ^ @--base B@; the profile's default base when not given.
    , readiness :: Readiness
    -- ^ A draft under @--draft@, else ready.
    , mode :: WriteMode
    -- ^ Post the pull request, or report its request under @--dry-run@.
    }
    deriving stock (Eq, Show)


-- | What @pr ready@ takes.
data ReadyOptions = ReadyOptions
    { number :: PullNumber
    -- ^ @N@, the pull request's number.
    , mode :: WriteMode
    -- ^ Post the mutation, or report it under @--dry-run@.
    }
    deriving stock (Eq, Show)


-- | What @pr body@ takes.
data BodyOptions = BodyOptions
    { number :: PullNumber
    -- ^ @N@, the pull request's number.
    , source :: BodySource
    -- ^ @FILE@ with whether to post, or @--current@.
    }
    deriving stock (Eq, Show)


-- | What @pr files@ takes: @N@, the pull request's number.
newtype FilesOptions = FilesOptions {number :: PullNumber}
    deriving stock (Eq, Show)


-- | What @pr update@ takes: @N...@ and @--dry-run@.
data UpdateOptions = UpdateOptions
    { numbers :: [PullNumber]
    -- ^ The pull requests named; none for the logged-in user's open ones.
    , mode :: WriteMode
    -- ^ Merge and push, or report the merges and pushes under @--dry-run@.
    }
    deriving stock (Eq, Show)


-- | What @pr finish@ takes: @N...@ and @--dry-run@.
data PullFinishOptions = PullFinishOptions
    { numbers :: NonEmpty PullNumber
    -- ^ The pull requests named, one at least.
    , mode :: WriteMode
    -- ^ Write, or report the plan and the requests under @--dry-run@.
    }
    deriving stock (Eq, Show)


-- | The outcome of parsing: run, or print help or the version and stop.
data Parsed
    = -- | Run this.
      Run Invocation
    | -- | Print this text and stop: help, or the version.
      ShowText String
    deriving stock (Eq, Show)


-- | A command line that does not parse: the command's words so far, and
-- the problem, which names the flag or argument at fault.
data CommandLineError = CommandLineError
    { commandWords :: [String]
    -- ^ The command's words read before the problem.
    , problem :: String
    -- ^ What is wrong, naming the flag or argument.
    }
    deriving stock (Eq, Show)


-- | A command line that does not parse is a usage error: nothing ran.
commandLineErrorExit :: CommandLineError -> Exit
commandLineErrorExit _ = UsageError
