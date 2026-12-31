{- | The renderers: the first line is the verdict (classify's, its count
line), the tool's own lines are ASCII (a line it echoes keeps its
characters; a control that would break it is shown as @?@), except a
next command, which keeps every character since it runs as is; the
columns align, every skip reason and
failure reason renders through the doctor renderer, every liveness through the
gate renderers, the process listing's counts and columns through the ps
renderer, the scan report's verdict, hit lines, scratch lines and
allow lines through the scan renderer, each kind padded apart, with the
missing-merge-base clause and the fetch line, which @scan@ and @pr open@
print from one builder; and a stop line has the one form
every command uses, with its next command on its own line and an
expected fragment per constructor (the @mutate@ stops' whole lines are
"AgentSessionTools.MutateTest"'s).
-}
module AgentSessionTools.RenderTest
    ( tests
    ) where

import Data.Foldable (for_)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.List qualified as List
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Assert
    ( assertContains
    , assertLastLine
    , assertNotContains
    , assertPlainAscii
    , assertVerdictAscii
    )
import AgentSessionTools.Build
    ( branch
    , challenged
    , code3
    , codedError
    , demo
    , fullSha
    , gateName
    , launched
    , modifiedRow
    , port
    , projectDir
    , projectsDir
    , rejectedWrite
    , renamedRow
    , repository
    , scratchPattern
    , supervisorIdentity
    , term
    )
import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , ClassifyError (..)
    , ForbiddenClass (..)
    , RerunError (..)
    , RerunRefusal (..)
    , StatusCommandError (..)
    )
import AgentSessionTools.Checks.Types (MissingEvidence (..))
import AgentSessionTools.Cli.Types (CommandLineError (..))
import AgentSessionTools.Commit.Types (CommitError (..), CommitRefusal (..), RenameHalfData (..), TermOnLine (..))
import AgentSessionTools.Doctor
    ( DoctorCheck (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , DoctorLine (..)
    , DoctorReport (..)
    , ProgramExitedData (..)
    , Ran (..)
    , Result (..)
    , SkipReason (..)
    , Spent (..)
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Gate
    ( Forgotten (..)
    , GateError (..)
    , GateErrorKind (..)
    , GateLogReport (..)
    , GateStatusLine (..)
    , GateStatusReport (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , LaunchRefusal (..)
    , Launched (..)
    , Liveness (..)
    , LogUnreadableData (..)
    , NamedGate (..)
    , NamedGateRefusal (..)
    , ProcessStanding (..)
    , RecordNotWrittenData (..)
    , SupervisorError (..)
    , TreeState (..)
    , Waited (..)
    )
import AgentSessionTools.Git
    ( BaseRef (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , InProgress (..)
    , StatusLetter (..)
    , StatusRow (..)
    , TrackedKind (..)
    )
import AgentSessionTools.GitHub.Checks (CheckName (..), JobName (..), RunAttempt (..), RunId (..))
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , PagingProblem (..)
    , RejectedCode (..)
    , RejectedError (..)
    , TransportProblem (..)
    )
import AgentSessionTools.GitHub.Types (NextCommand (..), PullNumber (..), Seconds (..), Sha (..), parseNonZeroExit)
import AgentSessionTools.GitNextCommand (fetchBaseNext)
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
import AgentSessionTools.Private (Hit (..))
import AgentSessionTools.Process
    ( Argv (..)
    , LogFileUnopenedData (..)
    , Pid (..)
    , ProcessFailure (..)
    , ProcessIdentity (..)
    , ProgramNotStartedData (..)
    , StartTicks (..)
    )
import AgentSessionTools.Profile
    ( OriginHasNoProfileData (..)
    , ProfileError (..)
    , ProfileInvalidData (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileTableAbsentData (..)
    , ProfileUnreadableData (..)
    , ProfilesUnlistedData (..)
    )
import AgentSessionTools.Ps (PsError (..), PsReport (..), RunningProcess (..))
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , PullAlreadyOpenData (..)
    , ReadBackField (..)
    , ReadyRefusal (..)
    , SavedBodyStanding (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , readBackFieldName
    )
import AgentSessionTools.Render
    ( Stop (..)
    , checkoutStop
    , checksClassifyStop
    , checksRerunRefusalStop
    , checksRerunStop
    , checksStatusStop
    , commitRefusalStops
    , commitStop
    , encodeReport
    , gateErrorStop
    , launchRefusalStop
    , mutateRefusalStops
    , mutateStop
    , namedGateRefusalStop
    , profileStop
    , psStop
    , pullBodyRefusalStops
    , pullOpenRefusalStops
    , pullReadyRefusalStop
    , pullStop
    , renderDoctor
    , renderForgotten
    , renderGateLog
    , renderGateStatus
    , renderLaunched
    , renderPs
    , renderScan
    , renderStop
    , renderStops
    , renderWaited
    , scanStops
    , supervisorErrorStop
    , threadsStop
    , tokenStop
    , transcriptStop
    , usageStop
    , watchStop
    )
import AgentSessionTools.Scan
    ( AllowPathNotAFile (..)
    , AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , MergeBaseLookup (..)
    , MergeBaseMissingData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanReport (..)
    , ScratchCheck (..)
    )
import AgentSessionTools.ScratchFiles (ScratchFile (..))
import AgentSessionTools.State (StateFailure (..), StateProblem (..))
import AgentSessionTools.Threads (ThreadsError (..))
import AgentSessionTools.Token (TokenError (..))
import AgentSessionTools.Transcript.Failure
    ( LineNotUtf8Data (..)
    , LineUndecodableData (..)
    , ProjectsDirUnlistedData (..)
    , ProjectsPathUnreadData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptError (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    )
import AgentSessionTools.Transcript.Types (SessionId (..), SessionRef (..))
import AgentSessionTools.Watch.Types (ActivityUnreadData (..), WatchError (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Render"
        [ testGroup "the reports" reportTests
        , testGroup "the gate reports" gateReportTests
        , testGroup "the stop lines" stopTests
        ]


-- | The doctor, scan and ps renderers, and the JSON form.
reportTests :: [TestTree]
reportTests =
    [ testCase "doctor: the verdict first, then one aligned ASCII line per check: its mark, where, cost, finding" $ do
        let text = renderDoctor mixed
            lines' = T.lines text
        assertPlainAscii text
        take 1 lines' @?= ["FAIL: 1 check broken, 3 checks passed, 3 checks skipped"]
        length lines' @?= 8
        map (T.take 4) (drop 1 lines') @?= ["OK  ", "SKIP", "FAIL", "SKIP", "OK  ", "OK  ", "SKIP"]
        length (List.nub $ map (T.length . fst . T.breakOn " ms  ") (drop 1 lines')) @?= 1
        assertContains "profile matches origin" text
        assertContains "github" text
        assertContains "gh is not logged in; next: gh auth login --hostname github.com" text
        assertContains "skipped: no profile for this origin" text
        assertContains "git version 2.49.0" text
        assertContains "gate log dir writable   local        0 ms  skipped: no profile for this origin" text
        T.takeWhile (/= '\n') (renderDoctor DoctorReport {lines = take 1 mixed.lines}) @?= "OK: 1 check passed"
    , testCase "doctor: every check renders as its own words in the check column, by enumeration" $ do
        let report = DoctorReport [DoctorLine check Local (Milliseconds 0) Ok Nothing | check <- [minBound .. maxBound]]
        -- The check column follows the 6-wide mark and is 24 wide (the renderer's widths).
        map (T.strip . T.take 24 . T.drop 6) (drop 1 $ T.lines $ renderDoctor report)
            @?= [ "profile matches origin"
                , "gh logged in"
                , "token readable"
                , "state dir writable"
                , "git present"
                , "gh present"
                , "gate log dir writable"
                ]
    , testCase "doctor: every skip reason and every failure reason renders as its own words, by enumeration" $ do
        -- The check is a carrier: every reason rides a state dir line, so one report shows each reason's
        -- words; the words are pinned whole, so a dropped word fails.
        let carrier result = DoctorLine StateDirWritable Local (Milliseconds 0) result Nothing
            next = NextCommand "agent-session-tools doctor"
            report = DoctorReport $ map (carrier . Skip) [minBound .. maxBound] <> map (carrier . broken) everyReason
            broken reason = Broken $ DoctorFailure reason next
            text = renderDoctor report
            skips =
                map
                    ("skipped: " <>)
                    [ "no profile for this origin"
                    , "gh is missing"
                    , "gh could not start"
                    , "git is missing"
                    , "the profile line is broken"
                    , "the profile has no [gate] table"
                    ]
            failures =
                map
                    (<> "; next: agent-session-tools doctor")
                    [ "no profile matches origin git@github.com:example-org/example-repo.git"
                    , "the origin could not be read: git exited 128 finding the checkout root: fatal: not a repository"
                    , "gh is not logged in"
                    , "gh printed no token"
                    , "not writable: /state/x"
                    , "git is not installed or not on the PATH"
                    , "gh --version exited 3: boom"
                    , "gh could not be started: a fault"
                    ]
        assertPlainAscii text
        map detailOf (drop 1 $ T.lines text) @?= skips <> failures
    , testCase
        ( "doctor: a control character in a note, or in a reason's dir, origin or program line, becomes ?;"
            <> " the next command keeps every character, so it runs as it is"
        )
        $ do
            -- A carriage return and a colour escape in the note: each control is shown as ?, so the ESC does not
            -- reach the output.
            let noted = DoctorLine StateDirWritable Local (Milliseconds 0) Ok (Just "/state/a\rb\ESC[0m")
                -- A carriage return and a newline in the dir: the reason shows each as ?, the next command keeps both.
                refused =
                    DoctorLine
                        GateLogDirWritable
                        Local
                        (Milliseconds 0)
                        (Broken $ DoctorFailure (DirNotWritable "/tmp/a\r\nb") (NextCommand "chmod u+wx '/tmp/a\r\nb'"))
                        Nothing
                unmatched =
                    DoctorLine
                        ProfileMatchesOrigin
                        Local
                        (Milliseconds 0)
                        (Broken $ DoctorFailure (OriginMatchesNoProfile "git@example.com:a\rb.git") next)
                        Nothing
                -- A --version that writes a colour escape to stderr: the escape's ESC folds, its letters stay.
                exited =
                    DoctorLine
                        GhPresent
                        Local
                        (Milliseconds 0)
                        (Broken $ DoctorFailure (ProgramExited exitedData) next)
                        Nothing
                exitedData = ProgramExitedData {program = "gh", code = code3, line = "\ESC[31mboom"}
                next = NextCommand "agent-session-tools doctor"
                text = renderDoctor $ DoctorReport [noted, unmatched, exited]
                refusedText = renderDoctor $ DoctorReport [refused]
            map detailOf (drop 1 $ T.lines text)
                @?= [ "/state/a?b?[0m"
                    , "no profile matches origin git@example.com:a?b.git; next: agent-session-tools doctor"
                    , "gh --version exited 3: ?[31mboom; next: agent-session-tools doctor"
                    ]
            -- The next command's newline splits its line where it prints, so the refused line is read from after
            -- its cost column to the text's end: the detail, the next command whole and the line end after it.
            detailOf refusedText @?= "not writable: /tmp/a??b; next: chmod u+wx '/tmp/a\r\nb'\n"
            -- Every line of text (the note, the origin and the program lines) is folded whole, so it is asserted
            -- plain ASCII; the next command in refusedText keeps its controls, so only its verdict line is
            -- asserted ASCII.
            assertPlainAscii text
            assertVerdictAscii refusedText
    , testCase "scan: the verdict first, then one line per hit: its kind, its site and the term as configured" $ do
        let text = renderScan hits
        assertPlainAscii text
        -- The site column is as wide as the widest site, the added line's.
        let column site = T.justifyLeft (T.length $ aSha.unSha <> ":src/b.hs:7") ' ' site <> "  "
        T.lines text
            @?= [ "FAIL: 3 private term hits in 3 files and 2 commits (1 binary file skipped)"
                , "file    " <> column "src/a.hs:12" <> "secret-host"
                , "commit  " <> column (aSha.unSha <> ":3") <> "Private/"
                , "added   " <> column (aSha.unSha <> ":src/b.hs:7") <> "secret-host"
                ]
        T.takeWhile (/= '\n') (renderScan hits {hits = [], binariesSkipped = 0})
            @?= "OK: no private term in 3 files and 2 commits"
    , testCase "scan: after the hits, one line per allow entry: its files, its term and how many hits it allowed" $ do
        let allowedReport =
                hits
                    { hits = take 1 hits.hits
                    , allowed =
                        [ AllowedHits {term = term "Private/", paths = "pkg/a.cabal" :| [], hitsAllowed = 1}
                        , -- An entry that allowed nothing still prints its line, with 0.
                          AllowedHits
                            { term = term "me@example.org"
                            , paths = "a.txt" :| ["docs/long.md"]
                            , hitsAllowed = 0
                            }
                        , AllowedHits {term = term "other", paths = "b.txt" :| [], hitsAllowed = 2}
                        ]
                    }
            text = renderScan allowedReport
        assertPlainAscii text
        -- The allowed lines' files column is as wide as the widest files list and the term column as wide as
        -- the widest term, both the middle entry's (so a renderer padding to the first entry's or to the
        -- last entry's fails here), so the counts align.
        let column files = T.justifyLeft (T.length "a.txt, docs/long.md") ' ' files <> "  "
        -- The verdict counts the entries' hits (1 + 0 + 2) before the files and commits.
        T.lines text
            @?= [ "FAIL: 1 private term hit, plus 3 allowed, in 3 files and 2 commits (1 binary file skipped)"
                , "file    src/a.hs:12  secret-host"
                , "allowed " <> column "pkg/a.cabal" <> "Private/        1 hit"
                , "allowed " <> column "a.txt, docs/long.md" <> "me@example.org  0 hits"
                , "allowed " <> column "b.txt" <> "other           2 hits"
                ]
    , testCase
        ( "scan: when the entries allowed hits, the verdict says all allowed on OK and plus N allowed on FAIL;"
            <> " at 0 it names no allowed count"
        )
        $ do
            let firstEntry number =
                    AllowedHits {term = term "me@example.org", paths = "pkg/a.cabal" :| [], hitsAllowed = number}
                secondEntry number =
                    AllowedHits {term = term "Private/", paths = "a.txt" :| [], hitsAllowed = number}
                verdictOf report = T.takeWhile (/= '\n') $ renderScan report
            -- Two entries that allowed nothing: the bare verdict, on FAIL and on OK alike.
            verdictOf hits {allowed = [firstEntry 0, secondEntry 0]}
                @?= "FAIL: 3 private term hits in 3 files and 2 commits (1 binary file skipped)"
            verdictOf hits {hits = [], allowed = [firstEntry 0, secondEntry 0]}
                @?= "OK: no private term in 3 files and 2 commits (1 binary file skipped)"
            -- On FAIL the entries' sum is counted apart from the hits listed ("plus N allowed"); on OK every
            -- hit was allowed, so the sum is the hit count and "all allowed" says so. The verdict never says
            -- "no private term" then.
            verdictOf hits {allowed = [firstEntry 1, secondEntry 0]}
                @?= "FAIL: 3 private term hits, plus 1 allowed, in 3 files and 2 commits (1 binary file skipped)"
            verdictOf hits {hits = [], allowed = [firstEntry 2, secondEntry 1]}
                @?= "OK: 3 private term hits, all allowed, in 3 files and 2 commits (1 binary file skipped)"
            verdictOf hits {hits = [], allowed = [firstEntry 1, secondEntry 0]}
                @?= "OK: 1 private term hit, all allowed, in 3 files and 2 commits (1 binary file skipped)"
    , testCase "scan: a control or a line separator in a hit's site, an allow path or a term is shown as ?" $ do
        let broken = term "me\ESC[31m@example.org"
            folded =
                hits
                    { hits = [PrivateTermHit (InFile $ InFileData "src/a\rb.hs" 1) broken]
                    , allowed = [AllowedHits {term = broken, paths = "pkg/a\x2028\&b.cabal" :| [], hitsAllowed = 1}]
                    }
            text = renderScan folded
        assertPlainAscii text
        T.lines text
            @?= [ "FAIL: 1 private term hit, plus 1 allowed, in 3 files and 2 commits (1 binary file skipped)"
                , "file    src/a?b.hs:1  me?[31m@example.org"
                , "allowed pkg/a?b.cabal  me?[31m@example.org  1 hit"
                ]
    , testCase "scan: a tab and an accented letter in an allow path and in a term come out unchanged" $ do
        let kept = term "me\tcaf\x00e9@example.org"
            entry = AllowedHits {term = kept, paths = "pkg/caf\x00e9\tb.cabal" :| [], hitsAllowed = 1}
            text = renderScan hits {hits = [], allowed = [entry]}
        assertVerdictAscii text
        T.lines text
            @?= [ "OK: 1 private term hit, all allowed, in 3 files and 2 commits (1 binary file skipped)"
                , "allowed pkg/caf\x00e9\tb.cabal  me\tcaf\x00e9@example.org  1 hit"
                ]
    , testCase
        ( "scan: a scratch file makes the verdict FAIL with the count of scratch files before the terms clause,"
            <> " one aligned scratch line each after the hits and before the allowed lines"
        )
        $ do
            let scratchFile path source = ScratchFile {path, matchedBy = scratchPattern source}
                found = [scratchFile "msg2.txt" "msg*.txt", scratchFile "docs/review.diff" "review.diff"]
                entry = AllowedHits {term = term "Private/", paths = "a.txt" :| [], hitsAllowed = 1}
                verdictOf report = T.takeWhile (/= '\n') $ renderScan report
                column path = T.justifyLeft (T.length "docs/review.diff") ' ' path <> "  "
            T.lines (renderScan hits {hits = take 1 hits.hits, allowed = [entry], scratchFiles = found})
                @?= [ "FAIL: 2 scratch files added by the branch; 1 private term hit, plus 1 allowed, in 3 files"
                        <> " and 2 commits (1 binary file skipped)"
                    , "file    src/a.hs:12  secret-host"
                    , "scratch " <> column "msg2.txt" <> "msg*.txt"
                    , "scratch " <> column "docs/review.diff" <> "review.diff"
                    , "allowed a.txt  Private/  1 hit"
                    ]
            -- With no hit the scratch file alone fails the verdict, the terms clause as it reads on OK.
            verdictOf hits {hits = [], binariesSkipped = 0, scratchFiles = take 1 found}
                @?= "FAIL: 1 scratch file added by the branch; no private term in 3 files and 2 commits"
            verdictOf hits {hits = [], binariesSkipped = 0, allowed = [entry], scratchFiles = take 1 found}
                @?= "FAIL: 1 scratch file added by the branch; 1 private term hit, all allowed, in 3 files and 2"
                    <> " commits"
            -- A control character in a scratch path or in a pattern is shown as ?; the verdict stays ASCII.
            let folded = renderScan hits {hits = [], scratchFiles = [scratchFile "msg\r2.txt" "msg*.txt"]}
            assertPlainAscii folded
            T.lines folded !! 1 @?= "scratch msg?2.txt  msg*.txt"
            let foldedPattern = renderScan hits {hits = [], scratchFiles = [scratchFile "msg.txt" "msg\ESC*.txt"]}
            assertPlainAscii foldedPattern
            assertEqual "the pattern's control shown as ?" "scratch msg.txt  msg?*.txt" (T.lines foldedPattern !! 1)
    , testCase "scan: a hit line's padding depends on the hit sites alone, however long an allow entry's path list" $ do
        let long = "pkg/a.cabal" :| ["pkg/b.cabal", "docs/a-long-file-name.md"]
            entry = AllowedHits {term = term "me@example.org", paths = long, hitsAllowed = 1}
        T.lines (renderScan hits {hits = take 1 hits.hits, allowed = [entry]})
            @?= [ "FAIL: 1 private term hit, plus 1 allowed, in 3 files and 2 commits (1 binary file skipped)"
                , "file    src/a.hs:12  secret-host"
                , "allowed pkg/a.cabal, pkg/b.cabal, docs/a-long-file-name.md  me@example.org  1 hit"
                ]
    , testCase
        ( "scan: with no merge base the verdict ends with the clause naming the ref and, when the scratch check"
            <> " ran, with \"and every file of HEAD counted as added\" after it, under OK and FAIL and with a scratch"
            <> " file, the marker decided by the hits and the scratch files as with a merge base; a branch base's"
            <> " fetch is the last line, after the allowed lines"
        )
        $ do
            let clause ref =
                    "; no merge base with " <> ref <> " here, so the commits HEAD reaches in this clone were scanned"
                missing scratchCheck fetch ref =
                    MergeBaseMissing MergeBaseMissingData {ref = BaseRef ref, scratchCheck, fetch}
                -- The scratch check ran on the branch base's report and not on origin/HEAD's.
                onBranch = missing ScratchCheckRan (Just $ fetchBaseNext "/w/my repo" $ branch "main") "origin/main"
                onHead = missing NoScratchPattern Nothing "origin/HEAD"
                entry = AllowedHits {term = term "Private/", paths = "a.txt" :| [], hitsAllowed = 1}
                found = [ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"}]
                verdictOf report = T.takeWhile (/= '\n') $ renderScan report
                full = hits {hits = take 1 hits.hits, allowed = [entry], scratchFiles = found, mergeBase = onBranch}
            T.lines (renderScan full)
                @?= [ "FAIL: 1 scratch file added by the branch; 1 private term hit, plus 1 allowed, in 3 files and 2"
                        <> " commits (1 binary file skipped)"
                        <> clause "origin/main"
                        <> " and every file of HEAD counted as added"
                    , "file    src/a.hs:12  secret-host"
                    , "scratch msg2.txt  msg*.txt"
                    , "allowed a.txt  Private/  1 hit"
                    , "next: git -C '/w/my repo' fetch --deepen=2147483647 origin"
                        <> " '+refs/heads/main:refs/remotes/origin/main'"
                    ]
            verdictOf hits {hits = [], binariesSkipped = 0, mergeBase = onHead}
                @?= "OK: no private term in 3 files and 2 commits" <> clause "origin/HEAD"
            verdictOf hits {binariesSkipped = 0, mergeBase = onHead}
                @?= "FAIL: 3 private term hits in 3 files and 2 commits" <> clause "origin/HEAD"
            -- origin/HEAD names no branch to fetch, so the clause stands alone.
            assertNotContains "next:" $ renderScan hits {mergeBase = onHead}
            -- A control in the ref, which the profile gives, is shown as ?; the verdict stays ASCII.
            let folded = renderScan hits {hits = [], mergeBase = missing NoScratchPattern Nothing "origin/a\rb"}
            assertVerdictAscii folded
            assertContains (clause "origin/a?b") folded
    , testCase "scan: the fetch line is pr open's, from one builder, the root and the base quoted alike" $ do
        let root = "/w/it's here"
            base = branch "it's"
            fetch = Just $ fetchBaseNext root base
            missing = MergeBaseMissingData {ref = BaseRef "x", scratchCheck = NoScratchPattern, fetch}
            scanText = renderScan hits {mergeBase = MergeBaseMissing missing}
            openText = renderStops $ pullOpenRefusalStops "pr open" Nothing "/b.md" root $ NoMergeBase base :| []
            expected =
                "next: git -C '/w/it'\\''s here' fetch --deepen=2147483647 origin"
                    <> " '+refs/heads/it'\\''s:refs/remotes/origin/it'\\''s'"
            lastLine = take 1 . reverse . T.lines
        assertEqual "scan's fetch line" [expected] $ lastLine scanText
        assertEqual "pr open's fetch line" [expected] $ lastLine openText
    , testCase "ps: the verdict with the counts, then one aligned line per process: pid, the ports or -, the argv" $ do
        let text = renderPs listing
        assertVerdictAscii text
        T.lines text
            @?= [ "OK: 2 processes under /srv/example-repo, 3 could not be read"
                , "70     8080,9090  sh -c exec sleep 30"
                , "12345  -          sleep 30"
                ]
        T.takeWhile (/= '\n') (renderPs listing {processes = [], unreadable = 0})
            @?= "OK: 0 processes under /srv/example-repo"
        T.takeWhile (/= '\n') (renderPs listing {processes = take 1 listing.processes, unreadable = 0})
            @?= "OK: 1 process under /srv/example-repo"
    , testCase "a report's JSON form is one line ending in a newline" $ do
        let text = encodeReport hits
        T.count "\n" text @?= 1
        T.last text @?= '\n'
        assertContains "\"filesScanned\":3" text
    ]
  where
    -- What a doctor line found: the text after its cost column.
    detailOf = T.drop (T.length costMark) . snd . T.breakOn costMark
    costMark = " ms  "
    everyReason =
        [ OriginMatchesNoProfile "git@github.com:example-org/example-repo.git"
        , OriginUnreadable notARepository
        , NotLoggedIn
        , TokenUnreadable
        , DirNotWritable "/state/x"
        , ProgramMissing "git"
        , ProgramExited ProgramExitedData {program = "gh", code = code3, line = "boom"}
        , ProgramNotStartable ProgramNotStartedData {program = "gh", why = "a fault"}
        ]


-- | The gate renderers.
gateReportTests :: [TestTree]
gateReportTests =
    [ testCase "launched: one line with the command's pid and the log; a clean tree adds nothing" $ do
        let clean = renderLaunched launched
        assertPlainAscii clean
        clean @?= "launched demo pid=8 log=/tmp/agent-session-tools/example/-srv-example-repo/demo.log\n"
    , testCase
        ( "launched: a dirty tree adds WARN with the row count, then one row per path, its status letters git's"
            <> " and a renamed row ending with the tool's (from OLD) suffix"
        )
        $ do
            let dirty = renderLaunched launched {tree = Dirty [modifiedRow, renamedRow]}
            assertVerdictAscii dirty
            drop 1 (T.lines dirty) @?= ["WARN dirty tree: 2 rows", " M src/a.hs", "R  new.hs (from old.hs)"]
    , testCase "launched: twelve dirty rows show ten and how many more; ten rows show all ten and no more line" $ do
        let twelve = renderLaunched launched {tree = Dirty $ map numberedRow [1 .. 12]}
            ten = renderLaunched launched {tree = Dirty $ map numberedRow [1 .. 10]}
        assertEqual "twelve rows" (["WARN dirty tree: 12 rows"] <> map numberedLine [1 .. 10] <> ["... and 2 more"]) $
            drop 1 (T.lines twelve)
        assertEqual "ten rows" (["WARN dirty tree: 10 rows"] <> map numberedLine [1 .. 10]) $ drop 1 (T.lines ten)
    , testCase "waited: the verdict names the liveness and the elapsed seconds, the tail follows" $ do
        mapM_ (assertVerdictAscii . render) everyLiveness
        T.lines (render Passed) @?= ["OK: demo passed after 12 s", "hello", "EXIT=3"]
        T.lines (render $ Failed code3) @?= ["FAIL: demo failed with exit 3 after 12 s", "hello", "EXIT=3"]
        take 1 (T.lines $ render Vanished)
            @?= ["FAIL: demo vanished after 12 s: its supervisor is gone and the log has no EXIT line"]
    , testCase "waited: a running gate adds the next line, whole, under the profile when one was named" $ do
        T.lines (render Running)
            @?= ["WARN: demo running after 12 s", "hello", "EXIT=3", "next: agent-session-tools gate wait demo"]
        T.lines (renderWaited (Just $ ProfileName "example") $ waitedWith Running ["hello"])
            @?= ["WARN: demo running after 12 s", "hello", "next: agent-session-tools --profile example gate wait demo"]
    , testCase "status: the verdict first, then one line per gate in columns: mark, name, liveness, last line" $ do
        let report =
                GateStatusReport [GateStatusLine demo Passed "EXIT=0", GateStatusLine longer Running "building..."]
            text = renderGateStatus report
        assertVerdictAscii text
        -- Each column is as wide as its widest entry (WARN, longname,
        -- running), two spaces apart; the last line is not padded.
        T.lines text
            @?= [ "WARN: 1 of 2 running"
                , "OK" <> spaces 4 <> "demo" <> spaces 6 <> "passed" <> spaces 3 <> "EXIT=0"
                , "WARN" <> spaces 2 <> "longname" <> spaces 2 <> "running" <> spaces 2 <> "building..."
                ]
        T.lines (renderGateStatus $ GateStatusReport [GateStatusLine demo Passed "EXIT=0"])
            @?= ["OK: 1 gate", "OK  demo  passed  EXIT=0"]
        mapM_
            (\liveness -> assertPlainAscii $ renderGateStatus $ GateStatusReport [GateStatusLine demo liveness ""])
            everyLiveness
    , testCase
        "status: OK with the count when none runs or failed; WARN when any runs; FAIL when any failed and none runs"
        $ do
            assertEqual "no gates" "OK: no gates\n" $ renderGateStatus $ GateStatusReport []
            assertEqual "one passed" "OK: 1 gate" $ verdictOf [Passed]
            assertEqual "two passed" "OK: 2 gates" $ verdictOf [Passed, Passed]
            assertEqual "one failed" "FAIL: 1 of 2 failed" $ verdictOf [Passed, Failed code3]
            assertEqual "one vanished" "FAIL: 1 of 2 failed" $ verdictOf [Passed, Vanished]
            assertEqual "running outranks failed" "WARN: 1 of 3 running" $ verdictOf [Passed, Failed code3, Running]
    , testCase "log: the text as it is" $
        renderGateLog GateLogReport {name = demo, logPath = "/tmp/demo.log", text = "# header\nout\nEXIT=0\n"}
            @?= "# header\nout\nEXIT=0\n"
    , testCase "log: the log's own newlines stay, and a control inside a line becomes ?" $
        renderGateLog GateLogReport {name = demo, logPath = "/tmp/demo.log", text = "hel\rlo\nEXIT=0\n"}
            @?= "hel?lo\nEXIT=0\n"
    , testCase "forgotten: the verdict then one removed line per file" $ do
        let text = renderForgotten Forgotten {name = demo, removed = ["/state/gates/demo.json", "/tmp/demo.log"]}
        assertPlainAscii text
        T.lines text @?= ["OK: demo forgotten", "removed /state/gates/demo.json", "removed /tmp/demo.log"]
    , testCase "an echoed bullet and accent come out unchanged: a tail, a last line, a log, a dirty row, an argv" $ do
        let bullet = "a\x2022\&b" :: Text
            accent = "caf\x00e9" :: Text
            echoed = bullet <> " " <> accent
            tail' = renderWaited Nothing $ waitedWith Passed [echoed]
            status = renderGateStatus $ GateStatusReport [GateStatusLine demo Passed echoed]
            logText = renderGateLog GateLogReport {name = demo, logPath = "/tmp/demo.log", text = echoed <> "\n"}
            dirty = renderLaunched launched {tree = Dirty [rowAt $ T.unpack echoed]}
            argv =
                renderPs listing {processes = [RunningProcess supervisorIdentity (Argv (T.unpack bullet) [accent]) []]}
        -- The verdict, the tool's own line, stays ASCII; the echoed line keeps its characters.
        mapM_ assertVerdictAscii [tail', status, dirty, argv]
        assertEqual "the tail" (Just echoed) $ List.find (== echoed) $ T.lines tail'
        assertContains echoed status
        assertEqual "the log" (echoed <> "\n") logText
        assertContains (" M " <> echoed) dirty
        assertContains echoed argv
    , testCase
        ( "a tab in echoed text stays; a carriage return, DEL, a C1 control, a line separator and a paragraph"
            <> " separator become ?; U+FFFD stays"
        )
        $ do
            -- a<tab>b<cr>c<del>d<NEL>e<LS>f<PS>g<U+FFFD>h: the tab and the
            -- replacement character pass, the five that break or hide a line
            -- fold, at every echo site: a tail, a last line, a log, a dirty
            -- row, an argv.
            let control = "a\tb\rc\x7f\&d\x85\&e\x2028\&f\x2029\&g\xfffd\&h" :: Text
                folded = "a\tb?c?d?e?f?g\xfffd\&h" :: Text
                tail' = renderWaited Nothing $ waitedWith Passed [control]
                status = renderGateStatus $ GateStatusReport [GateStatusLine demo Passed control]
                logText = renderGateLog GateLogReport {name = demo, logPath = "/tmp/demo.log", text = control <> "\n"}
                dirty = renderLaunched launched {tree = Dirty [rowAt $ T.unpack control]}
                argv = renderPs listing {processes = [RunningProcess supervisorIdentity (Argv "sh" [control]) []]}
            mapM_ assertVerdictAscii [tail', status, dirty, argv]
            assertEqual "the tail" (Just folded) $ List.find (== folded) $ T.lines tail'
            assertContains folded status
            assertEqual "the log" (folded <> "\n") logText
            assertContains (" M " <> folded) dirty
            assertContains folded argv
    , testCase "a newline in an echoed tail line, last line, dirty row or argv becomes ?, so each stays one row" $ do
        let broken = "a\nb" :: Text
            folded = "a?b" :: Text
            tail' = renderWaited Nothing $ waitedWith Passed [broken]
            status = renderGateStatus $ GateStatusReport [GateStatusLine demo Passed broken]
            dirty = renderLaunched launched {tree = Dirty [rowAt $ T.unpack broken]}
            argv = renderPs listing {processes = [RunningProcess supervisorIdentity (Argv "sh" ["-c", broken]) []]}
        T.lines tail' @?= ["OK: demo passed after 12 s", folded]
        T.lines status @?= ["OK: 1 gate", "OK  demo  passed  " <> folded]
        drop 1 (T.lines dirty) @?= ["WARN dirty tree: 1 row", " M " <> folded]
        drop 1 (T.lines argv) @?= ["7  -  sh -c " <> folded]
    , testCase "a carriage return in a printed path becomes ?: ps's root, and a forgotten file's path" $ do
        let path = "/srv/a\rb" :: FilePath
            folded = "/srv/a?b" :: Text
        T.takeWhile (/= '\n') (renderPs listing {root = path, unreadable = 0}) @?= "OK: 2 processes under " <> folded
        drop 1 (T.lines $ renderForgotten Forgotten {name = demo, removed = [path]}) @?= ["removed " <> folded]
    ]
  where
    render liveness = renderWaited Nothing $ waitedWith liveness ["hello", "EXIT=3"]
    waitedWith liveness logTail = Waited {name = demo, liveness, elapsed = Seconds 12, logTail}
    verdictOf livenesses =
        T.takeWhile (/= '\n') $
            renderGateStatus $
                GateStatusReport [GateStatusLine demo liveness "" | liveness <- livenesses]
    numberedRow number = rowAt $ "src/" <> show (number :: Int) <> ".hs"
    numberedLine number = " M src/" <> T.pack (show (number :: Int)) <> ".hs"
    rowAt path = StatusRow {index = Unmodified, workTree = Modified, path, renamedFrom = Nothing}
    spaces = (`T.replicate` " ")
    longer = gateName "longname"


-- | One stop builder's case: the stop, the command its line names, and
-- a fragment its line carries.
data StopCase = StopCase
    { stop :: Stop
    -- ^ The stop as its builder made it.
    , command :: Text
    -- ^ The command's words the line names.
    , fragment :: Text
    -- ^ A fragment the line carries: what the constructor says.
    }


-- | The stop lines: the one form, and what each builder's constructor
-- says.
stopTests :: [TestTree]
stopTests =
    [ testCase "a stop line is one line in the one form, then the next command on its own line when there is one" $ do
        renderStop (Stop "scan" "git could not answer" "the checkout" "git exited 128" doctorNext)
            @?= "agent-session-tools: scan: git could not answer (the checkout); git exited 128.\n"
                <> "next: agent-session-tools doctor\n"
        renderStop (Stop "doctor" "no profile named x" "/p" "name a file." Nothing)
            @?= "agent-session-tools: doctor: no profile named x (/p); name a file.\n"
    , testCase "transcript: an id not found names the projects dir, a path its path, a file its kind; no next line" $ do
        T.lines (renderStop $ transcriptStop "transcript usage" projectsDir $ TranscriptNotFound $ ById $ SessionId "s")
            @?= [ "agent-session-tools: transcript usage: no session s (/srv/example/.claude/projects); no s.jsonl"
                    <> " in any directory beneath it; check the id, or give the jsonl's path."
                ]
        T.lines (renderStop $ transcriptStop "transcript turns" projectsDir $ TranscriptNotFound $ ByPath "/x/s.jsonl")
            @?= [ "agent-session-tools: transcript turns: no transcript at the path (/x/s.jsonl); it does not exist;"
                    <> " check the path."
                ]
        T.lines (renderStop $ transcriptStop "transcript usage" projectsDir $ ProjectsDirUnlisted projectsDirMissing)
            @?= [ "agent-session-tools: transcript usage: the profile's [transcript] projects-dir could not be listed"
                    <> " (/srv/example/.claude/projects); it does not exist; check the path."
                ]
        T.lines (renderStop $ transcriptStop "census commands" projectsDir $ ProjectsPathUnread projectsPathRefused)
            @?= [ "agent-session-tools: census commands: a path under the profile's [transcript] projects-dir"
                    <> " could not be read (/srv/example/.claude/projects/-srv-example-repo); permission denied;"
                    <> " check its permissions."
                ]
        T.lines
            (renderStop $ transcriptStop "transcript usage" projectsDir $ TranscriptUnreadable transcriptUndecodable)
            @?= [ "agent-session-tools: transcript usage: the session's jsonl does not decode (/x/s.jsonl); line 3 does"
                    <> " not decode: why."
                ]
        T.lines (renderStop $ transcriptStop "transcript usage" projectsDir $ TranscriptUnreadable transcriptUnread)
            @?= [ "agent-session-tools: transcript usage: a subagent's meta file could not be read"
                    <> " (/x/s/subagents/a.meta.json); permission denied; check its permissions."
                ]
        T.lines (renderStop $ transcriptStop "transcript usage" projectsDir $ SubagentsDirUnlisted subagentsDirRefused)
            @?= [ "agent-session-tools: transcript usage: the subagents dir could not be listed (/x/s/subagents);"
                    <> " permission denied; check its permissions."
                ]
        T.lines (renderStop $ transcriptStop "transcript usage" projectsDir $ TranscriptUnreadable transcriptNotUtf8)
            @?= [ "agent-session-tools: transcript usage: a subagent's jsonl is not UTF-8 (/x/s/subagents/a.jsonl);"
                    <> " line 2 is not UTF-8: its bytes stop being UTF-8 at offset 7."
                ]
        T.lines (renderStop $ transcriptStop "transcript usage" projectsDir $ TranscriptUnreadable transcriptEmpty)
            @?= [ "agent-session-tools: transcript usage: the session's jsonl holds no record (/x/s.jsonl); it holds no"
                    <> " record; a transcript holds at least its first line."
                ]
    , testCase "transcript: each of the session's file kinds has its words in the what, by enumeration" $
        map whatOf [minBound .. maxBound]
            @?= [ "the session's jsonl could not be read"
                , "a subagent's jsonl could not be read"
                , "a subagent's meta file could not be read"
                ]
    , testCase
        ( "a carriage return or a newline in a stop's what, path or why becomes ?; the next command is pinned"
            <> " exact, its newline splitting it where it prints"
        )
        $
        -- Echoed text reaches all three: a profile name as typed, a path, git's
        -- own line. The stop line stays one; the next command is not folded,
        -- since it runs as is, its path quoted whole, so the last path's
        -- newline splits its next line where it prints. Each stop's whole text
        -- is pinned, in one assertion over the four, so a failure shows every
        -- line.
        map
            renderStop
            [ profileStop "doctor" $ ProfileNotFound brokenName
            , checkoutStop "ps" "/tmp/a\rb" notARepository
            , NE.head $ scanStops $ ScanGitFailed $ gitPrinted "fatal: not a\rrepository"
            , gateErrorStop "gate launch" Nothing $ GateError "/a\r\nb" NotRemoved
            ]
            @?= [ T.unlines
                    [ "agent-session-tools: doctor: no profile named x?y (/p); name a .toml file in the directory,"
                        <> " without the extension."
                    ]
                , T.unlines
                    [ "agent-session-tools: ps: the checkout could not be read (/tmp/a?b); git exited 128 finding"
                        <> " the checkout root: fatal: not a repository."
                    , "next: agent-session-tools doctor"
                    ]
                , T.unlines
                    [ "agent-session-tools: scan: git could not answer (the checkout); git printed something"
                        <> " unexpected finding the checkout root: fatal: not a?repository."
                    , "next: agent-session-tools doctor"
                    ]
                , T.unlines
                    [ "agent-session-tools: gate launch: the file is still there after its removal (/a??b);"
                        <> " remove it by hand."
                    , "next: rm -f '/a\r\nb'"
                    ]
                ]
    , testCase "every stop builder's own words are ASCII and in the form, name the command and say what it found" $
        mapM_
            ( \held -> do
                let text = renderStop held.stop
                -- The words before "; the log ends:" are the tool's; what follows is the log's tail, echoed.
                assertPlainAscii $ fst $ T.breakOn "; the log ends:" text
                assertContains ("agent-session-tools: " <> held.command <> ": ") text
                assertContains "); " text
                assertNotContains "..\n" text
                assertContains held.fragment text
            )
            everyStop
    , testCase "the gate stop lines carry the facts: the next command whole, the pid, the wait, the log's tail" $ do
        let running = renderStop $ launchRefusalStop Nothing $ GateStillRunning stillRunning
        assertContains "(supervisor pid 7)" running
        assertContains "next: agent-session-tools gate wait demo\n" running
        let noSuchGate = renderStop $ namedGateRefusalStop "gate log" Nothing $ NoSuchGate namedGate
        assertContains "no gate named demo (/state/gates/demo.json)" noSuchGate
        assertContains "next: agent-session-tools gate status\n" noSuchGate
        let gone = renderStop $ gateErrorStop "gate launch" Nothing $ GateError "/r" $ RecordNotWritten notWritten
        -- The tail's tab is kept and its carriage return folded, as any echoed line's.
        assertContains "supervisor pid 7 exited before writing it; the log ends: # header | sh:\tx: not found?" gone
        assertContains "the record could not be used (/f); the state file does not decode (x)" $
            renderStop $
                gateErrorStop "gate status" Nothing $
                    GateError "/f" $
                        RecordUnreadable $
                            StateUndecodable "x"
        assertContains "(the command); x is not installed" $
            renderStop $
                supervisorErrorStop $
                    CommandNotStarted $
                        ProgramNotFound "x"
    , testCase "a supervisor that wrote no record: a bullet and a tab in the log's tail stay in the stop line" $
        assertContains "; the log ends: a\x2022\&b | c\td.\n" $
            renderStop $
                gateErrorStop "gate launch" Nothing $
                    GateError "/r" $
                        RecordNotWritten $
                            notWrittenWith ["a\x2022\&b", "c\td"]
    , testCase "a supervisor running past the bound without its record: the pid, a second launch refused, next ps" $ do
        let late = renderStop $ gateErrorStop "gate launch" Nothing $ GateError "/r" $ RecordNotWritten stillLive
        assertContains "supervisor pid 7 is still running after 540 s without writing it" late
        assertContains "a second launch is refused while it lives" late
        assertContains "the log is empty" late
        assertContains "next: agent-session-tools ps\n" late
    , testCase "a gate still starting: the supervisor's pid, and ps as the next command (no record for the wait)" $ do
        let text = renderStop $ launchRefusalStop Nothing $ GateStillStarting starting
        assertContains "gate demo is still starting (supervisor pid 7)" text
        assertContains "next: agent-session-tools ps\n" text
    , testCase "forget on a running gate names the supervisor's pid" $
        assertContains "(supervisor pid 7)" $
            renderStop $
                namedGateRefusalStop "gate forget" Nothing $
                    StillRunning stillRunning
    , testCase "forget on a starting gate names the supervisor's pid, and ps as the next command" $ do
        let text = renderStop $ namedGateRefusalStop "gate forget" Nothing $ StillStarting starting
        assertContains "gate demo is still starting (supervisor pid 7)" text
        assertContains "next: agent-session-tools ps\n" text
    , testCase "a log that cannot be read, or is another launch's, names gate forget on the gate as next" $ do
        assertContains "next: agent-session-tools gate forget demo\n" $
            renderStop $
                gateErrorStop "gate wait" Nothing $
                    GateError "/l" $
                        LogUnreadable LogUnreadableData {name = demo, problem = NoPermission}
        assertContains "next: agent-session-tools gate forget demo\n" $
            renderStop $
                gateErrorStop "gate wait" Nothing $
                    GateError "/l" $
                        LogNotThisLaunch demo
    , testCase "a file still there after its removal names rm -f on it, the path quoted so a shell reads it whole" $ do
        assertContains "next: rm -f '/f'\n" $
            renderStop $
                gateErrorStop "gate launch" Nothing $
                    GateError "/f" NotRemoved
        assertContains "next: rm -f '/a'\\''b c'\n" $
            renderStop $
                gateErrorStop "gate launch" Nothing $
                    GateError "/a'b c" NotRemoved
    , testCase "a record that does not decode, or is of a version this tool does not read, names rm -f on it" $ do
        assertContains "next: rm -f '/f'\n" $
            renderStop $
                gateErrorStop "gate wait" Nothing $
                    GateError "/f" $
                        RecordUnreadable $
                            StateUndecodable "x"
        assertContains "next: rm -f '/f'\n" $
            renderStop $
                gateErrorStop "gate wait" Nothing $
                    GateError "/f" $
                        RecordUnreadable $
                            StateUnknownVersion 2
        assertNotContains "next:" $
            renderStop $
                gateErrorStop "gate wait" Nothing $
                    GateError "/f" $
                        RecordUnreadable $
                            StateUnreadable NoPermission
    , testCase "a gate command's next line carries --profile NAME when the run named a profile, and not otherwise" $ do
        let named = Just $ ProfileName "example"
        assertContains "next: agent-session-tools --profile example gate status\n" $
            renderStop $
                namedGateRefusalStop "gate log" named $
                    NoSuchGate namedGate
        assertContains "next: agent-session-tools --profile example gate wait demo\n" $
            renderStop $
                launchRefusalStop named $
                    GateStillRunning stillRunning
        assertContains "next: agent-session-tools --profile example gate forget demo\n" $
            renderStop $
                gateErrorStop "gate wait" named $
                    GateError "/l" $
                        LogNotThisLaunch demo
        assertNotContains "--profile" $ renderStop $ namedGateRefusalStop "gate log" Nothing $ NoSuchGate namedGate
    , testCase "threads: every failure through its stop; doctor is the next command for a refused token alone" $ do
        let table =
                [ (NotFound $ pullPath repository $ PullNumber 8, Nothing)
                , (RateLimited $ Seconds 9, Nothing)
                , (challenged, Just "next: agent-session-tools doctor")
                , (refusedIn Unauthorized Nothing, Just "next: agent-session-tools doctor")
                , (refusedIn GraphQLForbidden Nothing, Just "next: agent-session-tools doctor")
                , (ServerError 502, Nothing)
                , (NoReply ConnectionRefused, Nothing)
                , (Undecodable "field", Nothing)
                , (UnexpectedStatus 302, Nothing)
                , (DownloadFailed 403, Nothing)
                , (PagingBroken EmptyPageWithNext, Nothing)
                , (GraphQLErrors ["x."], Nothing)
                , (Rejected topicRejected, Nothing)
                ]
        mapM_
            ( \(failure, next) ->
                assertEqual (show failure) next $
                    List.find (T.isPrefixOf "next:") $
                        T.lines $
                            renderStop $
                                threadsStopOf Nothing failure
            )
            table
    , testCase "threads: the next command carries --profile NAME quoted, so a name with a space runs as is" $ do
        T.lines (renderStop $ threadsStopOf (Just $ ProfileName "my profile") challenged)
            @?= [ "agent-session-tools: threads: the conversation could not be read (GitHub); "
                    <> "GitHub refused the token or the account (403); GitHub said: Resource not accessible by "
                    <> "personal access token."
                , "next: agent-session-tools --profile 'my profile' doctor"
                ]
        assertContains "next: agent-session-tools --profile 'example' doctor\n" $
            renderStop $
                threadsStopOf exampleProfile challenged
    , testCase "checks: the next commands of the refusals carry the profile and the job quoted; two have none" $ do
        let nextOf refusal =
                List.find (T.isPrefixOf "next:") $
                    T.lines $
                        renderStop $
                            checksRerunRefusalStop exampleProfile (PullNumber 7) shardJob refusal
            classifyAgain =
                Just "next: agent-session-tools --profile 'example' checks classify 7 'Build (fast, p0:2)'"
        nextOf (RunStillInProgress $ RunId 5)
            @?= Just "next: agent-session-tools --profile 'example' watch 7 --wait"
        nextOf (NotClassified shardJob) @?= classifyAgain
        nextOf (AttemptMoved attemptsMoved) @?= classifyAgain
        nextOf (AlreadyRerun AlreadyRerunData {runId = RunId 5, jobName = shardJob}) @?= Nothing
        nextOf (ClassForbids ForbidsOurs) @?= Nothing
        nextOf (ClassForbids ForbidsBaseRed) @?= classifyAgain
        nextOf (ClassForbids $ ForbidsUndecided NoLog) @?= classifyAgain
        assertContains "classified at attempt 1, now at 2" $
            renderStop $
                checksRerunRefusalStop Nothing (PullNumber 7) shardJob $
                    AttemptMoved attemptsMoved
    , testCase "checks: each refusal's site is where its fact was found; an undecided class names what was lacking" $ do
        let siteOf refusal site =
                assertContains (" (" <> site <> "); ") $
                    renderStop $
                        checksRerunRefusalStop Nothing (PullNumber 7) shardJob refusal
        siteOf (RunStillInProgress $ RunId 5) "GitHub"
        siteOf (NotClassified shardJob) "the state file"
        siteOf (AttemptMoved attemptsMoved) "the saved classification and GitHub"
        siteOf (AlreadyRerun AlreadyRerunData {runId = RunId 5, jobName = shardJob}) "the state file"
        siteOf (ClassForbids ForbidsOurs) "the saved classification"
        assertContains "the class of job Build (fast, p0:2) is Undecided: no log (the saved classification)" $
            renderStop $
                checksRerunRefusalStop Nothing (PullNumber 7) shardJob $
                    ClassForbids $
                        ForbidsUndecided NoLog
        assertNotContains "owner" $
            renderStop $
                checksRerunRefusalStop Nothing (PullNumber 7) shardJob $
                    AlreadyRerun AlreadyRerunData {runId = RunId 5, jobName = shardJob}
    , testCase
        "checks: a job named wrongly, or one with no job behind it, names checks status next in both commands"
        $ do
            assertContains "next: agent-session-tools checks status 7\n" $
                renderStop $
                    checksClassifyStop Nothing (PullNumber 7) $
                        ClassifyJobNotOnRollup shardJob
            assertContains "next: agent-session-tools checks status 7\n" $
                renderStop $
                    checksClassifyStop Nothing (PullNumber 7) $
                        ClassifyJobNotRed $
                            CheckName "check"
            assertContains "next: agent-session-tools checks status 7\n" $
                renderStop $
                    checksClassifyStop Nothing (PullNumber 7) $
                        ClassifyNoJobBehind $
                            CheckName "deploy-approval"
            assertContains "next: agent-session-tools checks status 7\n" $
                renderStop $
                    checksRerunStop Nothing (PullNumber 7) $
                        RerunJobNotOnRollup shardJob
            assertContains "next: agent-session-tools checks status 7\n" $
                renderStop $
                    checksRerunStop Nothing (PullNumber 7) $
                        RerunNoJobBehind $
                            CheckName "deploy-approval"
            assertContains "next: rm -f '/s/checks/7.json'\n" $
                renderStop $
                    checksRerunStop Nothing (PullNumber 7) $
                        RerunStateUnusable $
                            StateFailure "/s/checks/7.json" $
                                StateUndecodable "x"
            assertContains "next: agent-session-tools doctor\n" $
                renderStop $
                    checksStatusStop Nothing $
                        StatusRead challenged
    , testCase
        ( "checks: a post GitHub refused with a 403 says the refusal once, GitHub's words ending the why where it"
            <> " gave any, checks status next, never doctor; a refused read names doctor next; a post that could"
            <> " not be made (an unexpected 422) and a record left unwritten after the post print no next line"
        )
        $ do
            let refused =
                    renderStop $
                        checksRerunStop Nothing (PullNumber 7) $
                            RerunPostFailed $
                                refusedIn Forbidden Nothing
                refusedWhat = "agent-session-tools: checks rerun: GitHub refused the rerun (GitHub); "
            -- Without words, the why is the reply and the two refusals the job rerun post's page lists for a
            -- 403, and no other reason.
            T.lines refused
                @?= [ refusedWhat <> "a 403, the token lacks the scope, or the run cannot be re-run."
                    , "next: agent-session-tools checks status 7"
                    ]
            assertNotContains "doctor" refused
            -- GitHub's words, where the 403 carried any, end the why, marked off as GitHub's.
            let saying =
                    renderStop $
                        checksRerunStop Nothing (PullNumber 7) $
                            RerunPostFailed $
                                refusedIn Forbidden $
                                    Just "Resource not accessible by personal access token"
            T.lines saying
                @?= [ refusedWhat
                        <> "a 403, the token lacks the scope, or the run cannot be re-run; GitHub said: Resource not"
                        <> " accessible by personal access token."
                    , "next: agent-session-tools checks status 7"
                    ]
            assertNotContains "doctor" saying
            -- A write's 422 is typed Rejected by the classifier now; an UnexpectedStatus is a post that could not
            -- be made.
            let unprocessable =
                    renderStop $ checksRerunStop Nothing (PullNumber 7) $ RerunPostFailed $ UnexpectedStatus 422
            assertContains "the rerun could not be posted (GitHub); unexpected status 422" unprocessable
            assertNotContains "next:" unprocessable
            assertContains "next: agent-session-tools doctor\n" $
                renderStop $
                    checksRerunStop Nothing (PullNumber 7) $
                        RerunReadFailed challenged
            let unwritten =
                    renderStop $
                        checksRerunStop Nothing (PullNumber 7) $
                            RerunRecordUnwritten $
                                StateFailure "/s/checks/7.json" $
                                    StateUnwritable NoPermission
            assertContains "the rerun posted, and its record could not be written (/s/checks/7.json)" unwritten
            assertContains "a second rerun of the job would stack on it" unwritten
            assertNotContains "next:" unwritten
    , testCase
        ( "checks: a post GitHub refused with a 401 says the refusal once, the token not accepted and GitHub's"
            <> " words its why, doctor next; a GraphQL refusal, which no REST post gets, is pinned so every reply"
            <> " is covered"
        )
        $ do
            let refusedWhat = "agent-session-tools: checks rerun: GitHub refused the rerun (GitHub); "
                unauthorized =
                    renderStop $
                        checksRerunStop exampleProfile (PullNumber 7) $
                            RerunPostFailed $
                                refusedIn Unauthorized $
                                    Just "Bad credentials"
            T.lines unauthorized
                @?= [ refusedWhat <> "a 401, the token was not accepted; GitHub said: Bad credentials."
                    , "next: agent-session-tools --profile 'example' doctor"
                    ]
            assertNotContains "checks status" unauthorized
            assertNotContains "(403)" unauthorized
            -- No REST post gets a GraphQL refusal; its stop is pinned so the sum is covered whole.
            let graphQL =
                    renderStop $
                        checksRerunStop Nothing (PullNumber 7) $
                            RerunPostFailed $
                                refusedIn GraphQLForbidden Nothing
            T.lines graphQL
                @?= [ refusedWhat <> "a GraphQL error typed FORBIDDEN or INSUFFICIENT_SCOPES."
                    , "next: agent-session-tools doctor"
                    ]
    , testCase "checks: a rerun GitHub rejected (a 422, Rejected) names the rejection, checks status next" $ do
        let rejectedRerun =
                renderStop $ checksRerunStop Nothing (PullNumber 7) $ RerunPostFailed $ Rejected topicRejected
        -- The refusal is said once: the what, then GitHub's status and words as the why.
        assertContains
            ( "GitHub refused the rerun (GitHub); a 422: Validation Failed; A pull request already exists for "
                <> "example-org:topic."
            )
            rejectedRerun
        assertNotContains "GitHub refused the write" rejectedRerun
        assertContains "next: agent-session-tools checks status 7\n" rejectedRerun
        assertNotContains "doctor" rejectedRerun
    , testCase "scan: an untracked path in each of two allow entries is two stop lines, in the entries' order" $
        T.lines
            ( renderStops $
                scanStops $
                    AllowPathsNotFiles $
                        notAFile
                            :| [AllowPathNotAFile {term = term "Private/", path = "docs/old.md", kind = Nothing}]
            )
            @?= [ "agent-session-tools: scan: the allow entry for the term me@example.org names a path that"
                    <> " is not a tracked file the scan reads (pkg/gone.cabal); "
                    <> notTrackedWhy
                    <> "."
                , "agent-session-tools: scan: the allow entry for the term Private/ names a path that"
                    <> " is not a tracked file the scan reads (docs/old.md); "
                    <> notTrackedWhy
                    <> "."
                ]
    , testCase "scan: one allow entry naming two untracked paths is two stop lines, one per path, each with its term" $
        T.lines
            ( renderStops $
                scanStops $
                    AllowPathsNotFiles $
                        notAFile :| [notAFileAt "pkg/old.cabal" Nothing]
            )
            @?= [ "agent-session-tools: scan: the allow entry for the term me@example.org names a path that"
                    <> " is not a tracked file the scan reads (pkg/gone.cabal); "
                    <> notTrackedWhy
                    <> "."
                , "agent-session-tools: scan: the allow entry for the term me@example.org names a path that"
                    <> " is not a tracked file the scan reads (pkg/old.cabal); "
                    <> notTrackedWhy
                    <> "."
                ]
    , testCase
        ( "scan: the stop's why names what git tracks at the path (nothing, a submodule), then the fixes"
            <> " that apply"
        )
        $ do
            let stopOf kind = NE.head $ scanStops $ AllowPathsNotFiles $ notAFileOf kind :| []
                whyOf = (.why) . stopOf
            -- Every value of the kind field through the stop builder: Nothing, then each TrackedKind
            -- constructor. A file kind or a link never reaches the stop ('allowEntryMayName'), so its line
            -- names the tool's fault.
            whyOf Nothing @?= notTrackedWhy
            for_ [minBound .. maxBound] $ \tracked ->
                whyOf (Just tracked) @?= case tracked of
                    RegularFile -> toolsFaultWhy
                    ExecutableFile -> toolsFaultWhy
                    SymbolicLink -> toolsFaultWhy
                    Submodule -> submoduleWhy
    , testCase
        ( "pr: several refusals print one line each, the next command on the last alone, under the profile;"
            <> " with a scratch file it is one git rm of every scratch file, with no merge base the fetch of the"
            <> " base, in place of the others"
        )
        $ do
            let refusals =
                    textRefused InTitle (PrivateTermFound hit7)
                        :| [BranchNotPushed notPushed, PullAlreadyOpen $ alreadyOpen6 BodySaved]
                stopLines =
                    NE.toList $ renderStop <$> pullOpenRefusalStops "pr open" exampleProfile "/b.md" "/w/repo" refusals
            length stopLines @?= 3
            map (length . T.lines) stopLines @?= [1, 1, 2]
            assertEqual "the next line" (Just "next: agent-session-tools --profile 'example' pr body 6 '/b.md'") $
                List.find (T.isPrefixOf "next:") $
                    T.lines $
                        last stopLines
            assertNotContains "next:" $ T.concat $ take 2 stopLines
            -- No body of the open pull request saved here: --current is the next command, not FILE.
            assertLastLine "next: agent-session-tools --profile 'example' pr body 6 --current" $
                renderStops $
                    pullOpenRefusalStops "pr open" exampleProfile "/b.md" "/w/repo" $
                        PullAlreadyOpen (alreadyOpen6 NoBodySaved) :| []
            -- A scratch file among the refusals: the next line removes every scratch file from the index, in
            -- order, each path and the root quoted, each path read literally (a name holding * or [ names no
            -- other file), and it wins over the already-open refusal's next command.
            let scratchAdded path = ScratchFileAdded ScratchFile {path, matchedBy = scratchPattern "*.txt"}
                scratchStops =
                    pullOpenRefusalStops "pr open" exampleProfile "/b.md" "/w/my repo" $
                        scratchAdded "msg.txt"
                            :| [PullAlreadyOpen $ alreadyOpen6 BodySaved, scratchAdded "it's.txt"]
                            <> [scratchAdded "*.patch", scratchAdded "a[1].patch"]
            assertLastLine
                ( "next: git -C '/w/my repo' --literal-pathspecs rm --cached --ignore-unmatch -f --"
                    <> " 'msg.txt' 'it'\\''s.txt' '*.patch' 'a[1].patch'"
                )
                $ renderStops scratchStops
            assertEqual "one next line, on the last stop" 1 $
                length $
                    filter (T.isPrefixOf "next:") $
                        T.lines $
                            renderStops scratchStops
            -- No merge base with origin/<base>: the next line fetches the base into origin/<base> and deepens a
            -- shallow clone, in the root, the base only inside the quoted refspec, which begins with +, so one
            -- beginning with - is no option; and it wins over the already-open refusal's next command.
            let fetchStops =
                    pullOpenRefusalStops "pr open" exampleProfile "/b.md" "/w/my repo" $
                        PullAlreadyOpen (alreadyOpen6 BodySaved) :| [NoMergeBase $ branch "-x"]
            assertLastLine
                ( "next: git -C '/w/my repo' fetch --deepen=2147483647 origin"
                    <> " '+refs/heads/-x:refs/remotes/origin/-x'"
                )
                $ renderStops fetchStops
            assertEqual "one next line, on the last stop, for the fetch" 1 $
                length $
                    filter (T.isPrefixOf "next:") $
                        T.lines $
                            renderStops fetchStops
            -- A detached HEAD alone names no next line.
            assertNotContains "next:" $
                renderStops $
                    pullOpenRefusalStops "pr open" Nothing "/b.md" "/w/repo" $
                        HeadDetached aSha :| []
            -- The body's state refusals name --current next, each alone; a text refusal alone names none.
            assertLastLine "next: agent-session-tools pr body 7 --current" $
                renderStops $
                    pullBodyRefusalStops "pr body" Nothing (PullNumber 7) "/b.md" $
                        BodyTextRefused (textRefusedData InBody $ NotUtf8 0) :| [BodyNeverRead]
            assertLastLine "next: agent-session-tools pr body 7 --current" $
                renderStops $
                    pullBodyRefusalStops "pr body" Nothing (PullNumber 7) "/b.md" $
                        BodyMovedSinceRead :| []
            assertNotContains "next:" $
                renderStops $
                    pullBodyRefusalStops "pr body" Nothing (PullNumber 7) "/b.md" $
                        BodyTextRefused (textRefusedData InBody $ NotUtf8 0) :| [BodyEmpty]
            -- git's failure names doctor under the run's profile, as the GitHub failures do.
            assertContains "next: agent-session-tools --profile 'example' doctor\n" $
                renderStop $
                    pullStop "pr files" exampleProfile $
                        PullGitFailed notARepository
            assertContains "next: agent-session-tools doctor\n" $
                renderStop $
                    pullStop "pr files" Nothing $
                        PullGitFailed notARepository
            assertContains "next: rm -f '/s/pulls/7.json'\n" $
                renderStop $
                    pullStop "pr body" Nothing $
                        PullStateUnusable $
                            StateFailure "/s/pulls/7.json" $
                                StateUndecodable "x"
    , testCase "pr: renderStops over three stops is each stop's line in order, the next line last and once" $ do
        let stops =
                pullOpenRefusalStops "pr open" exampleProfile "/b.md" "/w/repo" $
                    textRefused InTitle (PrivateTermFound hit7)
                        :| [BranchNotPushed notPushed, PullAlreadyOpen $ alreadyOpen6 BodySaved]
            text = renderStops stops
        text @?= T.concat (map renderStop $ NE.toList stops)
        length (T.lines text) @?= 4
        map (T.isPrefixOf "agent-session-tools: pr open: ") (T.lines text) @?= [True, True, True, False]
        assertLastLine "next: agent-session-tools --profile 'example' pr body 6 '/b.md'" text
        -- The private-term stop never echoes the line's text, which may hold more than the term.
        assertNotContains hit7.text $ renderStop $ firstOpenStop $ textRefused InBody $ PrivateTermFound hit7
    , testCase "pr: every read-back field's name through the stop line, by enumeration" $ do
        let fields = [minBound .. maxBound] :: [ReadBackField]
            line = renderStop $ pullStop "pr body" Nothing $ ReadBackDiffered $ NE.fromList fields
        map readBackFieldName fields @?= ["open state", "head", "base", "title", "body", "readiness"]
        assertContains "the fields that differ: open state, head, base, title, body, readiness; check it by hand" line
    , testCase "pr: a rejection naming the body asks for the count sent, since the limit's unit is unsettled" $ do
        let onBody = [(codedError CodeCustom) {field = Just "body", resource = Just "PullRequest"}]
            named = rejectedWrite (pullPath repository $ PullNumber 7) 422 "Validation Failed" onBody
        assertContains "report the body's size in characters beside this message" $
            renderStop $
                pullStop "pr body" Nothing $
                    PullWriteFailed $
                        Rejected named
        assertNotContains "report the body's size" $
            renderStop $
                pullStop "pr body" Nothing $
                    PullWriteFailed $
                        Rejected topicRejected
    , testCase "pr: every text refusal through the stop renderer, by enumeration of the constructors" $ do
        let everyRefusal = [PrivateTermFound hit7, BodyTooLong 1, WrappedParagraph (2 :| []), NotUtf8 0]
            fragments =
                [ "a private term in the body"
                , "the body is too long"
                , "a paragraph of the body is wrapped"
                , "the body is not UTF-8"
                ]
        length everyRefusal @?= length fragments
        mapM_
            ( \(refusal, fragment) ->
                assertContains fragment $ renderStop $ firstOpenStop $ textRefused InBody refusal
            )
            (zip everyRefusal fragments)
    , testCase "watch: the failed read named; a refused token names doctor; an undecodable state names rm -f" $ do
        T.lines (renderStop $ watchStop exampleProfile $ OpenPullsUnlisted challenged)
            @?= [ "agent-session-tools: watch: your open pull requests could not be listed (GitHub); "
                    <> "GitHub refused the token or the account (403); GitHub said: Resource not accessible by "
                    <> "personal access token."
                , "next: agent-session-tools --profile 'example' doctor"
                ]
        let unread = watchStop Nothing $ ActivityUnread unread8
        assertContains "agent-session-tools: watch: pull request 8 could not be read (GitHub); " $ renderStop unread
        assertNotContains "next:" $ renderStop unread
        assertContains "next: rm -f '/s/watch/7.json'\n" $
            renderStop $
                watchStop Nothing $
                    WatchStateUnusable $
                        StateFailure "/s/watch/7.json" $
                            StateUndecodable "x"
    , testCase "commit: one line per refusal, in order, the file or the root as the site, no next line" $
        T.lines
            ( renderStops $
                commitRefusalStops "commit" "msg.txt" "/w" $
                    MessageNotUtf8 3
                        :| [ MessageEmpty
                           , MessageTermFound TermOnLine {line = 2, term = term "secret-host"}
                           , CommitBlocked MergeInProgress
                           , CommitBlocked CherryPickInProgress
                           , PathNotUnder "../a"
                           , PathGivenAsDirectory "a.txt/"
                           , PathIsDirectory "docs"
                           , PathUnknown "notes.txt"
                           , PathUnmerged "a.txt"
                           , RemovalStagedPathOccupied "gone.txt"
                           , RenameHalf RenameHalfData {named = "sub/new.hs", otherFromDirectory = "../old.hs"}
                           ]
            )
            @?= [ "agent-session-tools: commit: the message file is not UTF-8 (msg.txt); its bytes stop being UTF-8"
                    <> " at offset 3."
                , "agent-session-tools: commit: the message is empty (msg.txt); write the message first."
                , "agent-session-tools: commit: a private term in the message (msg.txt, line 2); the term"
                    <> " secret-host; remove it."
                , "agent-session-tools: commit: a merge is in progress (/w); git makes no commit of chosen paths"
                    <> " during a merge; finish or abort it first."
                , "agent-session-tools: commit: a cherry-pick is in progress (/w); git makes no commit of chosen"
                    <> " paths during a cherry-pick; finish or abort it first."
                , "agent-session-tools: commit: ../a is absolute or climbs out of the checkout (/w); name it from"
                    <> " the working directory, as a path inside the checkout."
                , "agent-session-tools: commit: a.txt/ names a directory (/w); a closing / or /. names a directory"
                    <> " to git: name a file without it, and a directory's files one by one."
                , "agent-session-tools: commit: docs is a directory (/w); name each file in it to commit, never the"
                    <> " directory; a nested repository's files are committed inside it."
                , "agent-session-tools: commit: nothing to commit at notes.txt (/w); git does not track it and shows"
                    <> " no change for it: ignored, or not there; a removed directory's files are named one by one,"
                    <> " and a file of a nested repository or a submodule is committed inside that repository."
                , "agent-session-tools: commit: a.txt is unmerged (/w); resolve it and stage it first."
                , "agent-session-tools: commit: gone.txt's removal is staged and something is at its path (/w); a"
                    <> " commit by path reads the disk, so move it aside, commit, and move it back."
                , "agent-session-tools: commit: sub/new.hs is one half of a rename (/w); name ../old.hs too."
                ]
    , testCase "commit: a read failed names doctor; a file or a path unread, none; a commit unread, git show" $ do
        let gitMissing = GitUnavailable $ ProgramNotFound "git"
        T.lines (renderStop $ commitStop "commit" exampleProfile "/w" $ CommitGitFailed gitMissing)
            @?= [ "agent-session-tools: commit: git could not answer (/w); git is not installed or not on the PATH;"
                    <> " install it."
                , "next: agent-session-tools --profile 'example' doctor"
                ]
        T.lines (renderStop $ commitStop "commit" Nothing "/w" $ MessageFileUnread $ FileFailure "/w/msg.txt" Missing)
            @?= [ "agent-session-tools: commit: the message file could not be read (/w/msg.txt); it does not exist;"
                    <> " check the path."
                ]
        T.lines (renderStop $ commitStop "commit" Nothing "/w" $ PathUnread $ FileFailure "/w/a.txt" NoPermission)
            @?= [ "agent-session-tools: commit: a named path could not be read (/w/a.txt); permission denied;"
                    <> " check its permissions."
                ]
        let unread =
                commitStop "commit" Nothing "/w/my repo" $
                    CommitUnreadBack $
                        GitUnavailable $
                            ProgramNotFound "git"
        assertContains
            "agent-session-tools: commit: git made the commit, and it could not be read back (/w/my repo); "
            (renderStop unread)
        assertContains "; check it by hand.\nnext: git -C '/w/my repo' show --stat HEAD\n" $ renderStop unread
    ]
  where
    doctorNext = Just $ NextCommand "agent-session-tools doctor"
    exampleProfile = Just $ ProfileName "example"
    threadsStopOf profile failure = threadsStop profile $ ConversationUnread failure
    -- A refusal of the token in the reply given, with GitHub's words or none.
    refusedIn how said = Challenged Challenge {how, said}
    shardJob = JobName "Build (fast, p0:2)"
    attemptsMoved = AttemptMovedData {classifiedAttempt = RunAttempt 1, currentAttempt = RunAttempt 2}
    missingPull = NotFound $ pullPath repository $ PullNumber 8
    topicRejected =
        rejectedWrite
            (pullPath repository $ PullNumber 7)
            422
            "Validation Failed"
            [(codedError CodeCustom) {message = Just "A pull request already exists for example-org:topic."}]
    namedGate = NamedGate {name = demo, recordFile = "/state/gates/demo.json"}
    stillRunning = GateStillRunningData {name = demo, supervisor = supervisorIdentity}
    starting = GateStillStartingData {name = demo, supervisor = Pid 7}
    stillLive =
        RecordNotWrittenData {supervisor = supervisorIdentity, standing = Live, waited = Seconds 540, logTail = []}
    mutateCase failure = StopCase (mutateStop "mutate" Nothing "/w" "m.toml" "/tmp/l" failure) "mutate"
    mutateRefused item =
        StopCase (NE.head $ mutateRefusalStops "mutate" "/w" "/s/mutate/worktree" $ item :| []) "mutate"
    mutateRefusedMutant reason = mutateRefused $ MutantRefused $ MutantRefusal (MutantName "m") "a.hs" reason
    aWorktree = "/s/mutate/worktree"
    everyStop =
        [ StopCase (usageStop $ CommandLineError ["doctor"] "--profile: give a value") "doctor" "--profile: give"
        , mutateCase (MutantsFileUnread $ FileFailure "m.toml" NoPermission) "the mutants file could not be read"
        , mutateCase (MutantsFileMalformed "name: give a name") "the mutants file does not parse"
        , mutateCase (GitFailed unexpected) "git could not answer"
        , mutateCase
            (WorktreeGitFailed WorktreeGitFailedData {worktree = aWorktree, failure = unexpected})
            "git could not answer in the worktree"
        , mutateCase
            (WorktreeNotIsolated WorktreeNotIsolatedData {worktree = aWorktree, root = "/w"})
            "the worktree's path is not a worktree of this checkout"
        , mutateCase (FileFailed $ FileFailure "/w/a.hs" NoPermission) "a file could not be read, copied or written"
        , mutateCase (SuiteNotStarted $ ProgramNotFound "cabal") "the suite command could not be started"
        , mutateCase
            ( UnmutatedFailed
                UnmutatedFailedData
                    { failure = UnmutatedExited 3
                    , logFile = "mutate/unmutated.log"
                    , worktree = aWorktree
                    }
            )
            "the unmutated run failed"
        , mutateCase (LeftoversUnread $ OwnPidUnparsed "x") "the processes under the worktree could not be listed"
        , mutateCase
            ( RestoreDiffers
                RestoreDiffersData {mutant = MutantName "m", file = "a.hs", found = OtherBytes, worktree = aWorktree}
            )
            "the restore read back differently"
        , mutateCase (StillThere "/tmp/l/mutate/old.log") "a file is still there after its removal"
        , mutateRefused (WorktreeInUse $ NE.fromList listing.processes) "the worktree is in use"
        , mutateRefusedMutant TextEmpty "mutant m has an empty text to replace"
        , mutateRefusedMutant TextAbsent "mutant m's text to replace is not in the file"
        , mutateRefusedMutant (TextNotUnique 2) "mutant m's text to replace occurs 2 times"
        , mutateRefusedMutant TextUnchanged "mutant m's replacement equals its text to replace"
        , mutateRefusedMutant FileNotInTree "mutant m's file is not a regular file"
        , mutateRefusedMutant (FileNotText 1) "mutant m's file is not UTF-8"
        , mutateRefusedMutant NameRepeated "mutant m's name is repeated"
        , StopCase (usageStop $ CommandLineError [] "Missing mode") "usage" "Missing mode"
        , StopCase (profileStop "scan" $ ProfilesUnlisted unlisted) "scan" "the profiles directory could not be listed"
        , StopCase (profileStop "scan" $ ProfileUnreadable unreadable) "scan" "a profile could not be read"
        , StopCase (profileStop "scan" $ ProfileInvalid invalid) "scan" "a profile does not parse"
        , StopCase (profileStop "doctor" $ ProfileNotFound notFound) "doctor" "no profile named x"
        , StopCase (profileStop "gate wait" $ OriginHasNoProfile noProfile) "gate wait" "no profile names the origin"
        , StopCase (profileStop "gate wait" $ ProfileTableAbsent absent) "gate wait" "no [gate] table"
        , StopCase (checkoutStop "scan" "/cwd" notARepository) "scan" "the checkout could not be read"
        , scanCase (ScanGitFailed unexpected) "git could not answer"
        , scanCase (ScanFileUnreadable $ FileFailure "/r/a" NoPermission) "a tracked file could not be read"
        , scanCase (AllowPathsNotFiles $ notAFile :| []) "the allow entry for the term me@example.org names a path"
        , StopCase (psStop $ ProcessTableUnlisted $ FileFailure "/proc" NoPermission) "ps" "the process table could not"
        , StopCase (psStop $ SocketTableUnread $ FileFailure "/proc/net/tcp" WrongKind) "ps" "a socket table could not"
        , StopCase (psStop $ OwnPidUnread $ FileFailure "/proc/self/stat" NoPermission) "ps" "own process-table line"
        , StopCase (psStop $ OwnPidUnparsed "no pid in field 1 of: x") "ps" "own process-table line does not"
        , StopCase (tokenStop "watch" GhNotInstalled) "watch" "no token"
        , StopCase (tokenStop "watch" $ GhNoToken 1) "watch" "no token"
        , StopCase (tokenStop "watch" $ GhNotStarted "why") "watch" "no token"
        , StopCase (threadsStopOf exampleProfile challenged) "threads" "the conversation could not be read"
        , StopCase (threadsStopOf Nothing challenged) "threads" "GitHub said: Resource not accessible"
        , StopCase (threadsStopOf Nothing missingPull) "threads" "/pulls/8: not found"
        , StopCase (threadsStopOf Nothing $ GraphQLErrors ["x."]) "threads" "GraphQL errors: x"
        , StopCase
            (threadsStopOf Nothing $ Rejected topicRejected)
            "threads"
            "GitHub refused the write (422): Validation Failed; A pull request already exists for example-org:topic."
        , StopCase (launchRefusalStop Nothing $ GateStillRunning stillRunning) "gate launch" "demo is still running"
        , StopCase (launchRefusalStop Nothing $ GateStillStarting starting) "gate launch" "demo is still starting"
        , StopCase (namedGateRefusalStop "gate log" Nothing $ NoSuchGate namedGate) "gate log" "no gate named demo"
        , StopCase (namedGateRefusalStop "gate forget" Nothing $ StillRunning stillRunning) "gate forget" "is still"
        , StopCase (namedGateRefusalStop "gate forget" Nothing $ StillStarting starting) "gate forget" "still starting"
        , gateStop (RecordUnreadable $ StateUndecodable "name") "the record could not be used"
        , gateStop (LogUnreadable LogUnreadableData {name = demo, problem = NoPermission}) "the log could not be read"
        , gateStop (LogNotThisLaunch demo) "the log is not this launch's"
        , gateStop (GatesUnlisted NoPermission) "the gates directory could not be listed"
        , gateStop NotRemoved "the file is still there after its removal"
        , gateStop (SupervisorNotStarted $ LogFileUnopened unopened) "the supervisor could not be started"
        , gateStop (RecordNotWritten notWritten) "the supervisor wrote no record"
        , supervisorStop (OwnLineUnread $ FileFailure "/proc/self/stat" NoPermission) "own process-table line could"
        , supervisorStop (OwnLineUnparsed "no pid") "own process-table line does not parse"
        , supervisorStop (TreeStateUnread notARepository) "the tree state could not be read"
        , supervisorStop (LogUnappendable $ FileFailure "/l" DiskFull) "the log could not be appended to"
        , supervisorStop (CommandNotStarted $ ProgramNotFound "x") "the command could not be started"
        , supervisorStop (RecordUnwritable unwritable) "the record could not be written"
        , StopCase (checksStatusStop Nothing $ StatusRead challenged) "checks status" "the checks could not be read"
        , StopCase (checksStatusStop Nothing $ StatusRead missingPull) "checks status" "/pulls/8: not found"
        , classifyCase (ClassifyReadFailed $ RateLimited $ Seconds 9) "GitHub could not be read"
        , classifyCase (ClassifyStateUnusable unwritable) "the state file could not be used"
        , classifyCase (ClassifyJobNotOnRollup shardJob) "the job named Build (fast, p0:2) is on no entry of the head's"
        , classifyCase (ClassifyJobNotRed $ CheckName "check") "the job named check is not red"
        , classifyCase (ClassifyNoJobBehind $ CheckName "deploy-approval") "deploy-approval has no workflow job"
        , rerunCase (RerunReadFailed challenged) "GitHub could not be read"
        , rerunCase (RerunPostFailed challenged) "the rerun (GitHub); a 403, the token lacks the scope"
        , rerunCase
            (RerunPostFailed $ refusedIn Unauthorized Nothing)
            "the rerun (GitHub); a 401, the token was not accepted"
        , rerunCase
            (RerunPostFailed $ refusedIn GraphQLForbidden Nothing)
            "the rerun (GitHub); a GraphQL error typed FORBIDDEN or INSUFFICIENT"
        , rerunCase (RerunPostFailed $ Rejected topicRejected) "GitHub refused the rerun (GitHub); a 422: Validation"
        , rerunCase (RerunPostFailed $ UnexpectedStatus 422) "the rerun could not be posted (GitHub); unexpected"
        , rerunCase (RerunPostFailed $ ServerError 502) "the rerun could not be posted"
        , rerunCase (RerunStateUnusable unwritable) "the state file could not be used"
        , rerunCase (RerunRecordUnwritten unwritable) "the rerun posted, and its record could not be written"
        , rerunCase (RerunJobNotOnRollup shardJob) "the job named Build (fast, p0:2) is on no entry"
        , rerunCase (RerunNoJobBehind $ CheckName "deploy-approval") "the job named deploy-approval has no workflow job"
        , refusalCase (RunStillInProgress $ RunId 5) "run 5 is still in progress"
        , refusalCase (NotClassified shardJob) "no classification saved for job Build (fast, p0:2)"
        , refusalCase (AttemptMoved attemptsMoved) "the run's attempt moved"
        , refusalCase (AlreadyRerun AlreadyRerunData {runId = RunId 5, jobName = shardJob}) "already recorded"
        , refusalCase (ClassForbids ForbidsOurs) "is Ours"
        , refusalCase (ClassForbids ForbidsBaseRed) "is BaseRed"
        , refusalCase (ClassForbids $ ForbidsUndecided NoLog) "is Undecided: no log"
        , StopCase (watchStop exampleProfile $ OpenPullsUnlisted challenged) "watch" "could not be listed"
        , StopCase (watchStop Nothing $ ActivityUnread unread8) "watch" "/pulls/8: not found"
        , StopCase (watchStop Nothing $ WatchStateUnusable unwritable) "watch" "the state file could not be used"
        , transcriptCase (TranscriptNotFound $ ById $ SessionId "s") "no session s"
        , transcriptCase (TranscriptNotFound $ ByPath "/x/s.jsonl") "no transcript at the path"
        , transcriptCase (ProjectsDirUnlisted projectsDirMissing) "the profile's [transcript] projects-dir could not"
        , transcriptCase (ProjectsPathUnread projectsPathRefused) "a path under the profile's [transcript]"
        , transcriptCase (TranscriptUnreadable transcriptUnread) "a subagent's meta file could not be read"
        , transcriptCase (SubagentsDirUnlisted subagentsDirRefused) "the subagents dir could not be listed"
        , transcriptCase (TranscriptUnreadable transcriptUndecodable) "the session's jsonl does not decode"
        , transcriptCase (TranscriptUnreadable transcriptNotUtf8) "a subagent's jsonl is not UTF-8"
        , transcriptCase (TranscriptUnreadable transcriptEmpty) "the session's jsonl holds no record"
        , pullCase (PullReadFailed challenged) "GitHub could not be read"
        , -- The rejection's why is GitHub's status and words, the refusal said once.
          pullCase
            (PullWriteFailed $ Rejected topicRejected)
            "GitHub refused the write (GitHub); a 422: Validation Failed; A pull request already exists for"
        , pullCase (PullWriteFailed challenged) "GitHub refused the write (GitHub); GitHub refused the token"
        , pullCase (PullWriteFailed $ GraphQLErrors ["Not a draft."]) "GitHub refused the write (GitHub); GraphQL"
        , -- The three classes of a write's failure, at least one row each: refused (above), not taken, unanswered.
          pullCase
            (PullWriteFailed missingPull)
            "GitHub would not take the write; nothing was written (GitHub); /repos/example-org/example-repo/pulls/8"
        , pullCase
            (PullWriteFailed $ RateLimited $ Seconds 9)
            "GitHub would not take the write; nothing was written (GitHub); rate limited; try again after 9 s"
        , pullCase
            (PullWriteFailed $ ServerError 502)
            "GitHub did not answer the write; it may have landed (GitHub); server error 502"
        , pullCase
            (PullWriteFailed $ NoReply ConnectionRefused)
            "GitHub did not answer the write; it may have landed (GitHub); the connection was refused"
        , pullCase (ReadBackDiffered $ ReadBackState :| [ReadBackTitle]) "the fields that differ: open state, title"
        , pullCase (PullGitFailed notARepository) "git could not answer (the checkout)"
        , pullCase (PullFileUnread $ FileFailure "/b.md" Missing) "the body file could not be read (/b.md)"
        , pullCase (PullStateUnusable unwritable) "the state file could not be used"
        , openCase
            (textRefused InTitle $ PrivateTermFound hit7)
            "a private term in the title (--title); the term secret-host; remove it"
        , openCase (textRefused InBody $ PrivateTermFound hit7) "a private term in the body (/b.md:7); the term"
        , openCase (textRefused InBody $ BodyTooLong 70000) "the body is too long (/b.md); 70000 characters, the limit"
        , openCase
            (textRefused InBody $ WrappedParagraph $ 2 :| [3])
            "paragraphs of the body are wrapped (/b.md); GitHub keeps line breaks, so write one line per paragraph"
        , openCase (textRefused InBody $ WrappedParagraph $ 2 :| []) "a paragraph of the body is wrapped (/b.md)"
        , openCase (textRefused InBody $ NotUtf8 9) "the body is not UTF-8 (/b.md); the bytes stop being UTF-8 at"
        , openCase (HeadDetached aSha) ("HEAD is detached (the checkout); HEAD is at " <> aSha.unSha)
        , openCase (BranchNotPushed notPushed) $
            "topic is not pushed at HEAD (the checkout); origin has no topic here"
                <> " (never pushed, or not fetched since); push it first, then open"
        , openCase (BranchNotPushed notPushed {remoteHead = Just aSha}) ("origin/topic is at " <> aSha.unSha)
        , openCase
            (PullAlreadyOpen $ alreadyOpen6 BodySaved)
            "a pull request is open from the branch already (GitHub); #6; its body was read here, so replace it"
        , openCase (PullAlreadyOpen $ alreadyOpen6 NoBodySaved) "#6; read its body, then replace it instead"
        , openCase
            (ScratchFileAdded ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"})
            ( "the branch adds a scratch file (msg2.txt); its name matches the profile's scratch pattern msg*.txt;"
                <> " take it out of the branch (the next command keeps it on disk), commit and push"
            )
        , openCase
            (NoMergeBase $ branch "main")
            ( "no merge base with origin/main here (the checkout); the files the branch adds cannot be told from"
                <> " the base's: the base not fetched here, the clone shallow, a mistyped base, or a branch with no"
                <> " history shared with the base; the next command fetches the base and deepens the history, which"
                <> " mends the first two; when it fails with couldn't find remote ref, fix --base or default-base,"
                <> " or push the base first; when it runs and the clone is still shallow (git rev-parse"
                <> " --is-shallow-repository prints true), fetch the history whole from the remote HEAD came from"
                <> " (git fetch --unshallow <that remote>); when it is not shallow and this refusal remains, git"
                <> " merge --allow-unrelated-histories 'origin/main' gives the branch a merge base: push it, then"
                <> " open again"
            )
        , StopCase
            (pullReadyRefusalStop "pr ready" (PullNumber 7) NotOurs)
            "pr ready"
            "#7 is not among the logged-in user's open pull requests (GitHub); not ours, not open, or no such pull"
        , StopCase
            (pullReadyRefusalStop "pr ready" (PullNumber 7) NotADraft)
            "pr ready"
            "#7 is not a draft (GitHub); the logged-in user's and open, and ready for review already"
        , bodyCase (BodyTextRefused $ textRefusedData InBody $ NotUtf8 0) "the body is not UTF-8 (/b.md)"
        , bodyCase BodyEmpty "the body is empty (/b.md); nothing but blank lines once normalized"
        , bodyCase BodyMovedSinceRead "the body of #7 moved since it was last read (GitHub); another writer changed it"
        , bodyCase BodyNeverRead "no body of #7 was read yet (the state file)"
        ]
    pullCase failure = StopCase (pullStop "pr open" Nothing failure) "pr open"
    -- scanStops gives one stop for a failed read and one per untracked path; each case here gives one
    -- path at most, so the head is the whole result.
    scanCase failure = StopCase (NE.head $ scanStops failure) "scan"
    transcriptCase failure = StopCase (transcriptStop "transcript usage" projectsDir failure) "transcript usage"
    projectsDirMissing = ProjectsDirUnlistedData {dir = projectsDir, problem = Missing}
    projectsPathRefused = ProjectsPathUnreadData {path = projectDir, problem = NoPermission}
    transcriptUnread = unreadOf SubagentMeta
    -- A file of the kind the disk refused, at a path of its kind.
    unreadOf kind = TranscriptUnreadableData {path = pathOf kind, kind, problem = FileUnreadable NoPermission}
    -- The what of the usage stop for a file of the kind the disk refused.
    whatOf kind = stop.what
      where
        stop = transcriptStop "transcript usage" projectsDir $ TranscriptUnreadable $ unreadOf kind
    pathOf = \case
        SessionJsonl -> "/x/s.jsonl"
        SubagentJsonl -> "/x/s/subagents/a.jsonl"
        SubagentMeta -> "/x/s/subagents/a.meta.json"
    subagentsDirRefused = SubagentsDirUnlistedData {dir = "/x/s/subagents", problem = NoPermission}
    transcriptUndecodable =
        TranscriptUnreadableData
            { path = "/x/s.jsonl"
            , kind = SessionJsonl
            , problem = LineUndecodable LineUndecodableData {line = 3, why = "why"}
            }
    transcriptNotUtf8 =
        TranscriptUnreadableData
            { path = "/x/s/subagents/a.jsonl"
            , kind = SubagentJsonl
            , problem = LineNotUtf8 LineNotUtf8Data {line = 2, offset = 7}
            }
    transcriptEmpty = TranscriptUnreadableData {path = "/x/s.jsonl", kind = SessionJsonl, problem = NoRecord}
    openCase refusal = StopCase (firstOpenStop refusal) "pr open"
    bodyCase refusal = StopCase (firstBodyStop refusal) "pr body"
    firstOpenStop refusal = NE.head $ pullOpenRefusalStops "pr open" Nothing "/b.md" "/w/repo" $ refusal :| []
    firstBodyStop refusal = NE.head $ pullBodyRefusalStops "pr body" Nothing (PullNumber 7) "/b.md" $ refusal :| []
    textRefused location refusal = OpenTextRefused $ textRefusedData location refusal
    textRefusedData location refusal = TextRefusedData {location, refusal}
    alreadyOpen6 savedBody = PullAlreadyOpenData {number = PullNumber 6, savedBodyStanding = savedBody}
    hit7 = Hit {line = 7, text = "see secret-host", term = term "secret-host"}
    notPushed = BranchNotPushedData {branch = branch "topic", localHead = fullSha "b", remoteHead = Nothing}
    unread8 = ActivityUnreadData {number = PullNumber 8, failure = missingPull}
    classifyCase failure = StopCase (checksClassifyStop Nothing (PullNumber 7) failure) "checks classify"
    rerunCase failure = StopCase (checksRerunStop Nothing (PullNumber 7) failure) "checks rerun"
    refusalCase refusal = StopCase (checksRerunRefusalStop Nothing (PullNumber 7) shardJob refusal) "checks rerun"
    unwritable = StateFailure "/r" $ StateUnwritable NoPermission
    gateStop kind = StopCase (gateErrorStop "gate wait" Nothing $ GateError "/f" kind) "gate wait"
    supervisorStop failure = StopCase (supervisorErrorStop failure) "gate run"
    unlisted = ProfilesUnlistedData {directory = "/p", problem = NoPermission}
    unreadable = ProfileUnreadableData {file = "/p/x.toml", problem = WrongKind}
    invalid = ProfileInvalidData {file = "/p/x.toml", problems = NE.fromList ["origin: nope", "typo"]}
    notFound = ProfileNotFoundData {name = ProfileName "x", directory = "/p"}
    brokenName = ProfileNotFoundData {name = ProfileName "x\ry", directory = "/p"}
    noProfile = OriginHasNoProfileData {origin = "git@x:o/r", directory = "/p"}
    absent = ProfileTableAbsentData {file = "/p/x.toml", table = "gate", keys = ["log-dir"]}
    unexpected = GitOutputUnexpected GitOutputUnexpectedData {read = ReadCommits, why = "nope"}
    notAFile = notAFileOf Nothing
    -- The stop's payload for an allow path at which git tracks the kind given, or nothing.
    notAFileOf = notAFileAt "pkg/gone.cabal"
    notAFileAt path kind = AllowPathNotAFile {term = term "me@example.org", path, kind}
    -- The whys of the stop for an allow path that is not a tracked file the scan reads, by what git
    -- tracks there: the cause first, then the case and the fixes that apply. For an untracked path: what
    -- a path must be, the risk the stop averts, and the three fixes.
    notTrackedWhy =
        "the scan reads no file at that path, so nothing was scanned; git tracks nothing there; a path names"
            <> " one tracked file as git spells it from the checkout root, with no ./, no glob and no directory;"
            <> " the entry would allow its term in a file added at that path later, with no stop to show it;"
            <> " fix the path, drop it from the entry in [[private.allow]] of the profile in use, or add the"
            <> " file to git where git can take it"
    submoduleWhy =
        "the scan reads no file at that path, so nothing was scanned; git tracks a submodule there, whose"
            <> " files belong to another checkout, so the entry allows nothing; name a tracked file instead, or"
            <> " drop the path from the entry in [[private.allow]] of the profile in use"
    toolsFaultWhy =
        "the scan reads no file at that path, so nothing was scanned; yet git tracks a file or a symbolic link"
            <> " there, which an entry may name: this stop is the tool's fault, not the entry's"
    gitPrinted line = GitOutputUnexpected GitOutputUnexpectedData {read = ReadRoot, why = line}
    unopened = LogFileUnopenedData {path = "/l", problem = NoPermission}
    notWritten = notWrittenWith ["# header", "sh:\tx: not found\r"]
    notWrittenWith logTail' =
        RecordNotWrittenData
            { supervisor = supervisorIdentity
            , standing = Gone
            , waited = Seconds 540
            , logTail = logTail'
            }


-- | A directory that is no repository, as git says it.
notARepository :: GitFailure
notARepository = GitExited GitExitedData {read = ReadRoot, code = code128, line = "fatal: not a repository"}
  where
    code128 = fromMaybe (error "nonzero") $ parseNonZeroExit 128


-- | Every liveness.
everyLiveness :: [Liveness]
everyLiveness = [Running, Passed, Failed code3, Vanished]


-- | A report with every result kind, for the renderer alone: its lines
-- are hand-built, so it pairs results doctor never pairs (for instance,
-- an OK profile line beside the two dir lines skipped because no profile
-- matches the origin).
mixed :: DoctorReport
mixed =
    DoctorReport
        [ DoctorLine ProfileMatchesOrigin Local (Milliseconds 6) Ok (Just "profile example")
        , DoctorLine GhLoggedIn AtGitHub (Milliseconds 0) (Skip GhMissing) Nothing
        , DoctorLine
            TokenReadable
            Local
            (Milliseconds 12)
            (Broken $ DoctorFailure NotLoggedIn $ NextCommand "gh auth login --hostname github.com")
            Nothing
        , DoctorLine StateDirWritable Local (Milliseconds 0) (Skip NoProfileForOrigin) Nothing
        , DoctorLine GitPresent Local (Milliseconds 1200) Ok (Just "git version 2.49.0")
        , DoctorLine GhPresent Local (Milliseconds 3) Ok (Just "gh version 2.74.2")
        , DoctorLine GateLogDirWritable Local (Milliseconds 0) (Skip NoProfileForOrigin) Nothing
        ]


-- | The commit the hits name.
aSha :: Sha
aSha = fullSha "a"


-- | A scan report with a hit of each kind.
hits :: ScanReport
hits =
    ScanReport
        { filesScanned = 3
        , binariesSkipped = 1
        , symlinksSkipped = 0
        , submodulesSkipped = 0
        , commitsScanned = 2
        , hits =
            [ PrivateTermHit (InFile $ InFileData "src/a.hs" 12) (term "secret-host")
            , PrivateTermHit (InCommit $ InCommitData aSha 3) (term "Private/")
            , PrivateTermHit (InAddedLine $ InAddedLineData aSha "src/b.hs" 7) (term "secret-host")
            ]
        , allowed = []
        , scratchFiles = []
        , mergeBase = MergeBaseFound aSha
        }


-- | A ps report with two processes, one with ports and one without, and
-- three the account could not read.
listing :: PsReport
listing =
    PsReport
        { root = "/srv/example-repo"
        , processes =
            [ RunningProcess
                { identity = ProcessIdentity {pid = Pid 70, startTicks = StartTicks 100}
                , argv = Argv "sh" ["-c", "exec sleep 30"]
                , ports = map port [8080, 9090]
                }
            , RunningProcess
                { identity = ProcessIdentity {pid = Pid 12345, startTicks = StartTicks 101}
                , argv = Argv "sleep" ["30"]
                , ports = []
                }
            ]
        , unreadable = 3
        }
