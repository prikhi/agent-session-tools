{- | @agent-session-tools ps@: every process whose working directory is
at or under the checkout root, with its identity (its pid and start
ticks, from its line of the process table), its argv and the TCP ports
it listens on (the listening rows of @/proc/net/tcp@ and @tcp6@ joined
to the socket inodes under its @fd@ directory), so a pause or a kill
decision reads from one typed report, whose exit function ('psExit') is
beside it; the listing takes a 'PsInput' (the root). Every read is of
@/proc@ through 'Files'; the reads and their order are 'ps' and
'readProcess'. The one choice here: a process the account may not read
(another user's) is left out and counted, so an empty @processes@ list
beside a nonzero count does not mean nothing runs under the root; a
kernel thread, a process gone mid-read and the listing itself are left
out uncounted. Nothing is killed; nothing is written. What @/proc@ says
is parsed by "AgentSessionTools.Ps.Internal.Proc", whose 'Port' and
'RunningProcess' are re-exported here. Why the listing could not read
('PsError': the process table unlisted, a socket table unread, the own
line unread or unparsed) has its exit function beside it.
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
    , PsError (..)
    , psErrorExit
    ) where

import Control.Monad (unless)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (except, runExceptT, throwE)
import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.Either (rights)
import Data.List (sort)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath (takeDirectory, (</>))

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, listEntries, readBytes, readLink)
import AgentSessionTools.Process.Identity
    ( Pid
    , ProcessIdentity (..)
    , ownProcStatPath
    , parseProcessIdentity
    , procStatPath
    )
import AgentSessionTools.Ps.Internal.Proc
    ( Listener
    , Port (unPort)
    , ProcessReading (..)
    , RunningProcess (..)
    , entryPid
    , listedProcess
    , listeners
    , listeningPorts
    , parseCmdline
    , parsePort
    , processTable
    , readingOf
    , socketInode
    , socketTables
    , underRoot
    )
import AgentSessionTools.Text (decodeLenient)


-- | What @ps@ found: the processes under the root, and how many the
-- account could not read.
data PsReport = PsReport
    { root :: FilePath
    -- ^ The checkout root the working directories were matched against.
    , processes :: [RunningProcess]
    -- ^ Every process at or under the root, in pid order.
    , unreadable :: Int
    -- ^ Processes whose files the account may not read (another user's),
    -- or whose @stat@ line does not parse: the working directory of each
    -- may be anywhere, the root included, so an empty list beside a
    -- nonzero count does not mean nothing runs under the root.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PsReport


-- | A listing is done, whatever it lists.
psExit :: PsReport -> Exit
psExit _ = Done


-- | What @ps@ needs.
newtype PsInput = PsInput
    { root :: FilePath
    -- ^ The checkout root, absolute.
    }
    deriving stock (Eq, Show)


-- | List: the own pid from the listing's own line of the process table,
-- the table's entries, the listeners of both socket tables (a table
-- that is not there, as @tcp6@ is not on a kernel without IPv6, holds
-- none), then each process but the listing's own read in pid order.
-- Answers a 'PsError' when the own line, the table's listing or a socket
-- table that is there could not be read.
ps :: (Files :> es) => PsInput -> Eff es (Either PsError PsReport)
ps input = runExceptT $ do
    ownLine <- lift (readBytes ownProcStatPath) >>= except . first OwnPidUnread
    own <- except $ first OwnPidUnparsed $ parseProcessIdentity $ decodeLenient ownLine
    entries <- lift (listEntries processTable) >>= except . first ProcessTableUnlisted
    listening <- concat <$> traverse socketTable socketTables
    readings <-
        lift $ traverse (readProcess input.root listening) $ filter (/= own.pid) $ sort $ mapMaybe entryPid entries
    pure
        PsReport
            { root = input.root
            , processes = mapMaybe listedProcess readings
            , unreadable = length $ filter (== Unreadable) readings
            }
  where
    socketTable path =
        lift (readBytes path) >>= \case
            Left failure
                | failure.problem == Missing -> pure []
                | otherwise -> throwE $ SocketTableUnread failure
            Right bytes -> pure $ listeners $ decodeLenient bytes


-- | The reads of one process, in order, stopped at the first that
-- settles it: its @cmdline@ (empty: a kernel thread or a zombie, left
-- out), its @cwd@ link (@proc_pid_cwd(5)@; elsewhere: left out), its
-- @stat@ line (its identity; a line that does not parse: unreadable,
-- since one process's line is not every process's), then its @fd@ links,
-- whose socket inodes are joined to the listeners. A read that fails
-- settles as 'readingOf' says; an fd link that cannot be read, gone or
-- refused, is skipped and the others kept.
readProcess :: (Files :> es) => FilePath -> [Listener] -> Pid -> Eff es ProcessReading
readProcess root listening pid = either id id <$> runExceptT reading
  where
    -- The error channel carries the early outcomes (left out, unreadable)
    -- and the value the listed one, so both sides are the reading.
    reading = do
        cmdline <- file $ directory </> "cmdline"
        argv <- maybe (throwE LeftOut) pure $ parseCmdline cmdline
        cwd <- lift (readLink $ directory </> "cwd") >>= except . first readingOf
        unless (underRoot root cwd) $ throwE LeftOut
        line <- file $ procStatPath pid
        identity <- either (const $ throwE Unreadable) pure $ parseProcessIdentity $ decodeLenient line
        fds <- lift (listEntries fdDirectory) >>= except . first readingOf
        targets <- lift $ traverse (readLink . (fdDirectory </>)) fds
        let ports = listeningPorts listening $ mapMaybe socketInode $ rights targets
        pure $ Listed RunningProcess {identity, argv, ports}
    -- /proc/<pid>, from the one place that spells a process's path
    -- (procStatPath), so the table's spelling has one source.
    directory = takeDirectory $ procStatPath pid
    fdDirectory = directory </> "fd"
    file path = lift (readBytes path) >>= except . first readingOf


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
