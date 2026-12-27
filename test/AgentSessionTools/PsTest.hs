{- | @ps@ on the fakes, whose disk holds a process table and the two
socket tables and whose links hold each process's @cwd@ and @fd@
targets: one case per reading (listed with two ports, elsewhere,
unreadable, a kernel thread, gone mid-read), per error constructor and
per exit, no GitHub call, and the golden of the @--json@ form. Then the
real @/proc@, on the suite's one thread: a child started in a temporary
directory through the logged run is listed with its argv and identity,
and the suite's own process is left out. The one choice here: the
live-port join is seen on the fakes alone, since a listener the suite
could start is its own socket, on the one process the listing leaves
out.
-}
module AgentSessionTools.PsTest
    ( tests
    ) where

import Data.ByteString (ByteString)
import Data.List (nub)
import Data.Text (Text)
import Effectful (runEff, runPureEff)
import System.Directory (canonicalizePath)
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertEqual, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertRight, assertVerdictAscii)
import AgentSessionTools.Build (anyAddress6, header, port, root, row, statLine)
import AgentSessionTools.Cli.Gate (psExitHelp, psRequests)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake (World (..), emptyWorld, isGitHubCall, runFake, runFilesFake)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), readLink, runFilesIO)
import AgentSessionTools.GitHub.Fake (runActivityFake, runPullsFake)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process
    ( Argv (..)
    , Logged (..)
    , LoggedRun (..)
    , Pid (..)
    , ProcessIdentity (..)
    , StartTicks (..)
    , runLogged
    , runProcessIO
    , runProgram
    )
import AgentSessionTools.Process.Identity (ownProcStatPath, parseProcessIdentity, procStatPath)
import AgentSessionTools.Ps (PsError (..), PsInput (..), PsReport (..), RunningProcess (..), ps, psErrorExit, psExit)
import AgentSessionTools.Render (renderPs)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Ps"
        [ testGroup "on the fakes" fakeTests
        , testGroup "on the real process table" realTests
        ]


-- | @ps@ over the fake process table.
fakeTests :: [TestTree]
fakeTests =
    [ testCase "the process under the root is listed whole; the others are left out, the unreadable ones counted" $ do
        report <- assertRight $ run fakeTable
        report @?= PsReport {root, processes = [underRootProcess], unreadable = 3}
        exitCode (psExit report) @?= exitCode Done
        assertVerdictAscii $ renderPs report
        assertGolden "ps.json" report
    , testCase "an argv word holding a newline is exact in the report, and its text row is one line with ?" $ do
        let holding = ["sh", "-c", "sleep 20\n#newline-in-argv"]
            broken = fakeTable {disk = Map.insert (cmdlineOf 100) (cmdline holding) fakeTable.disk}
        report <- assertRight $ run broken
        map (.argv) report.processes @?= [Argv "sh" ["-c", "sleep 20\n#newline-in-argv"]]
        drop 1 (T.lines $ renderPs report) @?= ["100  8080,9090  sh -c sleep 20?#newline-in-argv"]
    , testCase "an fd link that cannot be followed is skipped, and the other fds' ports kept" $ do
        report <- assertRight $ run fakeTable {readRefused = refuse "/proc/100/fd/4"}
        map (.ports) report.processes @?= [[port 8080]]
    , testCase "the listing's own process, the pid its own process-table line names, is left out; the others stay" $ do
        let ownIs100 =
                fakeTable
                    { disk =
                        Map.union
                            ( Map.fromList
                                [ (ownProcStatPath, statLine 100 1000)
                                , (procStatPath $ Pid 101, statLine 101 1010)
                                , (cmdlineOf 101, cmdline ["sleep", "101"])
                                ]
                            )
                            fakeTable.disk
                    , links = Map.union links101 fakeTable.links
                    }
            links101 = Map.fromList [("/proc/101/cwd", root), ("/proc/101/fd/0", "/dev/null")]
        report <- assertRight $ run ownIs100
        map (.identity.pid) report.processes @?= [Pid 101]
    , testCase "a process table with no process is an empty listing with no count" $ do
        let ownLine = (ownProcStatPath, statLine 999 9)
            tablesOnly = emptyWorld {disk = Map.fromList [(tcp4, tcpTable), (tcp6, tcp6Table), ownLine]}
        run tablesOnly @?= Right PsReport {root, processes = [], unreadable = 0}
    , testCase "a table unlisted or unreadable stops the listing by name; a missing tcp6 is no rows" $ do
        run fakeTable {readRefused = refuse processTablePath}
            @?= Left (ProcessTableUnlisted $ FileFailure processTablePath NoPermission)
        run fakeTable {readRefused = refuse tcp6} @?= Left (SocketTableUnread $ FileFailure tcp6 NoPermission)
        fmap (map (.ports) . (.processes)) (run fakeTable {disk = Map.delete tcp6 fakeTable.disk})
            @?= Right [[port 8080]]
    , testCase "the own process-table line unreadable, or not parsing, stops the listing naming it" $ do
        run fakeTable {readRefused = refuse ownProcStatPath}
            @?= Left (OwnPidUnread $ FileFailure ownProcStatPath NoPermission)
        run fakeTable {disk = Map.insert ownProcStatPath "garbage\n" fakeTable.disk}
            @?= Left (OwnPidUnparsed "no pid in field 1 of: garbage")
    , testCase "every listing error exits 6, by enumeration" $
        mapM_
            (\failure -> assertEqual (show failure) (exitCode Unreachable) $ exitCode $ psErrorExit failure)
            [ ProcessTableUnlisted $ FileFailure processTablePath NoPermission
            , SocketTableUnread $ FileFailure tcp6 WrongKind
            , OwnPidUnread $ FileFailure ownProcStatPath NoPermission
            , OwnPidUnparsed "no pid"
            ]
    , testCase "the listing makes no GitHub call, as psRequests says" $ do
        let (_, _, calls) =
                runPureEff $ runFake fakeTable $ runPullsFake $ runActivityFake $ runFilesFake $ ps PsInput {root}
        length (filter isGitHubCall calls) @?= psRequests
    , testCase "the exits the reports of ps produce are exactly its help's list" $ do
        report <- assertRight $ run fakeTable
        -- The report as read and one emptied: the exit is one constant, whatever the report holds.
        nub [psExit report, psExit report {processes = []}] @?= map fst psExitHelp
    ]
  where
    run world = let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ ps PsInput {root} in got
    refuse path candidate = if candidate == path then Just NoPermission else Nothing


-- | @ps@ over the real @/proc@, serialized by the suite's one thread.
realTests :: [TestTree]
realTests =
    [ testCase "a child in a temporary directory is listed with the argv and identity /proc holds; the suite is not" $
        withSystemTempDirectory "ps" $ \directory -> do
            temporary <- canonicalizePath directory
            own <- ownIdentity
            logged <-
                assertRight
                    =<< runEff
                        ( runFilesIO $
                            runProcessIO $
                                runLogged
                                    LoggedRun {argv = child, directory = temporary, logFile = temporary </> "sleep.log"}
                                    ( \started -> do
                                        listed <- ps PsInput {root = temporary}
                                        _ <- runProgram $ Argv "sh" ["-c", "kill " <> T.pack (show started.pid.unPid)]
                                        pure (started, listed)
                                    )
                        )
            let (started, listed) = logged.atStart
            report <- assertRight listed
            report.root @?= temporary
            map (.identity) report.processes @?= [started]
            map (.argv) report.processes @?= [child]
            map (.ports) report.processes @?= [[]]
            assertBool "the suite's own process, whose working directory is elsewhere, is not listed" $
                own `notElem` map (.identity) report.processes
    , testCase "with the own working directory as the root, the suite's own process is left out of the listing" $ do
        own <- ownIdentity
        cwd <- assertRight =<< runEff (runFilesIO $ readLink ownCwdPath)
        report <- assertRight =<< runEff (runFilesIO $ ps PsInput {root = cwd})
        assertBool ("the suite's own pid " <> show own.pid.unPid <> " among the listing under its own directory") $
            own `notElem` map (.identity) report.processes
    ]
  where
    child = Argv "sleep" ["30"]


-- | The suite's own identity, from its own line of the process table.
ownIdentity :: IO ProcessIdentity
ownIdentity = assertRight . parseProcessIdentity . TE.decodeUtf8 =<< BS.readFile ownProcStatPath


-- | The link to the running process's own working directory.
ownCwdPath :: FilePath
ownCwdPath = "/proc/self/cwd"


-- | The process table's path, which the error cases refuse; spelled
-- here, outside the fence, as the decisions test pins it.
processTablePath :: FilePath
processTablePath = "/proc"


-- | The IPv4 socket table's path.
tcp4 :: FilePath
tcp4 = "/proc/net/tcp"


-- | The IPv6 socket table's path.
tcp6 :: FilePath
tcp6 = "/proc/net/tcp6"


-- | The fake process table. Pid 100 runs under the root, listening on
-- 8080 (IPv4) and 9090 (IPv6), the first socket held under two fds,
-- with a connected socket, a listening socket nobody holds (on 9000) and
-- @/dev/null@ beside them; pid 200 runs elsewhere; pid 300's @cwd@ and
-- pid 600's @fd@ directory the account may not read, and pid 800's
-- @stat@ line does not parse; pid 2 is a kernel thread, whose @cwd@ the
-- account may not read either; pid 400 exited after the listing (its
-- @cmdline@ alone remains), pid 500 before its @cmdline@ was read, pid
-- 700 before its @stat@ line was; @net@ and @self@ are entries that name
-- no process.
fakeTable :: World
fakeTable =
    emptyWorld
        { disk =
            Map.fromList
                [ (procStatPath $ Pid 100, statLine 100 1000)
                , (cmdlineOf 100, cmdline ["sh", "-c", "exec sleep 30"])
                , (procStatPath $ Pid 200, statLine 200 2000)
                , (cmdlineOf 200, cmdline ["sleep", "30"])
                , (procStatPath $ Pid 300, statLine 300 3000)
                , (cmdlineOf 300, cmdline ["/usr/lib/systemd/systemd"])
                , (procStatPath $ Pid 600, statLine 600 6000)
                , (cmdlineOf 600, cmdline ["sleep", "60"])
                , (procStatPath $ Pid 2, statLine 2 1)
                , (cmdlineOf 2, "")
                , (cmdlineOf 400, cmdline ["sleep", "40"])
                , (cmdlineOf 700, cmdline ["sleep", "70"])
                , (procStatPath $ Pid 800, "garbage\n")
                , (cmdlineOf 800, cmdline ["sleep", "80"])
                , (tcp4, tcpTable)
                , (tcp6, tcp6Table)
                , ("/proc/self/stat", statLine 999 9)
                ]
        , links =
            Map.fromList
                [ ("/proc/100/cwd", root </> "src")
                , ("/proc/100/fd/0", "/dev/null")
                , ("/proc/100/fd/3", "socket:[111]")
                , ("/proc/100/fd/4", "socket:[222]")
                , ("/proc/100/fd/5", "socket:[333]")
                , ("/proc/100/fd/6", "socket:[111]")
                , ("/proc/200/cwd", "/elsewhere")
                , ("/proc/300/cwd", "/")
                , ("/proc/600/cwd", root)
                , ("/proc/2/cwd", "/")
                , ("/proc/500/cwd", root)
                , ("/proc/700/cwd", root)
                , ("/proc/800/cwd", root)
                ]
        , readRefused = \path ->
            if path `elem` ["/proc/300/cwd", "/proc/600/fd", "/proc/2/cwd"] then Just NoPermission else Nothing
        }


-- | The one process the fake table lists: pid 100 at ticks 1000, its
-- argv, its two ports.
underRootProcess :: RunningProcess
underRootProcess =
    RunningProcess
        { identity = ProcessIdentity {pid = Pid 100, startTicks = StartTicks 1000}
        , argv = Argv "sh" ["-c", "exec sleep 30"]
        , ports = map port [8080, 9090]
        }


-- | The IPv4 socket table: inode 111 listening on 8080, inode 333
-- connected on 8081, inode 444 listening on 9000.
tcpTable :: ByteString
tcpTable =
    TE.encodeUtf8 $
        T.unlines
            [ header
            , row "0100007F:1F90" "00000000:0000" "0A" "111"
            , row "0100007F:1F91" "0100007F:C350" "01" "333"
            , row "0100007F:2328" "00000000:0000" "0A" "444"
            ]


-- | The IPv6 socket table: inode 222 listening on 9090 on every address.
tcp6Table :: ByteString
tcp6Table = TE.encodeUtf8 $ T.unlines [header, row (anyAddress6 <> ":2382") (anyAddress6 <> ":0000") "0A" "222"]


-- | A process's @cmdline@ path.
cmdlineOf :: Int -> FilePath
cmdlineOf pid = "/proc/" <> show pid <> "/cmdline"


-- | A @cmdline@ file's bytes: each word followed by a NUL.
cmdline :: [Text] -> ByteString
cmdline = BS.concat . map ((<> "\0") . TE.encodeUtf8)
