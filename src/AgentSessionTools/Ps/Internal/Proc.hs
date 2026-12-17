{- | What @/proc@ says, parsed, for @ps@: where the process table and
the socket tables are; the pid a process-table entry names; whether a
working directory is at or under the checkout root; the argv a
@cmdline@ file holds; the listening sockets of a TCP socket table
(@/proc/net/tcp@ and @tcp6@), each with its inode and the port it
listens on; the socket inode an @fd@ link names; the ports a process's
sockets listen on; and what reading one process found, with the reading
a failed read settles to. Pure; the reads are in "AgentSessionTools.Ps".
'Port' and 'RunningProcess' live here, beside the parsers that build
them, and are re-exported by "AgentSessionTools.Ps".
-}
module AgentSessionTools.Ps.Internal.Proc
    ( processTable
    , socketTables
    , entryPid
    , underRoot
    , parseCmdline
    , Port (unPort)
    , parsePort
    , SocketInode (..)
    , Listener (..)
    , listenState
    , parseListener
    , listeners
    , socketInode
    , listeningPorts
    , RunningProcess (..)
    , ProcessReading (..)
    , readingOf
    , listedProcess
    ) where

import Data.Aeson (ToJSON)
import Data.ByteString (ByteString)
import Data.Char (isDigit, isHexDigit)
import Data.List (isPrefixOf)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import GHC.Generics (Generic)
import Numeric (readHex)
import System.FilePath (splitDirectories, (</>))
import Text.Read (readMaybe)

import Data.ByteString qualified as BS
import Data.Set qualified as Set
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Process (Argv (..), Pid (..), ProcessIdentity)
import AgentSessionTools.Text (decodeLenient, showText)


-- | The process table: @/proc@ (@proc(5)@), the directory under which
-- 'AgentSessionTools.Process.procStatPath' names each process's line.
processTable :: FilePath
processTable = "/proc"


-- | The TCP socket tables under the process table (@proc_pid_net(5)@):
-- IPv4, then IPv6. A @/proc@ with no @net@ at all (a container that
-- hides it) has neither; the listing then reads both as missing and
-- lists every process with no port, which the report cannot tell from
-- no listener.
socketTables :: [FilePath]
socketTables = [processTable </> "net" </> "tcp", processTable </> "net" </> "tcp6"]


-- | The pid a process-table entry names: a name of digits alone
-- (@proc_pid(5)@: one numerical subdirectory per running process, named
-- by its pid). From @1234@ the pid is 1234; @net@, @self@ and
-- @thread-self@ name none.
entryPid :: FilePath -> Maybe Pid
entryPid name
    | not (null name) && all isDigit name = Pid <$> readMaybe name
    | otherwise = Nothing


-- | Whether a working directory is the root or under it, compared by
-- path segments, so a sibling whose name begins with the root's is not
-- under it and a trailing slash on either side does not matter. From the
-- root @/srv/example-repo@, @/srv/example-repo/src@ and the root itself
-- are under it; @/srv@ and @/srv/example-repo-2@ are not.
underRoot :: FilePath -> FilePath -> Bool
underRoot root cwd = splitDirectories root `isPrefixOf` splitDirectories cwd


-- | The argv a @/proc/<pid>/cmdline@ file holds (@proc_pid_cmdline(5)@:
-- the strings separated by NUL bytes, with a further NUL after the
-- last): the words between its NUL bytes, decoded leniently, the first
-- the program; 'Nothing' for an empty file, which a zombie's is by that
-- page and a kernel thread's is too. From
-- @sh\\0-c\\0exec sleep 30\\0@ the program is @sh@ with the arguments
-- @-c@ and @exec sleep 30@; a process that rewrote its argv without
-- NULs is one word.
parseCmdline :: ByteString -> Maybe Argv
parseCmdline bytes = case map decodeLenient $ withoutTrailing $ BS.split 0 bytes of
    program : arguments -> Just Argv {program = T.unpack program, arguments}
    [] -> Nothing
  where
    -- The file ends in a NUL, so the split ends in an empty word that
    -- is no argument; an empty word before it is an empty argument.
    withoutTrailing words' = case reverse words' of
        "" : rest -> reverse rest
        _ -> words'


-- | A TCP port, 1 to 65535, built by its parser.
newtype Port = Port {unPort :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A port from a number: 1 to 65535, what a TCP header's 16-bit port
-- field holds (RFC 9293, section 3.1: "Source Port: 16 bits") less 0,
-- which no socket listens on. From 8080 the port is 8080; 0 and 65536
-- are refused.
parsePort :: Int -> Either Text Port
parsePort number
    | number >= 1 && number <= 65535 = Right $ Port number
    | otherwise = Left $ "not a TCP port (1 to 65535): " <> showText number


-- | A socket's inode number, which its row of a socket table and the
-- @socket:[N]@ link of every fd that holds it share.
newtype SocketInode = SocketInode {unSocketInode :: Int}
    deriving stock (Eq, Ord, Show)


-- | A TCP socket that listens: its inode and its port.
data Listener = Listener
    { inode :: SocketInode
    -- ^ The socket's inode.
    , port :: Port
    -- ^ The local port it listens on.
    }
    deriving stock (Eq, Show)


-- | The state a listening socket's row shows: @0A@, the kernel's
-- @TCP_LISTEN@ (10 in @include/net/tcp_states.h@) as two hex digits.
listenState :: Text
listenState = "0A"


-- | The listener a row of @/proc/net/tcp@ or @/proc/net/tcp6@ describes,
-- or 'Nothing' for the header line, a socket in another state, or a row
-- in another form. The row's words, as the table's own header line names
-- them (@sl local_address rem_address st tx_queue rx_queue tr tm->when
-- retrnsmt uid timeout inode@, written by the kernel's
-- @net\/ipv4\/tcp_ipv4.c@): the slot, the local address and port
-- (@ADDR:PORT@, both hex, the address 8 digits or 32), the remote pair,
-- the state as two hex digits, the queues, the timer, the retransmits,
-- the uid, the timeout, then the inode in decimal. From
-- @0: 0100007F:1F90 00000000:0000 0A 00000000:00000000 00:00000000 00000000 1000 0 12345 1@
-- the listener is inode 12345 on port 8080; the same row in state @01@
-- is 'Nothing'.
parseListener :: Text -> Maybe Listener
parseListener row = case T.words row of
    _slot : local : _remote : state : _queues : _timer : _retransmits : _uid : _timeout : rawInode : _
        | state == listenState -> do
            port <- either (const Nothing) Just . parsePort =<< portFromHexadecimal local
            inode <- SocketInode <$> readDecimal rawInode
            pure Listener {inode, port}
    _ -> Nothing
  where
    -- The port is the hex after the last colon.
    portFromHexadecimal local = case T.breakOnEnd ":" local of
        (_, hex)
            | not (T.null hex) && T.all isHexDigit hex
            , [(number, "")] <- readHex (T.unpack hex) ->
                Just number
        _ -> Nothing


-- | Every listener a socket table holds, in the table's order: each line
-- through 'parseListener', the header and the other sockets dropped.
listeners :: Text -> [Listener]
listeners = mapMaybe parseListener . T.lines


-- | The socket inode an fd link names (@proc_pid_fd(5)@: a link to a
-- socket reads @socket:[inode]@), or 'Nothing' for a link to anything
-- else. From @socket:[12345]@ it is 12345; @/dev/null@ and @pipe:[8]@
-- name none.
socketInode :: FilePath -> Maybe SocketInode
socketInode target =
    SocketInode <$> (T.stripPrefix "socket:[" (T.pack target) >>= T.stripSuffix "]" >>= readDecimal)


-- | The ports a process listens on: those of the listeners whose socket
-- is among its fds' inodes, each port once, ascending. From listeners on
-- 8080 (inode 1) and 9090 (inode 2) and fds holding inodes 2 and 3 the
-- ports are 9090.
listeningPorts :: [Listener] -> [SocketInode] -> [Port]
listeningPorts listening inodes =
    Set.toAscList $ Set.fromList [listener.port | listener <- listening, listener.inode `Set.member` wanted]
  where
    wanted = Set.fromList inodes


-- | One line of @ps@: a process whose working directory is at or under
-- the checkout root.
data RunningProcess = RunningProcess
    { identity :: ProcessIdentity
    -- ^ Its pid and start ticks, as the process table identifies it.
    , argv :: Argv
    -- ^ Its program and arguments, as its @cmdline@ holds them.
    , ports :: [Port]
    -- ^ The TCP ports it listens on, ascending, from the socket tables.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RunningProcess


-- | What reading one process found.
data ProcessReading
    = -- | It runs at or under the root: its row of the listing, a
      -- 'RunningProcess'.
      Listed RunningProcess
    | -- | Its working directory is elsewhere, it is a kernel thread, or
      -- it exited between the listing and its reads.
      LeftOut
    | -- | The account may not read it (another user's), or its @stat@
      -- line does not parse.
      Unreadable
    deriving stock (Eq, Show)


-- | The reading a failed read of one of a process's files settles to: a
-- file that is missing is the process gone between the listing and the
-- read, left out; any other problem (permission denied, above all) is
-- the account's, unreadable. From @/proc/7/cwd@ missing the reading is
-- left out; from it refused by permission, unreadable.
readingOf :: FileFailure -> ProcessReading
readingOf failure = case failure.problem of
    Missing -> LeftOut
    NoPermission -> Unreadable
    WrongKind -> Unreadable
    AlreadyThere -> Unreadable
    DiskFull -> Unreadable
    OtherIO _ -> Unreadable


-- | The process a reading lists, if it lists one: from a listed process
-- the process; from a reading left out or unreadable, 'Nothing'.
listedProcess :: ProcessReading -> Maybe RunningProcess
listedProcess = \case
    Listed process -> Just process
    LeftOut -> Nothing
    Unreadable -> Nothing


-- | A number from decimal digits alone.
readDecimal :: Text -> Maybe Int
readDecimal digits
    | not (T.null digits) && T.all isDigit digits = readMaybe $ T.unpack digits
    | otherwise = Nothing
