{- | In-memory interpreters for the local effects, and the 'World' every
fake answers from: a local disk (its files, which of them carry the
execute bit, its links, its empty directories and its paths of another
kind, with the paths whose read and whose kind read it refuses, apart),
the programs the fake
machine has with their scripted replies, one checkout the fake git
knows, what the fake GitHub holds, and a clock that never waits. The
fake disk resolves a link among a path's directories as the real disk
does ('throughLinks'), and a read or a listing follows a link at the
path's end ('followed'), so a program that follows a link reads what
the link's target holds. The world lives in a state
effect, so what a program writes it can read back, and every GitHub call
and every program run is logged as a typed 'FakeCall', as are the fake
git's writes (the stage and the commit, which change nothing its reads
answer; the fetch, the merge and the push of an update, which move the
remote-tracking refs, a worktree's head and the remote's branch, so
the reads after them see the move; the three writes of a worktree of
the tool's own: an add joins a linked worktree at the path, takes a
registered path with nothing on the disk under it again, as git's
forced add does, and refuses a non-empty path, a reset moves the
worktree's head and drops its tracked rows, a clean drops its untracked
rows and their files from the disk, each acting on the main checkout
where the path is no linked worktree, as git's would). A
detached start and a logged run append what their scripts say to the
log they were given, as the real children would; a bounded run answers
the next of its argv's scripted replies, the last repeating, appends
the reply's output to its log and leaves on the disk what the reply
says a child left. The rule 'readOnce': a read of a path answers the
bytes it scripts for that path before the disk's, each once, and wins
over a refusal; its use: a restore's read-back that differs. The
GitHub fakes themselves are "AgentSessionTools.GitHub.Fake", inside the
GitHub fence.
-}
module AgentSessionTools.Fake
    ( World (..)
    , emptyWorld
    , FakeCheckout (..)
    , fakeCheckout
    , exitedWith
    , DetachedReply (..)
    , Landing (..)
    , LoggedReply (..)
    , BoundedReply (..)
    , boundedReply
    , RerunReply (..)
    , FakeCall (..)
    , CommittedOnlyData (..)
    , GotActivityData (..)
    , ListedWorkflowRunsData (..)
    , ListedOpenPullsFromHeadData (..)
    , GitWriteAtData (..)
    , FakeWorktree (..)
    , FakeCommit (..)
    , MergeReply (..)
    , DeclinesData (..)
    , CommitPair (..)
    , isGitHubCall
    , FakeState
    , runFake
    , answer
    , runFilesFake
    , runProcessFake
    , runGitFake
    , runGitPushFake
    , runGitWorktreeFake
    , runClockFake
    , runClockFakeStepping
    , runLogCollect
    , groupTimeout
    ) where

import Control.Monad (unless, when)
import Data.Bifunctor (bimap, first)
import Data.ByteString (ByteString)
import Data.List (find, isPrefixOf, isSuffixOf, nub, sort, sortOn, stripPrefix)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe, isNothing, mapMaybe)
import Data.Ord (Down (..))
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime, addUTCTime)
import Effectful (Eff, (:>))
import Effectful.Dispatch.Dynamic (interpret, interpret_, localSeqUnlift, reinterpret_)
import Effectful.State.Static.Local (State, get, gets, modify, runState)
import System.FilePath (joinPath, normalise, splitDirectories, takeDirectory, (</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Clock (Clock (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files (..), PathKind (..))
import AgentSessionTools.Git
    ( AddedLine (..)
    , BaseRef
    , Commit (..)
    , Git (..)
    , GitDeclinedData (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , GitWriteExit (..)
    , Hunk
    , InProgress (..)
    , RangeCommit (..)
    , RemoteStanding (..)
    , StatusLetter (Ignored, Unmerged, Untracked)
    , StatusRow (..)
    , TrackedFile
    , Worktree (..)
    )
import AgentSessionTools.Git.Push (GitPush (..), PushAnswer (..), PushDeclinedData (..))
import AgentSessionTools.Git.Worktree
    ( GitWorktree (..)
    , GitWorktreeFailure (..)
    , PullFetchRefs (..)
    , Revision (..)
    , WorktreeExitedData (..)
    , WorktreeList (..)
    , WorktreeLock (..)
    , WorktreeRead (..)
    )
import AgentSessionTools.GitHub.Activity (PullActivity, PullBranches)
import AgentSessionTools.GitHub.Checks (JobId, RunId, WorkflowId)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Issue (Issue, IssueNumber)
import AgentSessionTools.GitHub.Pull (PullFile, PullRequest, PullSummary, PullWithMerge)
import AgentSessionTools.GitHub.Runs (Job, JobLog, WorkflowRun)
import AgentSessionTools.GitHub.Types
    ( Branch (..)
    , Login
    , NodeId
    , PullNumber
    , Readiness (..)
    , Repository
    , Sha (..)
    , ghostLogin
    , parseNonZeroExit
    )
import AgentSessionTools.Log (Log (..), LogEvent)
import AgentSessionTools.Process
    ( Argv (..)
    , BoundedOutcome (..)
    , BoundedRun (..)
    , Finished (..)
    , Logged (..)
    , LoggedRun (..)
    , Pid (..)
    , Process (..)
    , ProcessFailure (..)
    , ProcessIdentity (..)
    , ProgramExit (..)
    , StartTicks (..)
    )
import AgentSessionTools.Pull.Update.Types (MergeLeft (..))


-- | What the fake GitHub, the fake disk, the fake programs and the fake
-- git hold.
data World = World
    { pulls :: Map Repository [PullRequest]
    -- ^ The pull requests the fake GitHub holds, per repository.
    , mine :: Map Repository [PullSummary]
    -- ^ What the search answers for the logged-in user's open pull
    -- requests.
    , pullFiles :: Map (Repository, PullNumber) [PullFile]
    -- ^ The files per pull request.
    , activity :: Map (Repository, PullNumber) PullActivity
    -- ^ What the activity query answers per pull request, held whole: the
    -- fake cuts the comments at the window as the real interpreter does,
    -- answers the timeline as held, since GitHub applies that window,
    -- answers the conversation read from the same comments, reviews and
    -- threads, and the checks read from the same facts and checks.
    , activityReads :: Map (Repository, PullNumber) [PullActivity]
    -- ^ What the successive activity reads of a pull request answer, in
    -- order, each read that answers consuming one (a failed read leaves
    -- it for the next) and the last repeating: a pull request whose
    -- activity changes between two polls of one run. The conversation
    -- and checks reads answer from the same next entry and consume
    -- none. A pull request not here, or whose list is empty, answers
    -- from 'activity'.
    , pullBranches :: Map (Repository, PullNumber) PullBranches
    -- ^ What the branches read answers per pull request: its state, its
    -- head, where the head is, its base and its merge state.
    , jobs :: Map (Repository, JobId) Job
    -- ^ The workflow jobs the fake GitHub holds, by id.
    , jobLogs :: Map (Repository, JobId) JobLog
    -- ^ The logs of the held jobs; a job held with no log here is one no
    -- machine took, whose log read answers nothing.
    , runs :: Map (Repository, RunId) WorkflowRun
    -- ^ The workflow runs the fake GitHub holds, by id; a rerun raises
    -- the attempt of the job's run here.
    , runJobs :: Map (Repository, RunId) [Job]
    -- ^ Each held run's jobs of its latest attempt.
    , workflowRuns :: Map (Repository, WorkflowId, Branch) [WorkflowRun]
    -- ^ Each workflow's completed runs on a branch, newest first.
    , rerunReply :: RerunReply
    -- ^ What the fake does to the held run once a rerun is posted.
    , viewer :: Login
    -- ^ The login the fake GitHub's token belongs to: the author of a
    -- pull request the fake opens; the ghost login until a test names
    -- one.
    , pullReads :: Map (Repository, PullNumber) [PullRequest]
    -- ^ What the successive reads of a pull request answer, in order,
    -- each read that answers consuming one (a failed read leaves it for
    -- the next) and the last repeating: a pull request read back after a
    -- write as something other than what was written.
    -- A pull request not here, or whose list is empty, answers from
    -- 'pulls'.
    , readyAnswer :: Readiness
    -- ^ What the mark-ready mutation reports after: 'Ready', as
    -- GitHub's payload does; 'Draft' for a payload that still shows a
    -- draft.
    , disk :: Map FilePath ByteString
    -- ^ The local disk's files, by path.
    , executables :: [FilePath]
    -- ^ The disk's files that carry the execute bit; a file of 'disk'
    -- not here is a regular file.
    , links :: Map FilePath FilePath
    -- ^ The local disk's symbolic links, by path, with their targets.
    , directories :: [FilePath]
    -- ^ Directories the disk holds with nothing under them, so a
    -- listing answers an empty list where a directory that is not there
    -- answers Missing, as the real disk does.
    , otherPaths :: [FilePath]
    -- ^ Paths of another kind (a socket, a named pipe, a device): a
    -- kind read answers 'OtherPath', and nothing else of the disk
    -- answers for them.
    , pending :: Maybe Landing
    -- ^ What the detached child started last will write, once the reads
    -- of its path are counted down: the fake's stand-in for a supervisor
    -- that writes its record while @launch@ polls.
    , writeRefused :: FilePath -> Maybe FileProblem
    -- ^ A path the disk refuses to write or append to, with why.
    , readOnce :: Map FilePath [ByteString]
    -- ^ What the successive reads of a path answer before the disk
    -- does, in order, each read consuming one; once spent, the disk
    -- answers: a file that reads back otherwise than it was written.
    , readRefused :: FilePath -> Maybe FileProblem
    -- ^ A path the disk refuses to read, list or follow, with why; it
    -- wins over a file or a link held at the path. A Missing refusal
    -- models a file gone between its kind read and its read: the kind
    -- read answers from the entry, the read answers Missing.
    , kindRefused :: FilePath -> Maybe FileProblem
    -- ^ A path whose kind read the disk refuses, with why: the real
    -- stat is refused for a path under a directory the account may not
    -- search (its execute bit unset for the account), while a file the
    -- account may not read still answers its kind; so a refusal here is
    -- apart from 'readRefused'. No parity case makes such a directory:
    -- the suite may run as root, whom no mode refuses; the rule was read
    -- off the real disk by hand (a mode-000 file answers its kind, a
    -- path under a mode-600 directory is refused).
    , canonicalRefused :: FilePath -> Maybe FileProblem
    -- ^ A path the disk refuses to resolve to its canonical path, with
    -- why.
    , removeRefused :: FilePath -> Bool
    -- ^ A path the disk refuses to remove: the file stays, and the
    -- removal reports no failure. The real 'removeFile' reports none
    -- either, since it ignores a failure.
    , writes :: [FilePath]
    -- ^ Every path a write of the 'Files' effect touched (a write, an
    -- append, a copy's target, a removal), newest first: the receipt
    -- that nothing under a root was written through 'Files'. The fake
    -- git's clean and a bounded run's log appends and leavings change
    -- the fake disk and are not here, so a case reads the disk's end
    -- state for them. A refused write touched nothing and is not here.
    , programs :: Map Argv (Either ProcessFailure Finished)
    -- ^ What the machine's programs answer, by argv; an argv not here is
    -- a missing program.
    , loggedRuns :: Map Argv LoggedReply
    -- ^ What a logged run of each argv does; an argv not here is a
    -- missing program.
    , boundedRuns :: Map Argv [BoundedReply]
    -- ^ What the successive bounded runs of each argv do, in order,
    -- each run consuming one and the last repeating; an argv not here,
    -- or with no reply, is a missing program.
    , detached :: Either ProcessFailure DetachedReply
    -- ^ What a detached start answers, whatever the argv.
    , checkout :: Maybe FakeCheckout
    -- ^ The one checkout the fake git knows; a directory outside it is no
    -- checkout.
    , blockedBy :: Maybe ApiFailure
    -- ^ Every call the GitHub fakes answer fails so (the fake git's
    -- fetch and push have their own answers, 'fetchRefused' and
    -- 'pushAnswers').
    , failOn :: FakeCall -> Maybe ApiFailure
    -- ^ One kind of call the GitHub fakes answer failing while the rest
    -- answer.
    , callFailures :: [Maybe ApiFailure]
    -- ^ What the successive calls the GitHub fakes answer do, in order,
    -- each call taking one: 'Nothing' answers as the rest of the world
    -- says, a failure fails the call; once the list is spent every call
    -- answers as the rest of the world says.
    , pullsWithMerge :: Map (Repository, PullNumber) PullWithMerge
    -- ^ What the read of a pull request for its merge answers (for a
    -- close-out, what @pr finish@ does for a merged pull request); a pull
    -- request not here is 'NotFound'.
    , issues :: Map (Repository, IssueNumber) Issue
    -- ^ The issues the fake GitHub holds; a replaced body lands here.
    , issueReads :: Map (Repository, IssueNumber) [Issue]
    -- ^ What the successive reads of an issue answer, in order, each read
    -- that answers consuming one and the last repeating: an issue read
    -- back after its write as something other than what was written. An
    -- issue not here, or whose list is empty, answers from 'issues'.
    }


-- | No pull requests, an empty disk, no programs, no checkout; a
-- detached start answers pid 4242 at ticks 1 and writes nothing.
emptyWorld :: World
emptyWorld =
    World
        { pulls = Map.empty
        , mine = Map.empty
        , pullFiles = Map.empty
        , activity = Map.empty
        , activityReads = Map.empty
        , pullBranches = Map.empty
        , jobs = Map.empty
        , jobLogs = Map.empty
        , runs = Map.empty
        , runJobs = Map.empty
        , workflowRuns = Map.empty
        , rerunReply = RaisesAttempt
        , viewer = ghostLogin
        , pullReads = Map.empty
        , readyAnswer = Ready
        , disk = Map.empty
        , executables = []
        , links = Map.empty
        , directories = []
        , otherPaths = []
        , pending = Nothing
        , writeRefused = const Nothing
        , readOnce = Map.empty
        , readRefused = const Nothing
        , kindRefused = const Nothing
        , canonicalRefused = const Nothing
        , removeRefused = const False
        , writes = []
        , programs = Map.empty
        , loggedRuns = Map.empty
        , boundedRuns = Map.empty
        , detached =
            Right
                DetachedReply
                    { identity = ProcessIdentity {pid = Pid 4242, startTicks = StartTicks 1}
                    , output = ""
                    , lands = Nothing
                    }
        , checkout = Nothing
        , blockedBy = Nothing
        , failOn = const Nothing
        , callFailures = []
        , pullsWithMerge = Map.empty
        , issues = Map.empty
        , issueReads = Map.empty
        }


-- | What the fake git answers about its one checkout.
data FakeCheckout = FakeCheckout
    { root :: FilePath
    -- ^ The checkout root.
    , origin :: Text
    -- ^ The origin URL as the checkout spells it.
    , headSha :: Sha
    -- ^ The commit @HEAD@ is at.
    , currentBranch :: Maybe Branch
    -- ^ The branch @HEAD@ is on; 'Nothing' for a detached @HEAD@, which
    -- is what 'fakeCheckout' makes until a test sets a branch.
    , remoteBranches :: Map Branch Sha
    -- ^ The remote-tracking refs @origin/<branch>@ and what they point at.
    , status :: [StatusRow]
    -- ^ The rows of @git status@.
    , tracked :: [TrackedFile]
    -- ^ Every entry git tracks.
    , bases :: Map BaseRef Sha
    -- ^ The merge base per base ref; a ref not here does not exist.
    , history :: [Commit]
    -- ^ Every commit @HEAD@ reaches, newest first.
    , added :: [AddedLine]
    -- ^ The lines the commits of the history added, newest commit first.
    , addedFiles :: Map (Maybe Sha) [FilePath]
    -- ^ The files @HEAD@ adds against each base asked about ('Nothing':
    -- no base, every file of @HEAD@). A base not here fails the read, so
    -- a test sees both which base the read asked about and whether it
    -- was made; real git with no base lists the tree and does not fail.
    , statusReads :: NonEmpty [StatusRow]
    -- ^ What the successive reads of the status with each untracked file
    -- listed answer, in order, each read consuming one and the last
    -- repeating: the rows before a commit, then after it. That read
    -- answers from here alone, never from 'status'.
    , inProgress :: Maybe InProgress
    -- ^ The operation in progress that blocks a commit of chosen paths.
    , pathsByCommit :: Map Sha [FilePath]
    -- ^ The paths each commit changes, as the read-back reads them; a
    -- commit not here fails the read.
    , messagesByCommit :: Map Sha Text
    -- ^ Each commit's message, as the read-back reads it; a commit not
    -- here fails the read.
    , stageAnswer :: Either ProcessFailure GitWriteExit
    -- ^ What the stage answers: git that could not run, or its answer.
    , commitAnswer :: Either ProcessFailure GitWriteExit
    -- ^ What the commit answers: git that could not run, or its answer;
    -- the fake moves no ref, so a test sets 'headSha' to the commit it
    -- reads back.
    , workTreeAsHead :: [FilePath]
    -- ^ The named paths a row names whose work tree equals @HEAD@ (a
    -- change put back, a submodule dirty inside alone): the read of the
    -- paths that differ from @HEAD@ leaves them out.
    , statusAnswered :: [StatusRow]
    -- ^ The rows the last status read with each untracked file listed
    -- answered. The fake keeps them itself; no case scripts them. The read
    -- of the paths that differ from @HEAD@ answers from them, as git's
    -- answers from the index and @HEAD@ that those rows show.
    , worktrees :: [FakeWorktree]
    -- ^ The linked worktrees, after the main one (the checkout itself,
    -- at its root with its head, branch, status and operation in
    -- progress). A directory at or under one is answered from it by the
    -- reads of @HEAD@, the status and the operation in progress, and the
    -- merges and the pushes run there move it.
    , graph :: Map Sha FakeCommit
    -- ^ The commits the update's reads walk, by id: the ancestry, the
    -- merge bases and the ranges are computed over their parents.
    , upstream :: Map Branch Sha
    -- ^ The remote's own branches, which a fetch copies into
    -- 'remoteBranches' and a push moves.
    , fetchRefused :: Maybe Text
    -- ^ git's line when the fetch is refused; 'Nothing' takes it.
    , namesBetween :: Map CommitPair [FilePath]
    -- ^ The paths a diff from one commit to another changes; a pair not
    -- here fails the read.
    , hunksBetween :: Map CommitPair [Hunk]
    -- ^ The hunks of a diff from one commit to another; a pair not here
    -- fails the read.
    , blobs :: Map (Sha, FilePath) Text
    -- ^ A file's text at a commit; one not here fails the read.
    , mergeReplies :: Map Branch MergeReply
    -- ^ What a merge of @origin/\<branch\>@ that is no fast-forward does;
    -- a branch not here is declined with exit 128.
    , pushAnswers :: Map Branch PushAnswer
    -- ^ What a push of the branch answers; a branch not here is taken.
    , localBranches :: Map Branch Sha
    -- ^ The local branches and their tips, which the close-out's reads
    -- of a local branch answer from and its writes move.
    , lockedWorktrees :: [FilePath]
    -- ^ The linked worktrees that are locked.
    , gitlinksIn :: Map FilePath [FilePath]
    -- ^ The gitlinks of a worktree's index, by its root; a checked-out
    -- one has a @.git@ entry on the fake disk under its path.
    , remoteObjects :: Map Sha FakeCommit
    -- ^ The commits the remote holds that the clone lacks (a pull ref's
    -- head among them), which the close-out's fetch brings into 'graph'.
    }


-- | A linked worktree the fake git knows.
data FakeWorktree = FakeWorktree
    { path :: FilePath
    -- ^ Its root.
    , branch :: Maybe Branch
    -- ^ The branch checked out there.
    , head :: Sha
    -- ^ Its @HEAD@.
    , rows :: [StatusRow]
    -- ^ Its status rows.
    , busy :: Maybe InProgress
    -- ^ The operation in progress there.
    }


-- | A commit of the fake's graph.
data FakeCommit = FakeCommit
    { parents :: [Sha]
    -- ^ Its parents, the first parent first.
    , subject :: Text
    -- ^ Its subject.
    }


-- | What a merge that is no fast-forward does.
data MergeReply
    = -- | git takes it, making this merge commit, whose parents are @HEAD@
      -- and the merged tip.
      MergeMakes Sha
    | -- | git stops on conflicts in these paths: each an unmerged row, a
      -- merge in progress, exit 1.
      MergeConflicts [FilePath]
    | -- | git declines it with this answer, leaving a merge in progress
      -- or none.
      MergeDeclines DeclinesData


-- | A merge git declines: its answer and whether it leaves the merge in
-- progress.
data DeclinesData = DeclinesData
    { output :: GitDeclinedData
    -- ^ git's exit and output.
    , left :: MergeLeft
    -- ^ Whether @MERGE_HEAD@ is left.
    }


-- | The two commits a diff runs between.
data CommitPair = CommitPair
    { from :: Sha
    -- ^ The commit the diff starts from.
    , to :: Sha
    -- ^ The commit it ends at.
    }
    deriving stock (Eq, Ord, Show)


-- | A checkout at the root with the origin and a head, nothing else.
fakeCheckout :: FilePath -> Text -> Sha -> FakeCheckout
fakeCheckout root origin headSha =
    FakeCheckout
        { root
        , origin
        , headSha
        , currentBranch = Nothing
        , remoteBranches = Map.empty
        , status = []
        , tracked = []
        , bases = Map.empty
        , history = []
        , added = []
        , addedFiles = Map.empty
        , statusReads = [] :| []
        , inProgress = Nothing
        , pathsByCommit = Map.empty
        , messagesByCommit = Map.empty
        , stageAnswer = Right WriteTaken
        , commitAnswer = Right WriteTaken
        , workTreeAsHead = []
        , statusAnswered = []
        , worktrees = []
        , graph = Map.empty
        , upstream = Map.empty
        , fetchRefused = Nothing
        , namesBetween = Map.empty
        , hunksBetween = Map.empty
        , blobs = Map.empty
        , mergeReplies = Map.empty
        , pushAnswers = Map.empty
        , localBranches = Map.empty
        , lockedWorktrees = []
        , gitlinksIn = Map.empty
        , remoteObjects = Map.empty
        }


-- | A scripted reply: the program exited with the code and wrote these
-- to stdout and stderr.
exitedWith :: Int -> ByteString -> ByteString -> Either ProcessFailure Finished
exitedWith code stdout stderr =
    Right Finished {exit = maybe ExitedZero ExitedNonZero $ parseNonZeroExit code, stdout, stderr}


-- | What a detached start answers: the child's identity, what the
-- child appends to its log at once, and the file it writes later.
data DetachedReply = DetachedReply
    { identity :: ProcessIdentity
    -- ^ The child's identity.
    , output :: ByteString
    -- ^ What the child appends to the log before the start returns.
    , lands :: Maybe Landing
    -- ^ A file the child writes while the starter polls for it; 'Nothing'
    -- for a child that writes none.
    }


-- | A file a detached child writes some reads after its start: the
-- record a supervisor lands while @launch@ polls.
data Landing = Landing
    { afterReads :: Int
    -- ^ Which read of the path finds the file, counted from 1 (only a
    -- 'ReadBytes' of the path counts; a 'PathExists' or a 'PathKind' of it
    -- does not): with @n@, the first @n - 1@ reads miss, and the @n@th and
    -- every read after it find the file.
    , path :: FilePath
    -- ^ The file's path.
    , bytes :: ByteString
    -- ^ The file's content.
    }


-- | What a logged run does: the identity its callback gets, what the
-- child appends to the log, and how it exits.
data LoggedReply = LoggedReply
    { identity :: ProcessIdentity
    -- ^ The child's identity, handed to the callback.
    , output :: ByteString
    -- ^ What the child appends to the log, after the callback ran.
    , exit :: ProgramExit
    -- ^ How the child exits.
    }


-- | What one bounded run does: what the child appends to the log, how
-- the run ends, and the files and links the child leaves on the disk
-- when it ends (a grandchild's process-table entries, say).
data BoundedReply = BoundedReply
    { output :: ByteString
    -- ^ What the child appends to the log.
    , outcome :: BoundedOutcome
    -- ^ How the run ends: exited, or killed at the limit.
    , leaves :: Map FilePath ByteString
    -- ^ The files the child leaves on the disk, over what was there.
    , leavesLinks :: Map FilePath FilePath
    -- ^ The links the child leaves on the disk.
    }


-- | A bounded run that appends the output and ends so, leaving nothing.
boundedReply :: ByteString -> BoundedOutcome -> BoundedReply
boundedReply output outcome = BoundedReply {output, outcome, leaves = Map.empty, leavesLinks = Map.empty}


-- | What the fake GitHub does to the job's run once a rerun is posted.
data RerunReply
    = -- | The run's attempt rises by one, as GitHub's does, so a poll
      -- after the post sees it move.
      RaisesAttempt
    | -- | The run stays as it was: a rerun whose read-back never moves.
      HoldsAttempt
    | -- | The run is gone from the fake, so a poll's read fails
      -- 'AgentSessionTools.GitHub.Failure.NotFound': a read that fails
      -- after the post, which GitHub never does.
      LosesRun
    deriving stock (Eq, Show)


-- | Which GitHub operation, program or git write the code under test
-- asked for, in order.
data FakeCall
    = -- | One pull request read.
      GotPull PullNumber
    | -- | The logged-in user's open pull requests listed.
      ListedMyOpenPulls
    | -- | A pull request's files read.
      GotFiles PullNumber
    | -- | The open pull requests from a head into a base listed.
      ListedOpenPullsFromHead ListedOpenPullsFromHeadData
    | -- | A pull request opened from the head branch.
      PostedPull Branch
    | -- | A draft marked ready, by its node id.
      PostedReady NodeId
    | -- | A pull request's body replaced.
      ReplacedBody PullNumber
    | -- | The activity read, with the window's start.
      GotActivity GotActivityData
    | -- | The conversation read.
      GotConversation PullNumber
    | -- | The head checks read.
      GotChecks PullNumber
    | -- | One job read.
      GotJob JobId
    | -- | A job's log read.
      GotJobLog JobId
    | -- | One run read.
      GotRun RunId
    | -- | A run's jobs listed.
      ListedRunJobs RunId
    | -- | A workflow's runs on a branch listed.
      ListedWorkflowRuns ListedWorkflowRunsData
    | -- | A job's rerun posted.
      PostedRerun JobId
    | -- | A program run to its end.
      RanProgram Argv
    | -- | A program started detached, with its log file.
      StartedDetached Argv FilePath
    | -- | A program run to its end with its output in the log file.
      RanLogged Argv FilePath
    | -- | A program run as a process group under a limit: the whole run,
      -- its argv, its directory, its log file and its limit.
      RanBounded BoundedRun
    | -- | A detached worktree added at the path.
      AddedWorktree FilePath
    | -- | The worktree at the path reset to a commit.
      ResetWorktree FilePath
    | -- | The worktree at the path cleaned of untracked files.
      CleanedWorktree FilePath
    | -- | Paths staged in the checkout.
      StagedPaths (NonEmpty FilePath)
    | -- | The named paths committed alone, with the message file.
      CommittedOnly CommittedOnlyData
    | -- | One pull request's branches read.
      GotBranches PullNumber
    | -- | The named branches fetched from @origin@.
      FetchedBranches (NonEmpty Branch)
    | -- | @origin/\<branch\>@ merged in a worktree.
      MergedRemote GitWriteAtData
    | -- | A branch pushed from a worktree.
      PushedBranch GitWriteAtData
    | -- | One pull request read for its merge.
      GotPullWithMerge PullNumber
    | -- | One issue read.
      GotIssue IssueNumber
    | -- | An issue's body replaced.
      ReplacedIssueBody IssueNumber
    | -- | The close-out's pruning fetch.
      FetchedPullRefs (NonEmpty PullFetchRefs)
    | -- | A linked worktree removed, by its path.
      RemovedWorktree FilePath
    | -- | A worktree switched to a local branch.
      SwitchedBranch GitWriteAtData
    | -- | A worktree switched to a new local branch at its remote-tracking
      -- branch.
      SwitchedNewBranch GitWriteAtData
    | -- | A local branch deleted.
      DeletedBranch Branch
    | -- | A branch fast-forwarded in a worktree.
      FastForwarded GitWriteAtData
    | -- | A branch's ref moved while it still pointed at the old tip.
      MovedBranchRef Branch
    deriving stock (Eq, Show)


-- | A git write asked for in a directory (a merge, a push, a switch, a
-- fast-forward): where, and on which branch.
data GitWriteAtData = GitWriteAtData
    { worktree :: FilePath
    -- ^ The directory git ran in.
    , branch :: Branch
    -- ^ The branch the write names.
    }
    deriving stock (Eq, Show)


-- | A commit of the named paths asked for.
data CommittedOnlyData = CommittedOnlyData
    { messageFile :: FilePath
    -- ^ The message file the commit was given.
    , paths :: NonEmpty FilePath
    -- ^ The paths, from the checkout root.
    }
    deriving stock (Eq, Show)


-- | The activity read asked for.
data GotActivityData = GotActivityData
    { pull :: PullNumber
    -- ^ The pull request read.
    , since :: UTCTime
    -- ^ The window's start.
    }
    deriving stock (Eq, Show)


-- | The listing of a workflow's runs asked for.
data ListedWorkflowRunsData = ListedWorkflowRunsData
    { workflowId :: WorkflowId
    -- ^ The workflow.
    , branch :: Branch
    -- ^ The branch its runs were asked on.
    }
    deriving stock (Eq, Show)


-- | The listing of the open pull requests from a head into a base asked
-- for.
data ListedOpenPullsFromHeadData = ListedOpenPullsFromHeadData
    { headBranch :: Branch
    -- ^ The head branch.
    , base :: Branch
    -- ^ The base branch.
    }
    deriving stock (Eq, Show)


-- | Whether the call went to GitHub, which the request-count tests
-- count; a program run is local.
isGitHubCall :: FakeCall -> Bool
isGitHubCall = \case
    GotPull _ -> True
    ListedMyOpenPulls -> True
    GotFiles _ -> True
    ListedOpenPullsFromHead _ -> True
    PostedPull _ -> True
    PostedReady _ -> True
    ReplacedBody _ -> True
    GotActivity _ -> True
    GotConversation _ -> True
    GotChecks _ -> True
    GotJob _ -> True
    GotJobLog _ -> True
    GotRun _ -> True
    ListedRunJobs _ -> True
    ListedWorkflowRuns _ -> True
    PostedRerun _ -> True
    RanProgram _ -> False
    StartedDetached _ _ -> False
    RanLogged _ _ -> False
    RanBounded _ -> False
    AddedWorktree _ -> False
    ResetWorktree _ -> False
    CleanedWorktree _ -> False
    StagedPaths _ -> False
    CommittedOnly _ -> False
    GotBranches _ -> True
    -- The fetch and the push ask GitHub through git.
    FetchedBranches _ -> True
    MergedRemote _ -> False
    PushedBranch _ -> True
    GotPullWithMerge _ -> True
    GotIssue _ -> True
    ReplacedIssueBody _ -> True
    -- The close-out's fetch asks GitHub through git.
    FetchedPullRefs _ -> True
    RemovedWorktree _ -> False
    SwitchedBranch _ -> False
    SwitchedNewBranch _ -> False
    DeletedBranch _ -> False
    FastForwarded _ -> False
    MovedBranchRef _ -> False


-- | The state every fake shares: the world and the calls so far (newest
-- first).
type FakeState es = (State World :> es, State [FakeCall] :> es)


-- | Run fakes over a world; returns the result, the world as the program
-- left it, and the calls in order.
runFake :: World -> Eff (State World : State [FakeCall] : es) a -> Eff es (a, World, [FakeCall])
runFake world program = do
    ((result, world'), calls) <- runState [] $ runState world program
    pure (result, world', reverse calls)


-- | Log the call and take its entry of 'callFailures', then answer from
-- the world unless it is blocked, that entry fails it, or that call
-- fails.
answer :: (FakeState es) => FakeCall -> (World -> Either ApiFailure a) -> Eff es (Either ApiFailure a)
answer call reply = do
    modify (call :)
    world :: World <- get
    let (scripted, rest) = case world.callFailures of
            next : later -> (next, later)
            [] -> (Nothing, [])
    modify $ \held -> held {callFailures = rest}
    pure $ case (world.blockedBy, scripted) of
        (Just failure, _) -> Left failure
        (Nothing, Just failure) -> Left failure
        (Nothing, Nothing) -> maybe (reply world) Left $ world.failOn call


-- | The world's local disk.
runFilesFake :: (FakeState es) => Eff (Files : es) a -> Eff es a
runFilesFake = interpret_ $ \case
    ReadBytes path -> do
        -- A pending landing on this path counts the read down, and lands
        -- before the read that reaches it is answered.
        before :: World <- get
        case before.pending of
            Just landing
                | landing.path == path && landing.afterReads <= 1 ->
                    modify $ \held -> held {disk = Map.insert landing.path landing.bytes held.disk, pending = Nothing}
                | landing.path == path ->
                    modify $ \held -> held {pending = Just landing {afterReads = landing.afterReads - 1}}
            _ -> pure ()
        world :: World <- get
        let there = followed world path
        case Map.lookup path world.readOnce of
            -- A scripted read-back answers before the disk, once.
            Just (scripted : rest) -> do
                modify $ \held -> held {readOnce = Map.insert path rest held.readOnce}
                pure $ Right scripted
            _ ->
                pure $ case world.readRefused path of
                    Just problem -> Left $ FileFailure path problem
                    Nothing
                        | there `elem` world.otherPaths -> Left $ FileFailure path $ OtherIO otherKindRead
                        | otherwise -> maybe (Left $ FileFailure path Missing) Right $ Map.lookup there world.disk
    WriteBytes path bytes -> do
        world :: World <- get
        case world.writeRefused path of
            Just problem -> pure $ Left $ FileFailure path problem
            Nothing -> do
                modify $ \held -> held {disk = Map.insert path bytes held.disk, writes = path : held.writes}
                pure $ Right ()
    AppendBytes path bytes -> do
        world :: World <- get
        case world.writeRefused path of
            Just problem -> pure $ Left $ FileFailure path problem
            Nothing -> do
                modify $ \held -> held {disk = appendTo path bytes held.disk, writes = path : held.writes}
                pure $ Right ()
    PathExists path -> do
        world :: World <- get
        let there = followed world path
        pure $
            Map.member there world.disk
                || Map.member (throughLinks world path) world.links
                || there `elem` world.directories
                || there `elem` world.otherPaths
                || any (\held -> (there <> "/") `isPrefixOf` held) (everyPath world)
    -- The tree listing names the files and the links under the directory,
    -- a link one entry wherever it points, as the real walk lists a link
    -- without following it.
    ListFiles directory -> do
        world :: World <- get
        let there = followed world directory
        pure $ case world.readRefused directory of
            Just problem -> Left $ FileFailure directory problem
            Nothing ->
                listing world there $
                    [ drop (length there + 1) path
                    | path <- Map.keys world.disk <> Map.keys world.links
                    , (there <> "/") `isPrefixOf` path
                    ]
    -- The real listing names every entry, whatever its kind: the files,
    -- the links, the paths of another kind and the directories held or
    -- implied by a path under them.
    ListEntries directory -> do
        world :: World <- get
        let there = followed world directory
        pure $ case world.readRefused directory of
            Just problem -> Left $ FileFailure directory problem
            Nothing -> listing world there $ nub $ sort $ mapMaybe (entryUnder there) $ everyPath world
    -- A kind is read from the path's own entry, as the real disk's stat
    -- reads it, the path refused where 'kindRefused' says and nowhere
    -- else: a file the account may not read still answers its kind, as
    -- the real stat does.
    PathKind path -> do
        world :: World <- get
        pure $ case world.kindRefused path of
            Just problem -> Left $ FileFailure path problem
            Nothing -> kindOn world path
    ReadLink path -> do
        world :: World <- get
        pure $ case world.readRefused path of
            Just problem -> Left $ FileFailure path problem
            Nothing -> maybe (Left $ FileFailure path Missing) Right $ Map.lookup (throughLinks world path) world.links
    -- The source's bytes land at the target, and the execute bit goes
    -- with them, as the real copy's metadata does; a source not on the
    -- disk is Missing by its own path, a target the disk refuses by the
    -- target's.
    CopyFile source target -> do
        world :: World <- get
        let there = followed world source
        case (Map.lookup there world.disk, world.writeRefused target) of
            (Nothing, _) -> pure $ Left $ FileFailure source Missing
            (Just _, Just problem) -> pure $ Left $ FileFailure target problem
            (Just bytes, Nothing) -> do
                let executable = there `elem` world.executables
                modify $ \held ->
                    held
                        { disk = Map.insert target bytes held.disk
                        , executables = [target | executable] <> filter (/= target) held.executables
                        , writes = target : held.writes
                        }
                pure $ Right ()
    -- The path read from the fake's working directory when relative, the
    -- links among its directories resolved, its @.@ parts dropped and each
    -- @..@ folded with the name before it, then a link at its last name
    -- followed, a relative target read from the link's own directory
    -- ('canonicalOf'), as the real canonical path spells it; a path
    -- 'canonicalRefused' names fails with why.
    CanonicalPath path -> do
        world :: World <- get
        pure $ case world.canonicalRefused path of
            Just problem -> Left $ FileFailure path problem
            Nothing -> Right $ canonicalOf world $ fakeWorkingDirectory </> path
    RemoveFile path -> do
        world :: World <- get
        unless (world.removeRefused path) $
            modify $
                \held -> held {disk = Map.delete path held.disk, writes = path : held.writes}
    -- A removal the disk refuses to write fails by the path; one
    -- 'removeRefused' names leaves the file there with no failure, so
    -- the caller's read-back finds it; a file not on the disk is Missing.
    RemoveFileAnsweringFailure path -> do
        world :: World <- get
        case (world.writeRefused path, Map.member path world.disk) of
            (Just problem, _) -> pure $ Left $ FileFailure path problem
            (Nothing, False) -> pure $ Left $ FileFailure path Missing
            (Nothing, True) -> do
                unless (world.removeRefused path) $
                    modify $
                        \held -> held {disk = Map.delete path held.disk, writes = path : held.writes}
                pure $ Right ()


-- | The disk's line for a read of a path of another kind (a socket, a
-- named pipe): a stand-in for the real disk, where a read of a named
-- pipe with no writer blocks and a socket's open fails, so no parity
-- case reads one. A failure that is not 'Missing', so a reader that
-- passes a Missing read over is stopped by it.
otherKindRead :: Text
otherKindRead = "not a regular file"


-- | The bytes appended to the file on the disk, the file made when it is
-- not there.
appendTo :: FilePath -> ByteString -> Map FilePath ByteString -> Map FilePath ByteString
appendTo path bytes = Map.alter (Just . maybe bytes (<> bytes)) path


-- | What is at a path on the world's disk, the first clause that fits
-- winning, the links among the path's directories resolved first
-- ('throughLinks'): a file or a path of another kind where a directory
-- of the path should be (a name before a slash) is the wrong kind, as
-- the real stat's not-a-directory is; a path ending in a slash or in
-- @/.@ is what its link points at (the real stat follows a link when a
-- slash or a dot follows its name) or what is at the path without that
-- ending; then a link; a path of another kind; a file (executable when
-- the world says so); a directory held or implied by a path under it;
-- else Missing. From the file @/w/a.txt@, @/w/a.txt/b@ and @/w/a.txt/@
-- are the wrong kind.
kindOn :: World -> FilePath -> Either FileFailure PathKind
kindOn world path
    | any notADirectory directoriesOfPath = Left $ FileFailure path WrongKind
    | Just unslashed <- followingEnd = kindOn world $ fromMaybe unslashed $ Map.lookup unslashed world.links
    | Map.member resolved world.links = Right LinkPath
    | resolved `elem` world.otherPaths = Right OtherPath
    | Map.member resolved world.disk =
        Right $ if resolved `elem` world.executables then ExecutablePath else PlainPath
    | resolved `elem` world.directories || underIt = Right DirectoryPath
    | otherwise = Left $ FileFailure path Missing
  where
    followingEnd
        | "/." `isSuffixOf` path = Just $ take (length path - 2) path
        | "/" `isSuffixOf` path = Just $ init path
        | otherwise = Nothing
    resolved = throughLinks world path
    underIt = any (\held -> (resolved <> "/") `isPrefixOf` held) (everyPath world)
    -- Each name of the resolved path that a slash follows, as its path.
    directoriesOfPath = [take place resolved | (place, '/') <- zip [0 ..] resolved, place > 0]
    notADirectory directory = Map.member directory world.disk || directory `elem` world.otherPaths


-- | Every path the world holds something at: the files, the links, the
-- paths of another kind and the directories held empty.
everyPath :: World -> [FilePath]
everyPath world = Map.keys world.disk <> Map.keys world.links <> world.otherPaths <> world.directories


-- | The path with each link among its directories replaced by what the
-- link points at, as the real disk resolves a path (a link that is a
-- directory of the path is followed; the path's last name is not,
-- which the kind read and the link read rely on): the longest link a
-- directory of the path spells is replaced, again until none is, eight
-- times at most so a looping link ends. From the link @/n/latest@ to
-- @/n/b@, the path @/n/latest/x@ is @/n/b/x@.
throughLinks :: World -> FilePath -> FilePath
throughLinks world = resolve (8 :: Int)
  where
    resolve 0 path = path
    resolve budget path = case sortOn (Down . length . fst) (linksIn path) of
        (_, through) : _ -> resolve (budget - 1) through
        [] -> path
    linksIn path =
        [ (link, target <> "/" <> rest)
        | (link, target) <- Map.toList world.links
        , Just rest <- [stripPrefix (link <> "/") path]
        ]


-- | The fake's working directory, which a relative path's canonical path
-- is read from, as the real one is read from the process's: @/w@.
fakeWorkingDirectory :: FilePath
fakeWorkingDirectory = "/w"


-- | An absolute path's canonical form on the world's disk, as the real
-- canonical path reads it: the links among its directories resolved
-- ('throughLinks'), its @.@ parts dropped and each @..@ folded with the
-- name before it, then a link at its last name followed, a relative
-- target read from the link's own directory, again until no link is at
-- the last name, eight times at most so a looping link ends. From the
-- link @/w/l@ to @/w/docs@, @/w/l/../x@ is @/w/x@; from the link
-- @/w/out.png@ to @docs/flow.mmd@, @/w/out.png@ is @/w/docs/flow.mmd@.
canonicalOf :: World -> FilePath -> FilePath
canonicalOf world = resolve (8 :: Int)
  where
    resolve budget path =
        let folded = foldParents $ normalise $ throughLinks world path
         in case Map.lookup folded world.links of
                Just target | budget > 0 -> resolve (budget - 1) (takeDirectory folded </> target)
                _ -> folded
    foldParents = joinPath . reverse . foldl step [] . splitDirectories
    step kept part
        | part == "..", top : rest <- kept, top `notElem` ["/", ".."] = rest
        | part == "..", kept == ["/"] = kept
        | otherwise = part : kept


-- | The path with every link followed, its last name included, as a
-- read or a listing follows them: 'throughLinks', then the link at the
-- path's end replaced by its target. From the link @/n/latest@ to
-- @/n/b@, the path @/n/latest@ is @/n/b@.
followed :: World -> FilePath -> FilePath
followed world path =
    let through = throughLinks world path
     in maybe through (throughLinks world) $ Map.lookup through world.links


-- | A directory's listing as the real disk answers it: the names found
-- under it; an empty list only for a directory the world holds empty;
-- Missing for a directory nothing is under and the world does not hold.
listing :: World -> FilePath -> [FilePath] -> Either FileFailure [FilePath]
listing world directory names
    | not (null names) || directory `elem` world.directories = Right names
    | otherwise = Left $ FileFailure directory Missing


-- | The name of the entry under the directory a path lies in, if it
-- does: @/proc/7/fd/3@ lies under @/proc/7@ in the entry @fd@.
entryUnder :: FilePath -> FilePath -> Maybe FilePath
entryUnder directory path = case takeWhile (/= '/') <$> stripPrefix (directory <> "/") path of
    Just name | not (null name) -> Just name
    _ -> Nothing


-- | The world's programs: each run is logged and answered by its argv; a
-- detached start is logged and answers the world's detached reply, its
-- output appended to the log and its landing left pending for the
-- disk's reads to count down; a logged run is logged, hands its
-- scripted identity to the callback, appends its output to the log and
-- answers its exit; a bounded run is logged whole and answers its argv's
-- next scripted reply, the last repeating, its output appended to the
-- log and what the reply says a child left landed on the disk.
runProcessFake :: (FakeState es) => Eff (Process : es) a -> Eff es a
runProcessFake = interpret $ \environment -> \case
    RunProgram _ argv -> do
        modify (RanProgram argv :)
        world :: World <- get
        pure $ fromMaybe (Left $ ProgramNotFound argv.program) $ Map.lookup argv world.programs
    StartDetached argv logFile -> do
        modify (StartedDetached argv logFile :)
        world :: World <- get
        case world.detached of
            Left failure -> pure $ Left failure
            Right reply -> do
                modify $ \held -> held {disk = appendTo logFile reply.output held.disk, pending = reply.lands}
                pure $ Right reply.identity
    RunLogged run onStarted -> localSeqUnlift environment $ \unlift -> do
        modify (RanLogged run.argv run.logFile :)
        world :: World <- get
        case Map.lookup run.argv world.loggedRuns of
            Nothing -> pure $ Left $ ProgramNotFound run.argv.program
            Just reply -> do
                atStart <- unlift $ onStarted reply.identity
                modify $ \held -> held {disk = appendTo run.logFile reply.output held.disk}
                pure $ Right Logged {atStart, exit = reply.exit}
    -- The next scripted reply of the argv, the last repeating: its
    -- output appended to the log, what the child left landed on the
    -- disk, its outcome answered.
    RunBounded run -> do
        modify (RanBounded run :)
        world :: World <- get
        case Map.lookup run.argv world.boundedRuns of
            Just (reply : rest) -> do
                modify $ \held ->
                    held
                        { disk = Map.union reply.leaves $ appendTo run.logFile reply.output held.disk
                        , links = Map.union reply.leavesLinks held.links
                        , boundedRuns = Map.insert run.argv (if null rest then [reply] else rest) held.boundedRuns
                        }
                pure $ Right reply.outcome
            _ -> pure $ Left $ ProgramNotFound run.argv.program


-- | The world's one checkout: a directory under its root or one of its
-- linked worktrees is answered from it (@HEAD@, the status and the
-- operation in progress from the worktree it is in); any other directory
-- is no repository, as git says it (exit 128). The commit's two writes
-- are logged as 'StagedPaths' and 'CommittedOnly' and answer as the
-- checkout scripts them (outside the checkout, git's decline with exit
-- 128); they change nothing the reads answer, which the checkout scripts
-- too. An update's reads walk the checkout's commit graph (the ancestry,
-- the merge bases, a range's first parents) or answer from its scripted
-- diffs and texts; its writes are logged ('FetchedBranches',
-- 'MergedRemote') and move what the reads after them answer: a fetch
-- sets each named branch's remote-tracking ref to the remote's tip, a
-- merge moves the worktree's head (a fast-forward, or the merge commit
-- its reply names) or leaves it in conflict. The worktree writes are
-- logged too ('AddedWorktree', 'ResetWorktree', 'CleanedWorktree'): an
-- add joins a linked worktree at the path, which the reads then answer
-- from, takes a registered path with nothing on the disk under it
-- again, as git's forced add does, and refuses a non-empty path, as
-- git refuses one; a reset
-- moves the head of the worktree the path is in (a linked
-- one, else the main checkout), drops its tracked rows and clears its
-- operation in progress; a clean drops its untracked rows and removes
-- their files from the disk; for the main checkout the scripted status
-- reads move too. The push is 'runGitPushFake''s.
runGitFake :: (FakeState es) => Eff (Git : es) a -> Eff es a
runGitFake = interpret_ $ \case
    -- The root of the worktree the directory is in: a linked worktree's
    -- own path, as git's --show-toplevel names it there, else the
    -- checkout's.
    CheckoutRoot cwd -> inCheckout cwd ReadRoot $ (.path) . viewAt cwd
    OriginUrl root -> inCheckout root ReadOrigin $ \held -> held.origin
    HeadSha root -> inCheckout root ReadHead $ (.head) . viewAt root
    CurrentBranch root -> inCheckout root ReadBranch $ \held -> held.currentBranch
    BranchStanding root branch sha -> inCheckout root ReadStanding $ \held ->
        case Map.lookup branch held.remoteBranches of
            Nothing -> NotPushed
            Just remote
                | remote == sha -> PushedAtCommit
                | otherwise -> PushedElsewhere remote
    StatusRows root -> inCheckout root ReadStatus $ (.rows) . viewAt root
    -- The next of the scripted reads, the last repeating; the rows it
    -- answers are kept as the read's last answer.
    StatusRowsEachFile root -> do
        answered <- inCheckout root ReadStatusEachFile $ \held -> held.statusReads
        case answered of
            Left failure -> pure $ Left failure
            Right (next :| rest) -> do
                let consumed held = held {statusReads = fromMaybe (next :| []) $ nonEmpty rest, statusAnswered = next}
                modify $ \world -> world {checkout = consumed <$> world.checkout}
                pure $ Right next
    -- As git lists them: each named path that a row of the last status
    -- read names (its path or its old path) with an index column that is
    -- not untracked, but those whose work tree the checkout holds as
    -- HEAD's; an untracked, an ignored or an unchanged path is not
    -- listed. A HEAD the fake holds is never unborn.
    ChangedFromHead root paths -> inCheckout root ReadChangedFromHead $ \held ->
        Just
            [ path
            | path <- NE.toList paths
            , path `notElem` held.workTreeAsHead
            , any (namesTracked path) held.statusAnswered
            ]
      where
        namesTracked path row = row.index /= Untracked && (row.path == path || row.renamedFrom == Just path)
    -- The directory's path under the root, as git spells it: empty at the
    -- root, with a closing slash below it.
    DirectoryPrefix directory -> inCheckout directory ReadPrefix $ \held ->
        maybe "" (<> "/") $ stripPrefix (held.root <> "/") directory
    PartialCommitBlock root -> inCheckout root ReadInProgress $ (.busy) . viewAt root
    PathsOfCommit root sha -> do
        answered <- inCheckout root ReadCommitPaths $ \held -> Map.lookup sha held.pathsByCommit
        pure $ answered >>= maybe (Left $ noCommit ReadCommitPaths sha) Right
    MessageOfCommit root sha -> do
        answered <- inCheckout root ReadCommitMessage $ \held -> Map.lookup sha held.messagesByCommit
        pure $ answered >>= maybe (Left $ noCommit ReadCommitMessage sha) Right
    StagePaths root paths -> do
        modify (StagedPaths paths :)
        written <$> inCheckout root ReadRoot (.stageAnswer)
    CommitOnly root messageFile paths -> do
        modify (CommittedOnly CommittedOnlyData {messageFile, paths} :)
        written <$> inCheckout root ReadRoot (.commitAnswer)
    TrackedFiles root -> inCheckout root ReadTracked $ \held -> held.tracked
    MergeBase root base -> inCheckout root ReadMergeBase $ \held -> Map.lookup base held.bases
    CommitsSince root base -> inCheckout root ReadCommits $ \held -> since base held
    AddedLinesSince root base -> inCheckout root ReadAddedLines $ \held ->
        [line | line <- held.added, line.commit `elem` map (.sha) (since base held)]
    AddedFilesSince root base -> do
        answered <- inCheckout root ReadAddedFiles $ \held -> Map.lookup base held.addedFiles
        pure $ answered >>= maybe (Left $ unknown base) Right
    -- The main worktree first, then the linked ones, each with its branch.
    Worktrees root -> inCheckout root ReadWorktrees $ \held ->
        Worktree {path = held.root, branch = held.currentBranch, lock = Unlocked}
            : [Worktree {path = linked.path, branch = linked.branch, lock = Unlocked} | linked <- held.worktrees]
    -- Each branch's remote-tracking ref set to the remote's own tip; a
    -- branch the remote lacks fails the fetch, as git's does.
    FetchBranches root branches -> do
        modify (FetchedBranches branches :)
        answered <- inCheckout root ReadFetch id
        case answered of
            Left failure -> pure $ Left failure
            Right held -> case (held.fetchRefused, traverse (tipOn held) branches) of
                (Just line, _) -> pure $ Left $ GitExited GitExitedData {read = ReadFetch, code = code128, line}
                (Nothing, Nothing) ->
                    pure $ Left $ GitExited GitExitedData {read = ReadFetch, code = code128, line = noRemoteRef}
                (Nothing, Just tips) -> do
                    let fetchedTips = Map.fromList $ NE.toList tips
                    changeCheckout $ \checkout ->
                        checkout {remoteBranches = Map.union fetchedTips checkout.remoteBranches}
                    pure $ Right ()
    RemoteTip root branch -> do
        answered <- inCheckout root ReadRemoteTip $ \held -> Map.lookup branch held.remoteBranches
        pure $ answered >>= maybe (Left $ failedAs ReadRemoteTip noRevision) Right
    IsAncestor root ancestor descendant -> inCheckout root ReadAncestry $ \held ->
        ancestor `elem` ancestorsIn held.graph descendant
    MergeBaseOf root one other -> inCheckout root ReadMergeBaseOf $ \held ->
        find (`elem` ancestorsIn held.graph other) $ ancestorsIn held.graph one
    ChangedNames root from to ->
        heldOr ReadChangedNames root $ \held -> Map.lookup (CommitPair from to) held.namesBetween
    -- The first-parent chain from the second commit, up to the first the
    -- first commit reaches.
    RangeCommits root from to -> inCheckout root ReadRangeCommits $ \held ->
        [ RangeCommit {sha, subject = subjectIn held sha}
        | sha <- takeWhile (`notElem` ancestorsIn held.graph from) $ firstParents held.graph to
        ]
    DiffHunks root from to -> heldOr ReadHunks root $ \held -> Map.lookup (CommitPair from to) held.hunksBetween
    FileAt root sha path -> heldOr ReadFileAt root $ \held -> Map.lookup (sha, path) held.blobs
    -- Every commit the head reaches that no remote-tracking ref's tip
    -- reaches, each with its message from messagesByCommit, else its
    -- subject.
    CommitsBeyond root head' -> inCheckout root ReadCommitsBeyond $ \held ->
        [ Commit {sha, message = fromMaybe (subjectIn held sha) $ Map.lookup sha held.messagesByCommit}
        | sha <- beyondRemotes held head'
        ]
    -- The same commits, each with its subject.
    SubjectsBeyond root head' -> inCheckout root ReadSubjectsBeyond $ \held ->
        [RangeCommit {sha, subject = subjectIn held sha} | sha <- beyondRemotes held head']
    -- A tip HEAD holds takes nothing; a fast-forward moves HEAD; any other
    -- merge does what the checkout's reply for the branch says.
    MergeRemote root branch -> do
        modify (MergedRemote GitWriteAtData {worktree = root, branch} :)
        world :: World <- get
        case world.checkout of
            Just held | inside root held -> do
                let ours = (.head) $ viewAt root held
                    remote = "origin/" <> branch.unBranch
                case Map.lookup branch held.remoteBranches of
                    Nothing -> pure $ Right $ declined 1 "merge: not something we can merge"
                    Just theirs
                        | theirs `elem` ancestorsIn held.graph ours -> pure $ Right WriteTaken
                        | ours `elem` ancestorsIn held.graph theirs -> do
                            changeWorktree root $ \view -> view {head = theirs}
                            pure $ Right WriteTaken
                        | otherwise -> case Map.lookup branch held.mergeReplies of
                            Just (MergeMakes made) -> do
                                let commit = FakeCommit {parents = [ours, theirs], subject = "Merge " <> remote}
                                changeCheckout $ \checkout -> checkout {graph = Map.insert made commit checkout.graph}
                                changeWorktree root $ \view -> view {head = made}
                                pure $ Right WriteTaken
                            Just (MergeConflicts paths) -> do
                                changeWorktree root $ \view ->
                                    view {rows = view.rows <> map unmergedRow paths, busy = Just MergeInProgress}
                                pure $ Right $ declined 1 "Automatic merge failed; fix conflicts."
                            Just (MergeDeclines declines) -> do
                                when (declines.left == MergeLeftInProgress) $
                                    changeWorktree root $
                                        \view -> view {busy = Just MergeInProgress}
                                pure $ Right $ WriteDeclined declines.output
                            Nothing -> pure $ Right $ declined 128 $ "fatal: the fake holds no merge of " <> remote
            _ -> pure $ Right $ declined 128 notARepository
    -- As git's add under --force: a path with anything on the fake disk under it is refused, as git refuses a
    -- non-empty path (git's forced add takes an empty directory, and so does the fake), with git's own line; a
    -- registered path with nothing under it (a worktree directory removed by hand) is taken again, which
    -- --force allows, its entry replaced.
    WorktreeAddDetached root path sha -> do
        modify (AddedWorktree path :)
        world :: World <- get
        answered <- inCheckout root ReadWorktreeAdd id
        let under = isPrefixOf (path <> "/")
            onDisk = any under (Map.keys world.disk <> Map.keys world.links <> world.directories)
        case answered of
            Left failure -> pure $ Left failure
            Right _
                | onDisk -> pure $ Left $ failedAs ReadWorktreeAdd $ "fatal: '" <> T.pack path <> "' already exists"
                | otherwise -> do
                    let linked = FakeWorktree {path, branch = Nothing, head = sha, rows = [], busy = Nothing}
                    changeCheckout $ \checkout ->
                        checkout {worktrees = filter ((/= path) . (.path)) checkout.worktrees <> [linked]}
                    pure $ Right ()
    -- As git's reset --hard: the tracked rows go, the untracked rows stay;
    -- a directory that is no linked worktree is the main checkout's, whose
    -- scripted status reads move too, so a reset there acts on the
    -- checkout as git's would.
    ResetHard path sha -> do
        modify (ResetWorktree path :)
        answered <- inCheckout path ReadResetHard $ linkedAt path
        case answered of
            Left failure -> pure $ Left failure
            Right linked -> do
                changeWorktree path $ \view -> view {head = sha, rows = untrackedOf view.rows, busy = Nothing}
                when (isNothing linked) $
                    changeCheckout $ \checkout ->
                        checkout
                            { statusReads = fmap untrackedOf checkout.statusReads
                            , statusAnswered = untrackedOf checkout.statusAnswered
                            }
                pure $ Right ()
    -- As git's clean -fd: the untracked rows' files go from the disk and
    -- the rows with them; the main checkout's scripted reads move too.
    CleanUntracked path -> do
        modify (CleanedWorktree path :)
        answered <-
            inCheckout path ReadCleanUntracked $ \held -> (viewAt path held, linkedAt path held, held.statusAnswered)
        case answered of
            Left failure -> pure $ Left failure
            Right (view, linked, answeredRows) -> do
                let rows = view.rows <> maybe answeredRows (const []) linked
                    gone = [view.path <> "/" <> row.path | row <- untrackedOf rows]
                modify $ \world -> world {disk = foldr Map.delete world.disk gone}
                changeWorktree path $ \held -> held {rows = trackedOf held.rows}
                when (isNothing linked) $
                    changeCheckout $ \checkout ->
                        checkout
                            { statusReads = fmap trackedOf checkout.statusReads
                            , statusAnswered = trackedOf checkout.statusAnswered
                            }
                pure $ Right ()
  where
    untrackedOf = filter ((== Untracked) . (.index))
    trackedOf = filter ((/= Untracked) . (.index))
    -- A read whose answer the checkout holds or lacks: one it lacks fails,
    -- with a line naming the read.
    heldOr which root reply = do
        answered <- inCheckout root which reply
        pure $ answered >>= maybe (Left $ failedAs which "fatal: the fake holds no answer") Right
    -- A read failed with git's exit 128 and the line.
    failedAs which line = GitExited GitExitedData {read = which, code = code128, line}
    -- A branch with the remote's own tip of it, if the remote has it.
    tipOn held one = (one,) <$> Map.lookup one held.upstream
    -- The commits the head reaches that no remote-tracking ref's tip
    -- reaches, the head's first.
    beyondRemotes held head' =
        [ sha
        | sha <- ancestorsIn held.graph head'
        , all ((sha `notElem`) . ancestorsIn held.graph) $ Map.elems held.remoteBranches
        ]
    -- A commit's subject in the graph, empty for one it lacks.
    subjectIn held sha = maybe "" (.subject) $ Map.lookup sha held.graph
    declined code line =
        WriteDeclined
            GitDeclinedData
                { code = fromMaybe (error "nonzero") $ parseNonZeroExit code
                , stderr = line <> "\n"
                , stdout = ""
                }
    unmergedRow path = StatusRow {index = Unmerged, workTree = Unmerged, path, renamedFrom = Nothing}
    noRemoteRef = "fatal: couldn't find remote ref"
    noRevision = "fatal: Needed a single revision"
    changeCheckout change = modify $ \world -> world {checkout = change <$> world.checkout}
    changeWorktree root change = changeCheckout $ withWorktree root change
    -- A write's answer as the real interpreter gives it: git that could
    -- not run is the write's one failure, and a directory outside the
    -- checkout is git's own decline (exit 128), never a read's failure.
    written = \case
        Right scripted -> first GitUnavailable scripted
        Left _ -> Right $ WriteDeclined GitDeclinedData {code = code128, stderr = notARepository <> "\n", stdout = ""}
    -- The read of a base the checkout's map lacks, failed with a line
    -- naming the base asked about, so a red says which read was made.
    unknown base =
        GitExited
            GitExitedData
                { read = ReadAddedFiles
                , code = code128
                , line = "fatal: the fake holds no added files " <> asked base
                }
    asked = maybe "for no base" (("against " <>) . (.unSha))
    -- The read of a commit the checkout does not hold, failed with a line
    -- naming it.
    noCommit which sha =
        GitExited GitExitedData {read = which, code = code128, line = "fatal: the fake holds no commit " <> sha.unSha}
    since base held = maybe held.history (\sha -> takeWhile ((/= sha) . (.sha)) held.history) base
    inCheckout :: (FakeState es) => FilePath -> GitRead -> (FakeCheckout -> a) -> Eff es (Either GitFailure a)
    inCheckout directory which reply = do
        world :: World <- get
        pure $ case world.checkout of
            Just held | inside directory held -> Right $ reply held
            _ -> Left $ GitExited GitExitedData {read = which, code = code128, line = notARepository}
    notARepository :: Text
    notARepository = "fatal: not a git repository (or any of the parent directories): .git"
    code128 = fromMaybe (error "128 is nonzero") $ parseNonZeroExit 128


-- | The push on the world's one checkout, logged as 'PushedBranch': taken
-- unless the checkout scripts the branch's answer; a push taken moves
-- the remote's branch and its remote-tracking ref to the worktree's
-- @HEAD@; a directory outside the checkout is git's own decline (exit
-- 128).
runGitPushFake :: (FakeState es) => Eff (GitPush : es) a -> Eff es a
runGitPushFake = interpret_ $ \case
    PushBranch root branch -> do
        modify (PushedBranch GitWriteAtData {worktree = root, branch} :)
        world :: World <- get
        case world.checkout of
            Just held | inside root held -> do
                let pushedHead = (.head) $ viewAt root held
                    pushAnswer = Map.findWithDefault PushTaken branch held.pushAnswers
                case pushAnswer of
                    PushTaken ->
                        modify $ \changed ->
                            changed
                                { checkout =
                                    ( \checkout ->
                                        checkout
                                            { upstream = Map.insert branch pushedHead checkout.upstream
                                            , remoteBranches = Map.insert branch pushedHead checkout.remoteBranches
                                            }
                                    )
                                        <$> changed.checkout
                                }
                    PushDeclined _ -> pure ()
                pure $ Right pushAnswer
            _ ->
                pure $
                    Right $
                        PushDeclined
                            PushDeclinedData
                                { code = parseNonZeroExit 128
                                , stderr = "fatal: not a git repository (or any of the parent directories): .git\n"
                                , stdout = ""
                                }


-- | The close-out's git on the world's one checkout. The reads: the
-- worktrees (the main checkout, then the linked ones, a linked one
-- locked when 'lockedWorktrees' names it), a revision's commit (a local
-- branch from 'localBranches', a remote-tracking one from
-- 'remoteBranches', a commit when 'graph' holds it), a worktree's rows
-- (its ignored entries among them), its gitlinks ('gitlinksIn'), and the
-- commits a tip holds that a commit lacks, over 'graph'. The fetch,
-- logged as 'FetchedPullRefs', is refused with 'fetchRefused''s line;
-- else, as git's pattern refspecs do, it sets every remote-tracking ref
-- whose name begins with a base's or a head's name to the remote's tip
-- ('upstream'), prunes each such ref the remote lacks, and brings
-- 'remoteObjects' into 'graph' (the reason for the patterns is
-- 'AgentSessionTools.Git.Internal.Arguments.pullFetchRefspecs''s). Each
-- write is logged and, where git declines it, answered with git's exit
-- and its own line; else it moves what the reads answer: a removal
-- (declined, exit 128, for a worktree not linked, locked, or with a
-- tracked change or an untracked file) drops the worktree and every file
-- under it from the disk, its ignored entries with it; a switch moves the
-- main checkout's branch and head (declined, exit 128, for a branch not
-- there, or a new branch already there or with no remote-tracking ref);
-- a deletion drops the branch (declined, exit 1, for a branch a worktree
-- has checked out or one not there); a fast-forward moves the branch the
-- worktree it ran in has checked out, and its head, to the branch's
-- remote-tracking ref, declined, exit 128, when that does not hold the
-- branch's tip, and, as a stand-in for git, which merges into whatever
-- is checked out, declined too when the branch named is not the one
-- checked out there; a ref move sets the branch, declined, exit 128,
-- when it no longer points at the old tip. A directory outside the
-- checkout is git's own failure for a read, its decline for a write.
runGitWorktreeFake :: (FakeState es) => Eff (GitWorktree : es) a -> Eff es a
runGitWorktreeFake = interpret_ $ \case
    ListWorktrees root -> reading root ReadListedWorktrees $ \held ->
        Right
            WorktreeList
                { main = Worktree {path = held.root, branch = held.currentBranch, lock = Unlocked}
                , linked =
                    [ Worktree
                        { path = linked.path
                        , branch = linked.branch
                        , lock = if linked.path `elem` held.lockedWorktrees then Locked else Unlocked
                        }
                    | linked <- held.worktrees
                    ]
                }
    RevisionCommit root revision -> reading root ReadRevision $ \held -> Right $ case revision of
        LocalBranch named -> Map.lookup named held.localBranches
        RemoteBranch named -> Map.lookup named held.remoteBranches
        CommitById sha -> if Map.member sha held.graph then Just sha else Nothing
    StatusWithIgnored path -> reading path ReadStatusWithIgnored $ Right . (.rows) . viewAt path
    GitlinkPaths path -> reading path ReadGitlinks $ Right . Map.findWithDefault [] path . (.gitlinksIn)
    AheadCommits root from tip -> reading root ReadAheadCommits $ \held ->
        let lacking = ancestorsIn held.graph from
         in Right
                [ RangeCommit {sha, subject = maybe "" (.subject) (Map.lookup sha held.graph)}
                | sha <- ancestorsIn held.graph tip
                , sha `notElem` lacking
                ]
    FetchPullRefs root fetches -> do
        modify (FetchedPullRefs fetches :)
        answered <- reading root ReadPullFetch $ \held -> case held.fetchRefused of
            Just line -> Left line
            Nothing -> Right $ fetched held
        case answered of
            Left failure -> pure $ Left failure
            Right after -> do
                changeCheckout $ const after
                pure $ Right ()
      where
        fetched held =
            let starts = concat [[one.base.unBranch, one.headBranch.unBranch] | one <- NE.toList fetches]
                byPattern named = any (`T.isPrefixOf` named.unBranch) starts
                kept = Map.filterWithKey (\named _ -> not (byPattern named)) held.remoteBranches
                matched = Map.filterWithKey (\named _ -> byPattern named) held.upstream
             in held
                    { remoteBranches = Map.union matched kept
                    , graph = Map.union held.graph held.remoteObjects
                    }
    RemoveWorktree root path -> do
        modify (RemovedWorktree path :)
        before :: World <- get
        -- An untracked row whose file has left the disk since the status
        -- read (a scratch file copied and removed) no longer declines it.
        let present row = row.index /= Untracked || Map.member (path <> "/" <> row.path) before.disk
        writing root $ \held -> case find ((== path) . (.path)) held.worktrees of
            Nothing -> Left $ code128 ("fatal: '" <> T.pack path <> "' is not a working tree")
            Just linked
                | path `elem` held.lockedWorktrees -> Left $ code128 "fatal: cannot remove a locked working tree"
                | any (\row -> row.index /= Ignored && present row) linked.rows ->
                    Left $
                        code128 $
                            "fatal: '"
                                <> T.pack path
                                <> "' contains modified or untracked files, use --force to delete it"
                | otherwise -> Right (held {worktrees = filter ((/= path) . (.path)) held.worktrees}, [path])
    SwitchToBranch root named -> do
        modify (SwitchedBranch GitWriteAtData {worktree = root, branch = named} :)
        writing root $ \held -> case Map.lookup named held.localBranches of
            Nothing -> Left $ code128 $ "fatal: invalid reference: " <> named.unBranch
            Just tip -> Right (held {currentBranch = Just named, headSha = tip}, [])
    SwitchToNewBranch root named -> do
        modify (SwitchedNewBranch GitWriteAtData {worktree = root, branch = named} :)
        writing root $ \held -> case (Map.lookup named held.localBranches, Map.lookup named held.remoteBranches) of
            (Just _, _) -> Left $ code128 $ "fatal: a branch named '" <> named.unBranch <> "' already exists"
            (Nothing, Nothing) -> Left $ code128 $ "fatal: invalid reference: refs/remotes/origin/" <> named.unBranch
            (Nothing, Just tip) ->
                Right
                    ( held
                        { currentBranch = Just named
                        , headSha = tip
                        , localBranches = Map.insert named tip held.localBranches
                        }
                    , []
                    )
    DeleteBranch root named -> do
        modify (DeletedBranch named :)
        writing root $ \held -> case find ((== Just named) . snd) (checkedOut held) of
            Just (at, _) ->
                Left $
                    code1 $
                        "error: cannot delete branch '"
                            <> named.unBranch
                            <> "' used by worktree at '"
                            <> T.pack at
                            <> "'"
            Nothing -> case Map.lookup named held.localBranches of
                Nothing -> Left $ code1 $ "error: branch '" <> named.unBranch <> "' not found"
                Just _ -> Right (held {localBranches = Map.delete named held.localBranches}, [])
    FastForwardBranch root named -> do
        modify (FastForwarded GitWriteAtData {worktree = root, branch = named} :)
        writing root $ \held ->
            case ( lookup root (checkedOut held)
                 , Map.lookup named held.localBranches
                 , Map.lookup named held.remoteBranches
                 ) of
                (Just (Just atRoot), Just tip, Just remote)
                    | atRoot == named
                    , tip `elem` ancestorsIn held.graph remote ->
                        Right
                            ( withWorktree
                                root
                                (\tree -> tree {head = remote})
                                held {localBranches = Map.insert named remote held.localBranches}
                            , []
                            )
                _ -> Left $ code128 "fatal: Not possible to fast-forward, aborting."
    MoveBranchRef root named new old -> do
        modify (MovedBranchRef named :)
        writing root $ \held ->
            if Map.lookup named held.localBranches == Just old
                then Right (held {localBranches = Map.insert named new held.localBranches}, [])
                else
                    Left $ code128 $ "fatal: cannot lock ref 'refs/heads/" <> named.unBranch <> "': is at another value"
  where
    reading directory which answerOf = do
        world :: World <- get
        pure $ case world.checkout of
            Just held | inside directory held -> first (failedAs which) $ answerOf held
            _ -> Left $ failedAs which "fatal: not a git repository (or any of the parent directories): .git"
    failedAs which line = WorktreeGitExited WorktreeExitedData {read = which, code = exitOf 128, line}
    -- Each worktree's root with the branch it has checked out, the main
    -- checkout first.
    checkedOut held = (held.root, held.currentBranch) : [(linked.path, linked.branch) | linked <- held.worktrees]
    -- A write: git's decline with its exit and line, or the checkout as
    -- the write left it and the worktrees whose files leave the disk.
    writing directory change = do
        world :: World <- get
        case world.checkout of
            Just held | inside directory held -> case change held of
                Left (code, line) -> pure $ Right $ declined code line
                Right (after, removed) -> do
                    modify $ \changed ->
                        changed
                            { checkout = Just after
                            , disk = Map.filterWithKey (\path _ -> not (any (under path) removed)) changed.disk
                            }
                    pure $ Right WriteTaken
            _ -> pure $ Right $ declined 128 "fatal: not a git repository (or any of the parent directories): .git"
    under path top = path == top || (top <> "/") `isPrefixOf` path
    code128 line = (128 :: Int, line)
    code1 line = (1 :: Int, line)
    declined code line = WriteDeclined GitDeclinedData {code = exitOf code, stderr = line <> "\n", stdout = ""}
    changeCheckout change = modify $ \world -> world {checkout = change <$> world.checkout}
    exitOf code = fromMaybe (error "a decline's code is nonzero") $ parseNonZeroExit code


-- | Whether a directory is the checkout's: at or under its root, or at
-- or under one of its linked worktrees.
inside :: FilePath -> FakeCheckout -> Bool
inside directory held = atOrUnder held.root || any (atOrUnder . (.path)) held.worktrees
  where
    atOrUnder top = directory == top || (top <> "/") `isPrefixOf` directory


-- | The linked worktree a directory is at or under, if any.
linkedAt :: FilePath -> FakeCheckout -> Maybe FakeWorktree
linkedAt directory held = find atOrUnder held.worktrees
  where
    atOrUnder linked = directory == linked.path || (linked.path <> "/") `isPrefixOf` directory


-- | The worktree a directory is in: a linked one, else the main one, read
-- from the checkout's own head, branch, status and operation in progress.
viewAt :: FilePath -> FakeCheckout -> FakeWorktree
viewAt directory held = fromMaybe (mainWorktree held) $ linkedAt directory held


-- | The main worktree as the checkout's own fields hold it.
mainWorktree :: FakeCheckout -> FakeWorktree
mainWorktree held =
    FakeWorktree
        { path = held.root
        , branch = held.currentBranch
        , head = held.headSha
        , rows = held.status
        , busy = held.inProgress
        }


-- | The checkout with the worktree a directory is in changed: a linked
-- one in its list, else the checkout's own fields.
withWorktree :: FilePath -> (FakeWorktree -> FakeWorktree) -> FakeCheckout -> FakeCheckout
withWorktree directory change held = case linkedAt directory held of
    Just found ->
        held {worktrees = [if linked.path == found.path then change linked else linked | linked <- held.worktrees]}
    Nothing ->
        let changed = change $ mainWorktree held
         in held {headSha = changed.head, status = changed.rows, inProgress = changed.busy}


-- | Every commit a commit reaches through its parents, itself first, each
-- once, nearest first.
ancestorsIn :: Map Sha FakeCommit -> Sha -> [Sha]
ancestorsIn graph start = go [start] []
  where
    go [] seen = reverse seen
    go (next : queue) seen
        | next `elem` seen = go queue seen
        | otherwise = go (queue <> maybe [] (.parents) (Map.lookup next graph)) (next : seen)


-- | A commit's first-parent chain, itself first.
firstParents :: Map Sha FakeCommit -> Sha -> [Sha]
firstParents graph sha =
    sha : case (.parents) <$> Map.lookup sha graph of
        Just (parent : _) -> firstParents graph parent
        _ -> []


-- | 'runClockFakeStepping' at a step of 0: a clock that never waits,
-- whose reads of the time do not move it.
runClockFake :: UTCTime -> Eff (Clock : es) a -> Eff es (a, [NominalDiffTime])
runClockFake = runClockFakeStepping 0


-- | A clock that never waits and moves on by the step after every read
-- of the time: it starts at the time given, a wait moves it on, and
-- every wait is returned in order with the result. An action timed
-- between two reads costs the step.
runClockFakeStepping :: NominalDiffTime -> UTCTime -> Eff (Clock : es) a -> Eff es (a, [NominalDiffTime])
runClockFakeStepping step start =
    fmap (\(result, (_, waits)) -> (result, reverse waits))
        . reinterpret_
            (runState (start, [] :: [NominalDiffTime]))
            ( \case
                Now -> do
                    time <- gets (fst :: FakeClock -> UTCTime)
                    modify (first (addUTCTime step) :: FakeClock -> FakeClock)
                    pure time
                Wait duration -> modify (bimap (addUTCTime duration) (duration :) :: FakeClock -> FakeClock)
            )


-- | The fake clock's state: the time now, and the waits made, newest first.
type FakeClock = (UTCTime, [NominalDiffTime])


-- | The tasty timeout a group whose cases may loop on the fake clock
-- runs under (the checks' rerun group, the whole watch group): 10 s in
-- tasty's microseconds. The whole suite runs in about 3 s on the fake
-- clock, which never sleeps, so 10 s is several times the suite's own
-- run and tells a slow machine from a hang.
groupTimeout :: Integer
groupTimeout = 10_000_000


-- | Keep every event, in order, and return them with the result.
runLogCollect :: Eff (Log : es) a -> Eff es (a, [LogEvent])
runLogCollect =
    fmap (fmap reverse) . reinterpret_ (runState []) (\(Emit event) -> modify (event :))
