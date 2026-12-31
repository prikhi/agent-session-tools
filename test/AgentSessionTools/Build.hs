{- | Small builders for the values tests put in worlds. GitHub's values:
the repository, logins, branches, commit ids, node ids, titles, times,
pull requests and the files they change, their summaries as a search
lists them, a private term, a body's bytes on disk and a body of a given
length, a checkout with its branch pushed, a rejected write and its coded
error, a refusal of the token with GitHub's words, a comment, a review
and a review thread. A pull request's
activity: the activity whole, a conversation comment, an edited one and a
line comment, a numbered review, and the timeline's commit, force push,
closing, merging and reopening. Checks: a job's reference, a check run
and a status context on a rollup, a workflow job with its steps, a
workflow run, a log's line and a classification. The demo gate: its
name, identities, command, paths, records and exit code, and two work
tree status rows. A process-table line; a socket table's header and
rows, a port and the IPv6 any-address. The transcript's values: a
model's name and prices, tokens, a cost, the fake projects dir and the
project dir under it with the fixture session's paths and id, a turn,
a time to the second. The
census's values: the census fixture session's paths and id, the fake
notes root and a @[census]@ table over it. The
generators: gate names, times and words. Each takes only what tests vary
and fills the rest with plain defaults; a builder over a parsed type
errors on a refusal, since its input is the test's own literal.
-}
module AgentSessionTools.Build
    ( -- * GitHub's values
      repository
    , login
    , branch
    , fullSha
    , nodeId
    , title
    , utc
    , pull
    , pullFrom
    , pullFile
    , summary
    , summaryWith
    , term
    , scratchPattern
    , bodyOnDisk
    , longBody
    , prCheckout
    , rejectedWrite
    , codedError
    , challenged
    , comment
    , review
    , thread

      -- * A pull request's activity
    , pullActivity
    , conversationComment
    , editedComment
    , threadComment
    , reviewNumbered
    , committed
    , forcePushed
    , closing
    , merging
    , reopening

      -- * Checks, jobs and runs
    , jobRef
    , checkRun
    , statusContext
    , step
    , job
    , jobInRun
    , workflowRun
    , logLine
    , classifiedAs

      -- * The demo gate
    , gateName
    , demo
    , supervisorIdentity
    , childIdentity
    , command
    , root
    , logFile
    , launched
    , stale
    , code3
    , modifiedRow
    , renamedRow

      -- * The process table and the socket tables
    , statLine
    , port
    , header
    , row
    , anyAddress6

      -- * The transcript's values
    , modelName
    , modelPrices
    , transcriptPrices
    , tokens
    , microdollars
    , projectsDir
    , projectDir
    , sessionFile
    , subagentsDir
    , exampleSession
    , turnAt
    , clock

      -- * The census's values
    , censusSession
    , censusSessionFile
    , censusSubagentFile
    , notesRoot
    , censusProfile

      -- * Generators
    , gateNames
    , times
    , word
    ) where

import Data.ByteString (ByteString)
import Data.Fixed (Fixed (..))
import Data.List.NonEmpty (NonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime (..), addUTCTime, fromGregorian)
import Hedgehog (Gen)
import System.FilePath ((</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Checks.Types (Classified (..), FailingStep (..), RedClass)
import AgentSessionTools.Fake (FakeCheckout (..), fakeCheckout)
import AgentSessionTools.Gate (GateName, Launched (..), TreeState (..), logPath, parseGateName)
import AgentSessionTools.Git (StatusLetter (..), StatusRow (..))
import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , ForcePush (..)
    , PullActivity (..)
    , Requirement
    , Review (..)
    , ReviewThread (..)
    , TimelineEvent (..)
    , TimelineItem (..)
    )
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , CheckRunProgress
    , CommitStatus
    , JobId (..)
    , JobName (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    , WorkflowId (..)
    )
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , GitHubSaidData (..)
    , RejectedCode
    , RejectedError (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    )
import AgentSessionTools.GitHub.Pull
    ( FileStatus
    , PullFile (..)
    , PullHead (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , Title
    , parseTitle
    )
import AgentSessionTools.GitHub.Runs (Job (..), Runner (..), Step (..), WorkflowRun (..))
import AgentSessionTools.GitHub.Types
    ( ApiPath
    , Branch
    , CommentSite (..)
    , LineRef
    , LineStanding
    , Login
    , MergeStateStatus (..)
    , MergeableState (..)
    , NodeId
    , NonZeroExit
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , Repository (..)
    , RepositoryName (..)
    , RepositoryOwner (..)
    , ReviewState
    , Sha
    , ThreadResolution
    , Url (..)
    , parseBranch
    , parseLogin
    , parseNodeId
    , parseNonZeroExit
    , parseSha
    )
import AgentSessionTools.Private (Term, parseTerm)
import AgentSessionTools.Process (Argv (..), Pid (..), ProcessIdentity (..), StartTicks (..))
import AgentSessionTools.Profile
    ( CensusProfile (..)
    , LogDir (..)
    , ModelName (..)
    , ModelPrices (..)
    , NotesRoot (..)
    , Procedure (..)
    , ProcedureName (..)
    , ProfileName (..)
    , ProjectsDir (..)
    , parsePattern
    , parsePrice
    )
import AgentSessionTools.Ps (Port, parsePort)
import AgentSessionTools.ScratchFiles (ScratchPattern, parseScratchPattern)
import AgentSessionTools.Transcript.Types (Channel, Cost (..), SessionId (..), Tokens (..), Turn (..))


-- | The repository tests use: @example-org/example-repo@.
repository :: Repository
repository = Repository {owner = RepositoryOwner "example-org", name = RepositoryName "example-repo"}


-- | A login from a literal.
login :: Text -> Login
login = either (error . T.unpack) id . parseLogin


-- | A branch from a literal.
branch :: Text -> Branch
branch = either (error . T.unpack) id . parseBranch


-- | A full commit id from a short prefix, padded with zeros and a final
-- digit.
fullSha :: Text -> Sha
fullSha prefix = either (error . T.unpack) id $ parseSha $ T.justifyLeft 39 '0' prefix <> "1"


-- | A node id from a literal.
nodeId :: Text -> NodeId
nodeId = either (error . T.unpack) id . parseNodeId


-- | A title from a literal.
title :: Text -> Title
title = either (error . T.unpack) id . parseTitle


-- | 2026-12-08, at hours:minutes UTC.
utc :: Int -> Int -> UTCTime
utc hours minutes = UTCTime (fromGregorian 2026 12 8) (fromIntegral $ hours * 3600 + minutes * 60)


-- | A ready pull request by an author at a head, from a branch into main.
pull :: Int -> Text -> PullState -> Sha -> MergeableState -> PullRequest
pull number author state headSha mergeable =
    PullRequest
        { number = PullNumber number
        , state
        , head = PullHead {branch = branch "topic", sha = headSha}
        , base = branch "main"
        , title = "Pull request " <> T.pack (show number)
        , body = "A description."
        , readiness = Ready
        , mergeable
        , author = login author
        , url = Url $ "https://github.test/example-org/example-repo/pull/" <> T.pack (show number)
        }


-- | An open pull request by @example-user@ from the branch at the commit
-- into main, at the readiness, with the title and the body; its
-- mergeable state not computed, as a fresh one's is.
pullFrom :: Int -> Branch -> Sha -> Readiness -> Text -> Text -> PullRequest
pullFrom number headBranch headSha readiness titleText body =
    PullRequest
        { number = PullNumber number
        , state = Open
        , head = PullHead {branch = headBranch, sha = headSha}
        , base = branch "main"
        , title = titleText
        , body
        , readiness
        , mergeable = MergeableUnknown
        , author = login "example-user"
        , url = Url $ pullPage number
        }


-- | A file a pull request changes: its path, its status, and the lines
-- it added and deleted.
pullFile :: Text -> FileStatus -> Int -> Int -> PullFile
pullFile path status additions deletions = PullFile {path = Path path, status, additions, deletions}


-- | A private term from its spelling.
term :: Text -> Term
term = either (error . T.unpack) id . parseTerm


-- | A scratch pattern from its source.
scratchPattern :: Text -> ScratchPattern
scratchPattern = either (error . T.unpack) id . parseScratchPattern


-- | A body file's bytes, as UTF-8.
bodyOnDisk :: Text -> ByteString
bodyOnDisk = TE.encodeUtf8


-- | A body of this many characters on one line, for the size check.
longBody :: Int -> Text
longBody characters = T.replicate characters "x"


-- | The checkout the pr tests hold: at 'root', with the test
-- repository's ssh origin, @HEAD@ on the branch at the commit, and the
-- remote-tracking ref of the branch at that commit (pushed).
prCheckout :: Branch -> Sha -> FakeCheckout
prCheckout current headSha =
    (fakeCheckout root "git@github.test:example-org/example-repo.git" headSha)
        { currentBranch = Just current
        , remoteBranches = Map.fromList [(current, headSha)]
        }


-- | A write GitHub rejected at the path with the status, in the shape
-- the troubleshooting page documents: GitHub's message and its errors.
rejectedWrite :: ApiPath -> Int -> Text -> [RejectedError] -> RejectedWrite
rejectedWrite path status message errors =
    RejectedWrite {path, status, reason = GitHubSaid GitHubSaidData {message, errors}}


-- | An error entry of a rejection carrying its code alone: no message,
-- field or resource.
codedError :: RejectedCode -> RejectedError
codedError code = RejectedError {code, message = Nothing, field = Nothing, resource = Nothing}


-- | GitHub's refusal of the token or the account as a 403 with words:
-- @Resource not accessible by personal access token@, the message the
-- page "Troubleshooting the REST API" names for a token without the
-- permissions a request needs.
challenged :: ApiFailure
challenged =
    Challenged Challenge {how = Forbidden, said = Just "Resource not accessible by personal access token"}


-- | A ready pull request as a search lists it.
summary :: Int -> Text -> PullState -> UTCTime -> PullSummary
summary number author state = summaryWith number author state Ready


-- | A pull request as a search lists it, at the readiness given; its node
-- id is @NODE_@ and its number.
summaryWith :: Int -> Text -> PullState -> Readiness -> UTCTime -> PullSummary
summaryWith number author state readiness updatedAt =
    PullSummary
        { number = PullNumber number
        , nodeId = nodeId $ "NODE_" <> T.pack (show number)
        , title = "Pull request " <> T.pack (show number)
        , state
        , readiness
        , author = login author
        , url = Url $ "https://github.test/example-org/example-repo/pull/" <> T.pack (show number)
        , updatedAt
        }


-- | A comment by the login at the time, with the body, never edited,
-- anchored on pull request 7's page.
comment :: Text -> UTCTime -> Text -> Comment
comment author at body =
    Comment
        { by = login author
        , at
        , updatedAt = at
        , body
        , url = Url "https://github.test/example-org/example-repo/pull/7#discussion_r1000000001"
        }


-- | A review by the login at the time, in the state, with the body, made
-- on the commit, anchored on pull request 7's page.
review :: Text -> UTCTime -> ReviewState -> Text -> Sha -> Review
review author at state body commit =
    Review
        { by = login author
        , at
        , state
        , body
        , commit
        , url = Url "https://github.test/example-org/example-repo/pull/7#pullrequestreview-1000000001"
        }


-- | A review thread on the path at the line, resolved or not, its line
-- current or outdated, with its comments: the root first.
thread :: Text -> LineRef -> ThreadResolution -> LineStanding -> NonEmpty Comment -> ReviewThread
thread path line resolution standing comments =
    ReviewThread {site = CommentSite {path = Path path, line}, resolution, standing, comments}


-- | A pull request's activity from its parts: its number (the title and
-- the url follow it), its state, head and mergeable value, then its
-- comments (newest first by update time, as the query yields them), its
-- reviews, its threads, its timeline items (oldest first) and its
-- checks; ready, from a branch into main. Its merge state follows the
-- mergeable value (@CLEAN@ when mergeable, @DIRTY@ when conflicting,
-- @UNKNOWN@ while not computed); a case wanting @BEHIND@ sets it. Built
-- whole: @comments@, @state@ and @url@ name fields of several activity
-- records, so a record update of those would be ambiguous.
pullActivity
    :: Int
    -> PullState
    -> Sha
    -> MergeableState
    -> [Comment]
    -> [Review]
    -> [ReviewThread]
    -> [TimelineItem]
    -> [Check]
    -> PullActivity
pullActivity number state headSha mergeable comments reviews reviewThreads timeline checks =
    PullActivity
        { title = "Pull request " <> T.pack (show number)
        , state
        , readiness = Ready
        , headSha
        , base = branch "main"
        , mergeable
        , mergeState = case mergeable of
            Mergeable -> MergeClean
            Conflicting -> MergeDirty
            MergeableUnknown -> MergeUnknown
        , url = Url $ pullPage number
        , comments
        , reviews
        , reviewThreads
        , timeline
        , checks
        }


-- | A conversation comment anchored at its own number on pull request
-- 7's page, by the login at the time, with the body, never edited.
conversationComment :: Int -> Text -> UTCTime -> Text -> Comment
conversationComment anchor author at = editedComment anchor author at at


-- | A conversation comment anchored at its own number on pull request
-- 7's page, by the login, created at the first time and last edited at
-- the second, with the body.
editedComment :: Int -> Text -> UTCTime -> UTCTime -> Text -> Comment
editedComment anchor author at updatedAt body =
    Comment {by = login author, at, updatedAt, body, url = Url $ pullPage 7 <> "#issuecomment-" <> T.pack (show anchor)}


-- | A line comment anchored at its own number on pull request 7's page,
-- by the login at the time, with the body, never edited.
threadComment :: Int -> Text -> UTCTime -> Text -> Comment
threadComment anchor author at body =
    Comment {by = login author, at, updatedAt = at, body, url = Url $ pullPage 7 <> "#discussion_r" <> anchorText}
  where
    anchorText = T.pack $ show anchor


-- | A review anchored at its own number on pull request 7's page, by the
-- login at the time, in the state, with the body, made on the commit.
reviewNumbered :: Int -> Text -> UTCTime -> ReviewState -> Text -> Sha -> Review
reviewNumbered anchor author at state body commit =
    Review
        { by = login author
        , at
        , state
        , body
        , commit
        , url = Url $ pullPage 7 <> "#pullrequestreview-" <> T.pack (show anchor)
        }


-- | A commit of the head on the timeline, at its committed date.
committed :: Sha -> UTCTime -> TimelineItem
committed sha at = TimelineItem {at, event = Committed sha}


-- | A force push of the head on the timeline, by the login at the time,
-- from one commit to another.
forcePushed :: Text -> UTCTime -> Sha -> Sha -> TimelineItem
forcePushed author at from to = TimelineItem {at, event = ForcePushed ForcePush {by = login author, from, to}}


-- | A closing on the timeline, by the login at the time.
closing :: Text -> UTCTime -> TimelineItem
closing author at = TimelineItem {at, event = ClosedBy $ login author}


-- | A merging on the timeline, by the login at the time.
merging :: Text -> UTCTime -> TimelineItem
merging author at = TimelineItem {at, event = MergedBy $ login author}


-- | A reopening on the timeline, by the login at the time.
reopening :: Text -> UTCTime -> TimelineItem
reopening author at = TimelineItem {at, event = ReopenedBy $ login author}


-- | A pull request's page on the test host.
pullPage :: Int -> Text
pullPage number = "https://github.test/example-org/example-repo/pull/" <> T.pack (show number)


-- | A job behind a check run: the job's id, its run's id and the run's
-- attempt.
jobRef :: Int -> Int -> Int -> JobRef
jobRef jobId runId attempt = JobRef {jobId = JobId jobId, runId = RunId runId, attempt = RunAttempt attempt}


-- | A check run on the rollup: its name, whether it is required, its
-- progress and the job behind it (none for an app's check), with a
-- details page on run 10000000200's job of that name.
checkRun :: Text -> Requirement -> CheckRunProgress -> Maybe JobRef -> Check
checkRun name requirement progress held =
    Check
        { name = CheckName name
        , facts = FromCheckRun CheckRunFacts {progress, job = held}
        , requirement
        , url = Just $ Url $ "https://github.test/example-org/example-repo/actions/runs/10000000200/job/" <> name
        }


-- | A status context on the rollup: its name, whether it is required and
-- its state, with no target url.
statusContext :: Text -> Requirement -> CommitStatus -> Check
statusContext name requirement state =
    Check {name = CheckName name, facts = FromStatusContext state, requirement, url = Nothing}


-- | A step of a job: its name and its progress.
step :: Text -> CheckRunProgress -> Step
step name progress = Step {name = StepName name, progress}


-- | A job of run 10000000200 at attempt 1: its id, its name, its
-- progress and its steps, on the runner @example-runner@ with the label
-- @example-large@ ('jobInRun').
job :: Int -> Text -> CheckRunProgress -> [Step] -> Job
job = jobInRun 10000000200


-- | A job of the run at attempt 1: the run's id, the job's id, its name,
-- its progress and its steps, on the runner @example-runner@ with the
-- label @example-large@.
jobInRun :: Int -> Int -> Text -> CheckRunProgress -> [Step] -> Job
jobInRun runId jobId name progress steps =
    Job
        { jobId = JobId jobId
        , name = JobName name
        , runId = RunId runId
        , attempt = RunAttempt 1
        , progress
        , steps
        , runner = Runner {name = Just "example-runner", labels = ["example-large"]}
        }


-- | A run of the workflow 4000001: its id, its attempt and its progress.
workflowRun :: Int -> Int -> CheckRunProgress -> WorkflowRun
workflowRun runId attempt progress =
    WorkflowRun {runId = RunId runId, attempt = RunAttempt attempt, workflowId = WorkflowId 4000001, progress}


-- | A line of a job's log as GitHub writes it: a timestamp at the second
-- given after 08:00:00 on 2026-12-08, then the text.
logLine :: Int -> Text -> Text
logLine second text =
    "2026-12-08T08:" <> two (second `div` 60) <> ":" <> two (second `mod` 60) <> ".0000000Z " <> text
  where
    two number = T.justifyRight 2 '0' $ T.pack $ show number


-- | A classification of job 100000000201, @Build (fast, p0:2)@ of run
-- 10000000200 at attempt 1, in the class given: its failing step @Run
-- the tests@ exited 3, a one-line tail, the base passing, a sibling
-- passing.
classifiedAs :: RedClass -> Classified
classifiedAs redClass =
    Classified
        { job = jobRef 100000000201 10000000200 1
        , jobName = JobName "Build (fast, p0:2)"
        , runner = Runner {name = Just "example-runner", labels = ["example-large"]}
        , failingStep = Just FailingStep {step = StepName "Run the tests", exitCode = Just code3}
        , logTail = Just [logLine 340 "##[error]Process completed with exit code 3."]
        , onBaseBranch = [Pass]
        , siblingsPassed = True
        , redClass
        }


-- | A gate name from a literal.
gateName :: Text -> GateName
gateName = either (error . T.unpack) id . parseGateName


-- | The gate the gate tests name.
demo :: GateName
demo = gateName "demo"


-- | The demo gate's supervisor: pid 7 at ticks 100.
supervisorIdentity :: ProcessIdentity
supervisorIdentity = ProcessIdentity {pid = Pid 7, startTicks = StartTicks 100}


-- | The demo gate's command as a process: pid 8 at ticks 101.
childIdentity :: ProcessIdentity
childIdentity = ProcessIdentity {pid = Pid 8, startTicks = StartTicks 101}


-- | The command the demo gate runs: it prints @hello@ and exits 3.
command :: Argv
command = Argv "sh" ["-c", "echo hello; exit 3"]


-- | The checkout root on the fake machine.
root :: FilePath
root = "/srv/example-repo"


-- | The demo gate's log path: under a @[gate] log-dir@ of @/tmp@, the
-- profile @example@ and the checkout key of 'root'.
logFile :: FilePath
logFile = logPath (LogDir "/tmp") (ProfileName "example") root demo


-- | The demo gate's fresh record: launched at 08:00 over a clean tree
-- under 'supervisorIdentity', the command running as 'childIdentity',
-- its log at 'logFile', not exited.
launched :: Launched
launched =
    Launched
        { name = demo
        , supervisor = supervisorIdentity
        , process = childIdentity
        , cwd = root
        , command
        , logPath = logFile
        , startedAt = utc 8 0
        , tree = Clean
        , exited = Nothing
        }


-- | An earlier launch's record of the demo gate: another supervisor (pid
-- 5) and another child (pid 6), started at 07:00.
stale :: Launched
stale =
    launched
        { supervisor = ProcessIdentity {pid = Pid 5, startTicks = StartTicks 50}
        , process = ProcessIdentity {pid = Pid 6, startTicks = StartTicks 51}
        , startedAt = utc 7 0
        }


-- | Exit code 3.
code3 :: NonZeroExit
code3 = fromMaybe (error "nonzero") $ parseNonZeroExit 3


-- | A file modified in the work tree: @src/a.hs@.
modifiedRow :: StatusRow
modifiedRow = StatusRow {index = Unmodified, workTree = Modified, path = "src/a.hs", renamedFrom = Nothing}


-- | A file renamed in the index: @new.hs@ from @old.hs@.
renamedRow :: StatusRow
renamedRow = StatusRow {index = Renamed, workTree = Unmodified, path = "new.hs", renamedFrom = Just "old.hs"}


-- | A @/proc/<pid>/stat@ line for the pid whose field 22 (the start
-- ticks) is the ticks, the other fields a plain sleeping process's.
statLine :: Int -> Int -> ByteString
statLine pid ticks =
    TE.encodeUtf8 $
        T.pack (show pid) <> " (x) S 1 7 7 0 -1 4194560 0 0 0 0 0 0 0 0 20 0 1 0 " <> T.pack (show ticks) <> " 1000 0\n"


-- | A port from a literal.
port :: Int -> Port
port = either (error . T.unpack) id . parsePort


-- | A socket table's header line, as the kernel prints it.
header :: Text
header = "  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode"


-- | A socket table's row for the local and remote pairs, the state and
-- the inode, the other columns as a plain listener's.
row :: Text -> Text -> Text -> Text -> Text
row local remote state inode =
    "   0: "
        <> local
        <> " "
        <> remote
        <> " "
        <> state
        <> " 00000000:00000000 00:00000000 00000000  1000        0 "
        <> inode
        <> " 1 0000000000000000 100 0 0 10 0"


-- | The unspecified IPv6 address as a socket table spells it: 32 zeros.
anyAddress6 :: Text
anyAddress6 = T.replicate 32 "0"


-- | A model's name from a literal.
modelName :: Text -> ModelName
modelName = ModelName


-- | A model's prices in USD per million tokens: input, cache write,
-- cache read, output.
modelPrices :: Double -> Double -> Double -> Double -> ModelPrices
modelPrices input cacheWrite cacheRead output =
    ModelPrices
        { input = priced input
        , cacheWrite = priced cacheWrite
        , cacheRead = priced cacheRead
        , output = priced output
        }
  where
    priced = either (error . T.unpack) id . parsePrice


-- | The prices the transcript tests run at: @claude-example-5@ at 3,
-- 3.75, 0.3 and 15 USD per million tokens; no row for
-- @claude-example-mini@ (a model with tokens and no row, the WARN case)
-- nor for @\<synthetic\>@ (a model with no tokens, which costs 0 with no
-- row).
transcriptPrices :: Map ModelName ModelPrices
transcriptPrices = Map.fromList [(modelName "claude-example-5", modelPrices 3 3.75 0.3 15)]


-- | Token counts: input, cache write, cache read, output.
tokens :: Int -> Int -> Int -> Int -> Tokens
tokens input cacheWrite cacheRead output = Tokens {input, cacheWrite, cacheRead, output}


-- | A cost from a count of microdollars.
microdollars :: Integer -> Cost
microdollars = Cost . MkFixed


-- | The fake projects dir: @/srv/example/.claude/projects@.
projectsDir :: ProjectsDir
projectsDir = ProjectsDir "/srv/example/.claude/projects"


-- | The project dir the fixture session sits in: the fake checkout
-- 'root' as the harness keys a session's start directory (the rule is
-- 'ProjectsDir''s haddock).
projectDir :: FilePath
projectDir = projectsDir.unProjectsDir </> "-srv-example-repo"


-- | The fixture session's jsonl.
sessionFile :: FilePath
sessionFile = projectDir </> "example-session.jsonl"


-- | The fixture session's subagents dir, beside its jsonl under its
-- base name.
subagentsDir :: FilePath
subagentsDir = projectDir </> "example-session" </> "subagents"


-- | The fixture session's id.
exampleSession :: SessionId
exampleSession = SessionId "example-session"


-- | A turn at the time in the channels, with the text; the channels are
-- the test's own literal, never empty.
turnAt :: UTCTime -> [Channel] -> Text -> Turn
turnAt at channels text = Turn {at, channels = NE.fromList channels, text}


-- | 'utc''s day, 2026-12-08, at hours:minutes:seconds UTC.
clock :: Int -> Int -> Int -> UTCTime
clock hours minutes seconds = addUTCTime (fromIntegral seconds) $ utc hours minutes


-- | The census fixture session's id.
censusSession :: SessionId
censusSession = SessionId "census-session"


-- | The census fixture session's jsonl, beside the example session's.
censusSessionFile :: FilePath
censusSessionFile = projectDir </> "census-session.jsonl"


-- | The census fixture session's one subagent jsonl.
censusSubagentFile :: FilePath
censusSubagentFile = projectDir </> "census-session" </> "subagents" </> "agent-0123456789abcdef2.jsonl"


-- | The fake notes root: @/srv/example/notes@.
notesRoot :: NotesRoot
notesRoot = NotesRoot "/srv/example/notes"


-- | A @[census]@ table over 'notesRoot' with one profile row,
-- @make-check@ (@(^|[;&| ])make check@, its logic in @Makefile@), and
-- one @skip-dirs@ pattern, @snapshot@.
censusProfile :: CensusProfile
censusProfile =
    CensusProfile
        { notesRoot
        , procedures =
            Map.fromList [(ProcedureName "make-check", makeCheck)]
        , skipDirs = [compiled "snapshot"]
        }
  where
    makeCheck = Procedure {commandPattern = compiled "(^|[;&| ])make check", logic = "Makefile"}
    compiled = either (error . T.unpack) id . parsePattern


-- | Generated gate names: a 'word', which starts with a letter or digit.
gateNames :: Gen GateName
gateNames = gateName . T.pack <$> word


-- | Generated times in December 2026, to the millisecond.
times :: Gen UTCTime
times = do
    day <- fromGregorian 2026 12 <$> Gen.int (Range.linear 1 28)
    milliseconds <- Gen.int (Range.linear 0 86399999)
    pure $ UTCTime day $ fromIntegral milliseconds / 1000


-- | A word of letters, digits, dots, dashes and underscores, starting
-- with a letter or digit: a gate name, and safe as a flag's value.
word :: Gen String
word = (:) <$> Gen.alphaNum <*> Gen.string (Range.linear 0 12) (Gen.element $ ['a' .. 'z'] <> ['0' .. '9'] <> "._-")
