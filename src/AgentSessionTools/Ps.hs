{- | @agent-session-tools ps@: every process whose working directory is
at or under the checkout root, with its identity (its pid and start
ticks, from its line of the process table), its argv and the TCP ports
it listens on, so a pause or a kill decision reads from one typed
report. Every read is of @/proc@ through 'Files': the listing's own
line (@self/stat@, for the pid it leaves out: its own), the table's
listing, then the socket tables (@net/tcp@ and @net/tcp6@) for the
listening sockets, then per process its @cmdline@, its @cwd@ link, its
@stat@ line and its @fd@ links, whose @socket:[N]@ targets are joined to
the listeners. A process the account may not read (another user's) is
left out and counted, so an empty list is not read as nothing running; a
kernel thread (an empty cmdline), a process gone between the listing
and its reads, and the listing itself are left out. Nothing is killed;
nothing is written. What @/proc@ says is parsed by
"AgentSessionTools.Ps.Internal.Proc", whose 'Port' is re-exported here.
-}
module AgentSessionTools.Ps
    ( -- * The report
      PsReport (..)
    , RunningProcess (..)
    , Port (unPort)
    , parsePort
    , psExit

      -- * Running the listing
    , PsInput (..)
    , ps
    , processTable
    , socketTables
    , PsError (..)
    , psErrorExit
    ) where

import Control.Monad (unless)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (except, runExceptT, throwE)
import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Either (rights)
import Data.List (sort)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath (takeDirectory, (</>))

import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, listEntries, readBytes, readLink)
import AgentSessionTools.Process (Argv, Pid, ProcessIdentity (..), ownProcStatPath, parseProcessIdentity, procStatPath)
import AgentSessionTools.Ps.Internal.Proc
    ( Listener
    , Port (unPort)
    , entryPid
    , listeners
    , listeningPorts
    , parseCmdline
    , parsePort
    , socketInode
    , underRoot
    )


-- | What @ps@ found: the processes under the root, and how many the
-- account could not read.
data PsReport = PsReport
    { root :: FilePath
    -- ^ The checkout root the working directories were matched against.
    , processes :: [RunningProcess]
    -- ^ Every process at or under the root, in pid order.
    , unreadable :: Int
    -- ^ Processes whose files the account may not read (another
    -- user's): each may run anywhere, so an empty list beside a count
    -- is not nothing running.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PsReport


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


-- | A listing is done, whatever it lists.
psExit :: PsReport -> Exit
psExit _ = Done


-- | What @ps@ needs.
newtype PsInput = PsInput
    { root :: FilePath
    -- ^ The checkout root, absolute.
    }
    deriving stock (Eq, Show)


-- | The process table: @/proc@, the directory under which
-- 'procStatPath' names each process's line.
processTable :: FilePath
processTable = "/proc"


-- | The TCP socket tables under the process table: IPv4, then IPv6.
socketTables :: [FilePath]
socketTables = [processTable </> "net" </> "tcp", processTable </> "net" </> "tcp6"]


-- | List: the own pid from the listing's own line of the process table,
-- the table's entries, the listeners of both socket tables (a table
-- that is not there, as @tcp6@ is not on a kernel without IPv6, holds
-- none), then each process but the listing's own read in pid order.
ps :: (Files :> es) => PsInput -> Eff es (Either PsError PsReport)
ps input = runExceptT $ do
    ownLine <- lift (readBytes ownProcStatPath) >>= except . first OwnPidUnread
    own <- except $ first OwnPidUnparsed $ parseProcessIdentity $ decode ownLine
    entries <- lift (listEntries processTable) >>= except . first ProcessTableUnlisted
    held <- concat <$> traverse socketTable socketTables
    readings <- lift $ traverse (readProcess input.root held) $ filter (/= own.pid) $ sort $ mapMaybe entryPid entries
    pure
        PsReport
            { root = input.root
            , processes = [process | Listed process <- readings]
            , unreadable = length [() | Unreadable <- readings]
            }
  where
    socketTable path =
        lift (readBytes path) >>= \case
            Left failure
                | failure.problem == Missing -> pure []
                | otherwise -> throwE $ SocketTableUnread failure
            Right bytes -> pure $ listeners $ decode bytes


-- | What reading one process found.
data ProcessReading
    = -- | It runs at or under the root: its line.
      Listed RunningProcess
    | -- | Its working directory is elsewhere, it is a kernel thread, or
      -- it exited between the listing and its reads.
      LeftOut
    | -- | The account may not read it: another user's.
      Unreadable
    deriving stock (Eq, Show)


-- | One process read in order, the first read that settles it ending
-- the reading: its @cmdline@ (empty: a kernel thread, left out), its
-- @cwd@ link (elsewhere: left out), its @stat@ line (its identity), then
-- its @fd@ links, whose socket inodes are joined to the listeners. A
-- read refused is unreadable; a file gone is the process gone, left
-- out; an fd link gone between the listing and its read is skipped.
readProcess :: (Files :> es) => FilePath -> [Listener] -> Pid -> Eff es ProcessReading
readProcess root held pid = either id id <$> runExceptT reading
  where
    reading = do
        cmdline <- file $ directory </> "cmdline"
        argv <- maybe (throwE LeftOut) pure $ parseCmdline cmdline
        cwd <- lift (readLink $ directory </> "cwd") >>= except . first settled
        unless (underRoot root cwd) $ throwE LeftOut
        line <- file $ procStatPath pid
        identity <- either (const $ throwE Unreadable) pure $ parseProcessIdentity $ decode line
        fds <- lift (listEntries fdDirectory) >>= except . first settled
        targets <- lift $ traverse (readLink . (fdDirectory </>)) fds
        let ports = listeningPorts held $ mapMaybe socketInode $ rights targets
        pure $ Listed RunningProcess {identity, argv, ports}
    directory = takeDirectory $ procStatPath pid
    fdDirectory = directory </> "fd"
    file path = lift (readBytes path) >>= except . first settled
    -- A file gone is the process gone; any other refusal is the
    -- account's.
    settled failure = if failure.problem == Missing then LeftOut else Unreadable


-- | Why the listing could not read.
data PsError
    = -- | The process table could not be listed.
      ProcessTableUnlisted FileFailure
    | -- | A socket table that is there could not be read.
      SocketTableUnread FileFailure
    | -- | The listing's own line of the process table, which names the
      -- pid it leaves out, could not be read.
      OwnPidUnread FileFailure
    | -- | The listing's own line of the process table does not parse:
      -- why.
      OwnPidUnparsed Text
    deriving stock (Eq, Show)


-- | A listing error is a read the tool could not make.
psErrorExit :: PsError -> Exit
psErrorExit = \case
    ProcessTableUnlisted _ -> Unreachable
    SocketTableUnread _ -> Unreachable
    OwnPidUnread _ -> Unreachable
    OwnPidUnparsed _ -> Unreachable


-- | Bytes as text, an invalid sequence replaced.
decode :: ByteString -> Text
decode = TE.decodeUtf8With TE.lenientDecode
