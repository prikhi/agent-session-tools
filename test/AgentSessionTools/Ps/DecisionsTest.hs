{- | The @ps@ decisions, under the command's own module name so the suite
may import the Internal module (the fence admits a test named under
@AgentSessionTools.Ps@): where the tables are; the pid an entry names;
the working-directory test by path segments; the cmdline split, an
argument with spaces inside it kept whole; the port's range; a
socket-table row in LISTEN state and one not, an IPv6 row, a port past
65535 refused; the inode an fd link names; the join of the listeners to
a process's fds; the reading a failed read settles to, and the process
a reading lists. The process-table line itself is read by the core's
'parseProcessIdentity', tested beside it in
"AgentSessionTools.ProcessTest".
-}
module AgentSessionTools.Ps.DecisionsTest
    ( tests
    ) where

import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft)
import AgentSessionTools.Build (anyAddress6, header, port, root, row)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Process (Argv (..), Pid (..), ProcessIdentity (..), StartTicks (..))
import AgentSessionTools.Ps.Internal.Proc
    ( Listener (..)
    , Port (unPort)
    , ProcessReading (..)
    , RunningProcess (..)
    , SocketInode (..)
    , entryPid
    , listedProcess
    , listenState
    , listeners
    , listeningPorts
    , parseCmdline
    , parseListener
    , parsePort
    , processTable
    , readingOf
    , socketInode
    , socketTables
    , underRoot
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Ps decisions"
        [ testCase "the process table is /proc, and the socket tables are its net/tcp and net/tcp6" $ do
            processTable @?= "/proc"
            socketTables @?= ["/proc/net/tcp", "/proc/net/tcp6"]
        , testCase "an entry of digits alone names a pid; net, self, an empty name, 12a and 2^64 name none" $ do
            entryPid "1234" @?= Just (Pid 1234)
            mapM_
                (\name -> assertEqual name Nothing $ entryPid name)
                ["net", "self", "thread-self", "", "12a", "18446744073709551616"]
        , testCase "a cwd is under the root by segments: the root and below, not a sibling with the root's prefix" $ do
            mapM_ (\cwd -> assertEqual cwd True $ underRoot root cwd) [root, root <> "/", root <> "/src/deep"]
            mapM_
                (\cwd -> assertEqual cwd False $ underRoot root cwd)
                ["/srv", "/srv/example-repo-2", "/", "/srv/example-repo-2/src"]
            underRoot (root <> "/") root @?= True
        , testCase "a cmdline splits at NULs, spaces in an argument kept; empty is no argv; no NULs is one word" $ do
            parseCmdline "sh\0-c\0cd /srv && exec sleep 30\0" @?= Just (Argv "sh" ["-c", "cd /srv && exec sleep 30"])
            parseCmdline "sleep\0\&30\0" @?= Just (Argv "sleep" ["30"])
            parseCmdline "a\0\0b\0" @?= Just (Argv "a" ["", "b"])
            parseCmdline "" @?= Nothing
            parseCmdline "sshd: user [priv]" @?= Just (Argv "sshd: user [priv]" [])
        , testCase "a port is 1 to 65535; 0, 65536 and a negative number are refused by name" $ do
            fmap (.unPort) (parsePort 1) @?= Right 1
            fmap (.unPort) (parsePort 65535) @?= Right 65535
            mapM_ (\number -> assertContains "not a TCP port" =<< assertLeft (parsePort number)) [0, 65536, -1]
        , testCase "a 0A (LISTEN) row is a listener: inode and hex port; a connected row and the header are not" $ do
            listenState @?= "0A"
            parseListener (row "0100007F:1F90" "00000000:0000" "0A" "12345") @?= Just (listener 12345 8080)
            parseListener (row "0100007F:1F91" "0100007F:C350" "01" "12346") @?= Nothing
            parseListener header @?= Nothing
            parseListener "" @?= Nothing
        , testCase "an IPv6 row is a listener; a port past 65535 or 0, or an inode that is no number, is not" $ do
            parseListener (row (anyAddress6 <> ":2382") (anyAddress6 <> ":0000") "0A" "222")
                @?= Just (listener 222 9090)
            parseListener (row "0100007F:1FFFF" "00000000:0000" "0A" "12345") @?= Nothing
            parseListener (row "0100007F:0000" "00000000:0000" "0A" "12345") @?= Nothing
            parseListener (row "0100007F:1F90" "00000000:0000" "0A" "x") @?= Nothing
        , testCase "a table's listeners are its LISTEN rows in order, the header and the other sockets dropped" $ do
            let table =
                    T.unlines
                        [ header
                        , row "0100007F:1F90" "00000000:0000" "0A" "1"
                        , row "0100007F:1F91" "0100007F:C350" "01" "2"
                        , row "00000000:0050" "00000000:0000" "0A" "3"
                        ]
            listeners table @?= [listener 1 8080, listener 3 80]
        , testCase "an fd link to socket:[N] names inode N; /dev/null, a pipe and an unnumbered socket name none" $ do
            socketInode "socket:[12345]" @?= Just (SocketInode 12345)
            mapM_
                (\target -> assertEqual target Nothing $ socketInode target)
                ["/dev/null", "pipe:[8]", "socket:[x]", "anon_inode:[eventpoll]", "socket:[]"]
        , testCase "the ports a process listens on: its fds' listeners, each once, ascending; no fds is no port" $ do
            let listening = [listener 1 9090, listener 2 8080, listener 3 9090, listener 4 7070]
            listeningPorts listening (map SocketInode [3, 1, 2, 2, 9]) @?= [port 8080, port 9090]
            listeningPorts listening [] @?= []
            listeningPorts [] [SocketInode 1] @?= []
        , testCase "a failed read settles the reading: a missing file is the process gone, left out; else unreadable" $
            mapM_
                (\(problem, reading) -> assertEqual (show problem) reading $ readingOf $ FileFailure cwdOf7 problem)
                [ (Missing, LeftOut)
                , (NoPermission, Unreadable)
                , (WrongKind, Unreadable)
                , (AlreadyThere, Unreadable)
                , (DiskFull, Unreadable)
                , (OtherIO "x", Unreadable)
                ]
        , testCase "a reading lists its process when it is listed, and nothing when left out or unreadable" $ do
            listedProcess (Listed process) @?= Just process
            listedProcess LeftOut @?= Nothing
            listedProcess Unreadable @?= Nothing
        ]
  where
    cwdOf7 = "/proc/7/cwd"
    process =
        RunningProcess
            { identity = ProcessIdentity {pid = Pid 7, startTicks = StartTicks 100}
            , argv = Argv "sleep" ["30"]
            , ports = [port 8080]
            }


-- | A listener on the port under the inode.
listener :: Int -> Int -> Listener
listener inode number = Listener {inode = SocketInode inode, port = port number}
