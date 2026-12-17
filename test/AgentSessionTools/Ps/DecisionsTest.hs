{- | The @ps@ decisions, under the command's own module name so the suite
may import the Internal module (the fence admits a test named under
@AgentSessionTools.Ps@): the pid an entry names; the working-directory
test by path segments; the cmdline split, an argument with spaces inside
it kept whole; the port's range; a socket-table row in LISTEN state and
one not, an IPv6 row, a port past 65535 refused; the inode an fd link
names; the join of the listeners to a process's fds. The process-table
line itself is read by the core's 'parseProcessIdentity', tested beside
it in "AgentSessionTools.ProcessTest".
-}
module AgentSessionTools.Ps.DecisionsTest
    ( tests
    ) where

import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft)
import AgentSessionTools.Process (Argv (..), Pid (..))
import AgentSessionTools.Ps.Internal.Proc
    ( Listener (..)
    , Port (unPort)
    , SocketInode (..)
    , entryPid
    , listenState
    , listeners
    , listeningPorts
    , parseCmdline
    , parseListener
    , parsePort
    , socketInode
    , underRoot
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Ps decisions"
        [ testCase "a process-table entry of digits alone names a pid; net, self, an empty name and 12a name none" $ do
            entryPid "1234" @?= Just (Pid 1234)
            mapM_ (\name -> entryPid name @?= Nothing) ["net", "self", "thread-self", "", "12a"]
        , testCase "a cwd is under the root by segments: the root and below, not a sibling with the root's prefix" $ do
            mapM_ (\cwd -> underRoot root cwd @?= True) [root, root <> "/", root <> "/src/deep"]
            mapM_ (\cwd -> underRoot root cwd @?= False) ["/srv", "/srv/example-repo-2", "/", "/srv/example-repo-2/src"]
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
                (\target -> socketInode target @?= Nothing)
                ["/dev/null", "pipe:[8]", "socket:[x]", "anon_inode:[eventpoll]", "socket:[]"]
        , testCase "the ports a process listens on: its fds' listeners, each once, ascending; no fds is no port" $ do
            let held = [listener 1 9090, listener 2 8080, listener 3 9090, listener 4 7070]
            listeningPorts held (map SocketInode [3, 1, 2, 2, 9]) @?= [port 8080, port 9090]
            listeningPorts held [] @?= []
            listeningPorts [] [SocketInode 1] @?= []
        ]


-- | The checkout root the cases use.
root :: FilePath
root = "/srv/example-repo"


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


-- | A listener on the port under the inode.
listener :: Int -> Int -> Listener
listener inode number = Listener {inode = SocketInode inode, port = port number}


-- | A port from a literal.
port :: Int -> Port
port = either (error . T.unpack) id . parsePort
