{- | The renderers: the first line is the verdict, every line is ASCII,
the columns align, every skip reason and failure reason renders through
the doctor renderer, every liveness through the gate renderers, the
process listing's counts and columns through the ps renderer, and a
stop line has the one form every command uses, with its next command on
its own line.
-}
module AgentSessionTools.RenderTest
    ( tests
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.List qualified as List
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.Build (fullSha, utc)
import AgentSessionTools.Cli.Types (CommandLineError (..))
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
    ( Exited (..)
    , Forgotten (..)
    , GateError (..)
    , GateErrorKind (..)
    , GateLog (..)
    , GateName
    , GateStatus (..)
    , GateStatusReport (..)
    , GateStillRunningData (..)
    , LaunchRefusal (..)
    , Launched (..)
    , Liveness (..)
    , NamedGateRefusal (..)
    , ProcessStanding (..)
    , RecordNotWrittenData (..)
    , SupervisorError (..)
    , TreeState (..)
    , Waited (..)
    , parseGateName
    )
import AgentSessionTools.Git
    ( GitExitedData (..)
    , GitFailure (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , StatusLetter (..)
    , StatusRow (..)
    )
import AgentSessionTools.GitHub.Types (NextCommand (..), Seconds (..), Sha (..), parseNonZeroExit)
import AgentSessionTools.Private (Term, parseTerm)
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
import AgentSessionTools.Ps (PsError (..), PsReport (..), RunningProcess (..), parsePort)
import AgentSessionTools.Render
    ( Stop (..)
    , checkoutStop
    , encodeReport
    , gateErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    , profileStop
    , psStop
    , renderDoctor
    , renderForgotten
    , renderGateLog
    , renderGateStatus
    , renderLaunched
    , renderPs
    , renderScan
    , renderStop
    , renderWaited
    , scanStop
    , supervisorErrorStop
    , tokenStop
    , usageStop
    )
import AgentSessionTools.Scan
    ( HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanReport (..)
    )
import AgentSessionTools.State (StateFailure (..), StateProblem (..))
import AgentSessionTools.Token (TokenError (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Render"
        [ testCase
            "doctor: the verdict first, then one aligned ASCII line per check: mark, where it ran, cost, finding"
            $ do
                let text = renderDoctor mixed
                    lines' = T.lines text
                assertPlainAscii text
                take 1 lines' @?= ["FAIL: 1 check broken, 3 checks passed, 2 checks skipped"]
                length lines' @?= 7
                map (T.take 4) (drop 1 lines') @?= ["OK  ", "SKIP", "FAIL", "SKIP", "OK  ", "OK  "]
                length (List.nub $ map (T.length . fst . T.breakOn " ms  ") (drop 1 lines')) @?= 1
                assertContains "profile matches origin" text
                assertContains "github" text
                assertContains "gh is not logged in; next: gh auth login --hostname github.com" text
                assertContains "skipped: no profile for this origin" text
                assertContains "git version 2.49.0" text
                T.takeWhile (/= '\n') (renderDoctor DoctorReport {lines = take 1 mixed.lines}) @?= "OK: 1 check passed"
        , testCase "doctor: every skip reason and every failure reason renders as its own words, in ASCII" $ do
            let skipLine reason = DoctorLine StateDirWritable Local (Milliseconds 0) (Skip reason) Nothing
                brokenLine reason = DoctorLine StateDirWritable Local (Milliseconds 0) (Broken $ DoctorFailure reason next) Nothing
                next = NextCommand "agent-session-tools doctor"
                text = renderDoctor $ DoctorReport $ map skipLine [minBound .. maxBound] <> map brokenLine everyReason
            assertPlainAscii text
            mapM_
                (`assertContains` text)
                [ "no profile for this origin"
                , "gh is missing"
                , "gh could not start"
                , "git is missing"
                , "the profile line is broken"
                , "no profile matches origin git@github.com:example-org/example-repo.git"
                , "the origin could not be read: git exited 128 finding the checkout root: fatal: not a repository"
                , "gh is not logged in"
                , "gh printed no token"
                , "gh could not be started: a fault"
                , "not writable: /state/x"
                , "git is not installed or not on the PATH"
                , "gh --version exited 3: boom"
                ]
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
        , testCase "launched: one line with the command's pid and the log; a dirty tree adds WARN and one row per path" $ do
            let clean = renderLaunched launched
            assertPlainAscii clean
            clean @?= "launched demo pid=8 log=/tmp/demo.log\n"
            let dirty = renderLaunched launched {tree = Dirty [modified, renamed]}
            assertPlainAscii dirty
            T.lines dirty @?= ["launched demo pid=8 log=/tmp/demo.log", "WARN dirty tree", " M src/a.hs", "R  new.hs (from old.hs)"]
        , testCase "waited: the verdict names the liveness and the elapsed seconds, the tail follows, running adds the next line" $ do
            let render liveness = renderWaited Waited {name = demo, liveness, elapsed = Seconds 12, logTail = ["hello", "EXIT=3"]}
            mapM_ (assertPlainAscii . render) everyLiveness
            T.lines (render Passed) @?= ["OK: demo passed after 12 s", "hello", "EXIT=3"]
            T.lines (render $ Failed code3) @?= ["FAIL: demo failed with exit 3 after 12 s", "hello", "EXIT=3"]
            take 1 (T.lines $ render Vanished)
                @?= ["FAIL: demo vanished after 12 s: its supervisor is gone and the log has no EXIT line"]
            T.lines (render Running)
                @?= ["WARN: demo running after 12 s", "hello", "EXIT=3", "next: agent-session-tools gate wait demo"]
        , testCase "status: one aligned line per gate with its mark, name, liveness and last line; no gates is no text" $ do
            let report = GateStatusReport [GateStatus demo Passed "EXIT=0", GateStatus longer Running "building..."]
                text = renderGateStatus report
            assertPlainAscii text
            T.lines text
                @?= [ "OK" <> T.replicate 4 " " <> "demo" <> T.replicate 6 " " <> "passed" <> T.replicate 16 " " <> "EXIT=0"
                    , "WARN" <> T.replicate 2 " " <> "longname" <> T.replicate 2 " " <> "running" <> T.replicate 15 " " <> "building..."
                    ]
            renderGateStatus (GateStatusReport []) @?= ""
            mapM_ (\liveness -> assertPlainAscii $ renderGateStatus $ GateStatusReport [GateStatus demo liveness ""]) everyLiveness
        , testCase "log: the text as it is; forgotten: the verdict then one removed line per file" $ do
            renderGateLog GateLog {name = demo, logPath = "/tmp/demo.log", text = "# header\nout\nEXIT=0\n"}
                @?= "# header\nout\nEXIT=0\n"
            let text = renderForgotten Forgotten {name = demo, removed = ["/state/gates/demo.json", "/tmp/demo.log"]}
            assertPlainAscii text
            T.lines text @?= ["OK: demo forgotten", "removed /state/gates/demo.json", "removed /tmp/demo.log"]
        , testCase "ps: the verdict with the counts, then one aligned line per process: the pid, the ports or -, the argv" $ do
            let text = renderPs listing
            assertPlainAscii text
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
        , testCase "a stop line is one line in the one form, then the next command on its own line when there is one" $ do
            renderStop (Stop "scan" "git could not answer" "the checkout" "git exited 128" doctorNext)
                @?= "agent-session-tools: scan: git could not answer (the checkout); git exited 128.\n"
                    <> "next: agent-session-tools doctor\n"
            renderStop (Stop "doctor" "no profile named x" "/p" "name a file." Nothing)
                @?= "agent-session-tools: doctor: no profile named x (/p); name a file.\n"
        , testCase "every stop builder's line is ASCII, in the form, and names the command"
            $ mapM_
                ( \(stop, command) -> do
                    let text = renderStop stop
                    assertPlainAscii text
                    assertContains ("agent-session-tools: " <> command <> ": ") text
                    assertContains "); " text
                    assertNotContains "..\n" text
                )
            $ [ (usageStop $ CommandLineError ["doctor"] "--profile: give a value", "doctor")
              , (usageStop $ CommandLineError [] "Missing mode", "usage")
              , (profileStop "scan" $ ProfilesUnlisted ProfilesUnlistedData {directory = "/p", problem = NoPermission}, "scan")
              , (profileStop "scan" $ ProfileUnreadable ProfileUnreadableData {file = "/p/x.toml", problem = WrongKind}, "scan")
              ,
                  ( profileStop "scan" $
                        ProfileInvalid ProfileInvalidData {file = "/p/x.toml", problems = NE.fromList ["origin: nope", "typo"]}
                  , "scan"
                  )
              , (profileStop "doctor" $ ProfileNotFound ProfileNotFoundData {name = ProfileName "x", directory = "/p"}, "doctor")
              ,
                  ( profileStop "gate wait" $ OriginHasNoProfile OriginHasNoProfileData {origin = "git@x:o/r", directory = "/p"}
                  , "gate wait"
                  )
              ,
                  ( profileStop "gate wait" $
                        ProfileTableAbsent ProfileTableAbsentData {file = "/p/x.toml", table = "gate", keys = ["log-dir"]}
                  , "gate wait"
                  )
              , (checkoutStop "scan" "/cwd" notARepository, "scan")
              , (scanStop $ ScanGitFailed $ GitOutputUnexpected GitOutputUnexpectedData {read = ReadCommits, why = "nope"}, "scan")
              , (scanStop $ ScanFileUnreadable $ FileFailure "/r/a" NoPermission, "scan")
              , (psStop $ ProcessTableUnlisted $ FileFailure "/proc" NoPermission, "ps")
              , (psStop $ SocketTableUnread $ FileFailure "/proc/net/tcp" WrongKind, "ps")
              , (tokenStop "watch" GhNotInstalled, "watch")
              , (tokenStop "watch" $ GhNoToken 1, "watch")
              , (tokenStop "watch" $ GhNotStarted "why", "watch")
              , (launchRefusalStop $ GateStillRunning GateStillRunningData {name = demo, supervisor = identity7}, "gate launch")
              , (namedGateRefusalStop "gate log" $ NoSuchGate demo, "gate log")
              , (namedGateRefusalStop "gate forget" $ StillRunning demo, "gate forget")
              ]
                <> [(gateErrorStop "gate wait" $ GateError "/f" kind, "gate wait") | kind <- everyGateErrorKind]
                <> [(supervisorErrorStop failure, "gate run") | failure <- everySupervisorError]
        , testCase "the gate stop lines carry the facts: the next command whole, the pid, the wait, the log's last lines" $ do
            let running = renderStop $ launchRefusalStop $ GateStillRunning GateStillRunningData {name = demo, supervisor = identity7}
            assertContains "(supervisor pid 7)" running
            assertContains "next: agent-session-tools gate wait demo\n" running
            assertContains "next: agent-session-tools gate status\n" $
                renderStop $
                    namedGateRefusalStop "gate log" $
                        NoSuchGate demo
            assertContains "next: rm '/f'\n" $ renderStop $ gateErrorStop "gate launch" $ GateError "/f" NotRemoved
            let gone = renderStop $ gateErrorStop "gate launch" $ GateError "/r" $ RecordNotWritten notWritten
            assertContains "supervisor pid 7 exited before writing it; the log ends: # header | sh: x: not found" gone
            let stillLive = RecordNotWrittenData {supervisor = identity7, standing = Live, waited = Seconds 540, logTail = []}
                late = renderStop $ gateErrorStop "gate launch" $ GateError "/r" $ RecordNotWritten stillLive
            assertContains "is still running after 540 s without writing it; the log is empty" late
            assertContains "the record could not be used (/f); the state file does not decode (x)" $
                renderStop $
                    gateErrorStop "gate status" $
                        GateError "/f" $
                            RecordUnreadable $
                                StateUndecodable "x"
            assertContains "(the command); x is not installed" $
                renderStop $
                    supervisorErrorStop $
                        CommandNotStarted $
                            ProgramNotFound "x"
        ]
  where
    doctorNext = Just $ NextCommand "agent-session-tools doctor"
    notARepository = GitExited GitExitedData {read = ReadRoot, code = code128, line = "fatal: not a repository"}
    code128 = fromMaybe (error "nonzero") $ parseNonZeroExit 128
    code3 = fromMaybe (error "nonzero") $ parseNonZeroExit 3
    everyReason =
        [ OriginMatchesNoProfile "git@github.com:example-org/example-repo.git"
        , OriginUnreadable notARepository
        , NotLoggedIn
        , TokenUnreadable
        , StateDirNotWritable "/state/x"
        , ProgramMissing "git"
        , ProgramExited ProgramExitedData {program = "gh", code = code3, line = "boom"}
        , ProgramNotStartable ProgramNotStartedData {program = "gh", why = "a fault"}
        ]
    everyLiveness = [Running, Passed, Failed code3, Vanished]
    everyGateErrorKind =
        [ RecordUnreadable $ StateUndecodable "name"
        , LogUnreadable NoPermission
        , LogNotThisLaunch
        , GatesUnlisted NoPermission
        , NotRemoved
        , SupervisorNotStarted $ LogFileUnopened LogFileUnopenedData {path = "/l", problem = NoPermission}
        , RecordNotWritten notWritten
        ]
    everySupervisorError =
        [ OwnIdentityUnread "no pid"
        , TreeStateUnread notARepository
        , LogUnappendable $ FileFailure "/l" DiskFull
        , CommandNotStarted $ ProgramNotFound "x"
        , RecordUnwritable $ StateFailure "/r" $ StateUnwritable NoPermission
        ]
    notWritten =
        RecordNotWrittenData
            { supervisor = identity7
            , standing = Gone
            , waited = Seconds 540
            , logTail = ["# header", "sh: x: not found"]
            }
    identity7 = ProcessIdentity {pid = Pid 7, startTicks = StartTicks 100}
    modified = StatusRow {index = Unmodified, workTree = Modified, path = "src/a.hs", renamedFrom = Nothing}
    renamed = StatusRow {index = Renamed, workTree = Unmodified, path = "new.hs", renamedFrom = Just "old.hs"}
    launched =
        Launched
            { name = demo
            , supervisor = identity7
            , process = ProcessIdentity {pid = Pid 8, startTicks = StartTicks 101}
            , cwd = "/srv/example-repo"
            , command = Argv "sh" ["-c", "exit 3"]
            , logPath = "/tmp/demo.log"
            , startedAt = utc 8 0
            , tree = Clean
            , exited = Just Exited {at = utc 8 1, code = 3}
            }
    longer = gateName "longname"


-- | The gate tests name.
demo :: GateName
demo = gateName "demo"


-- | A gate name from a literal.
gateName :: Text -> GateName
gateName = either (error . T.unpack) id . parseGateName


-- | A report with every result kind.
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
        }


-- | A term from its spelling.
term :: Text -> Term
term = either (error . T.unpack) id . parseTerm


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
  where
    port = either (error . T.unpack) id . parsePort
