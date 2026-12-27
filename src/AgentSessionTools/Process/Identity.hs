{- | A process's identity as the process table records it: its pid and
the start ticks the kernel recorded for it ('ProcessIdentity'), so a
reused pid is told from the process that held it; where a process's
line of the process table is (@\/proc\/\<pid\>\/stat@, 'procStatPath';
the own line @\/proc\/self\/stat@, 'ownProcStatPath'); and what a stat
line says: one of its fields ('procStatField'), its start ticks
('startTicksField') and the identity it describes
('parseProcessIdentity'). Pure. "AgentSessionTools.Process" answers an
identity when it starts a program; @ps@ and the gate commands read the
lines themselves through 'AgentSessionTools.Files'.
-}
module AgentSessionTools.Process.Identity
    ( ProcessIdentity (..)
    , Pid (..)
    , StartTicks (..)
    , procStatPath
    , ownProcStatPath
    , procStatField
    , startTicksField
    , parseProcessIdentity
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)
import Text.Read (readMaybe)

import Data.Text qualified as T


-- | A process as the process table identifies it: a pid is reused after
-- the process exits, the pair is not.
data ProcessIdentity = ProcessIdentity
    { pid :: Pid
    -- ^ The process id.
    , startTicks :: StartTicks
    -- ^ When it started, as the kernel recorded it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ProcessIdentity


instance FromJSON ProcessIdentity


-- | A process id.
newtype Pid = Pid {unPid :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | When a process started, in clock ticks after boot: field 22 of
-- @/proc/<pid>/stat@ (@proc_pid_stat(5)@, @starttime@).
newtype StartTicks = StartTicks {unStartTicks :: Int}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A process's line of the process table: @/proc/<pid>/stat@, which
-- exists while the process does and goes with it.
procStatPath :: Pid -> FilePath
procStatPath pid = "/proc/" <> show pid.unPid <> "/stat"


-- | The running process's own line of the process table.
ownProcStatPath :: FilePath
ownProcStatPath = "/proc/self/stat"


-- | A field of a @/proc/<pid>/stat@ line, counted from 1 as
-- @proc_pid_stat(5)@ counts them. Field 2 is the command name in
-- parentheses and may hold spaces, so the fields after it are read from
-- the last closing parenthesis. From @7 (sleep) S 1 7 7 0 -1 4194560 0 0
-- 0 0 0 0 0 0 20 0 1 0 12345 ...@ field 6 (the session) is @7@ and field
-- 22 is @12345@.
procStatField :: Int -> Text -> Maybe Text
procStatField field line
    | field == 1 = Just $ T.strip beforeName
    | field == 2 =
        Just $ T.drop 1 $ T.dropEnd 1 $ T.strip $ T.dropEnd (T.length afterName) $ T.drop (T.length beforeName) line
    | otherwise = case drop (field - 3) $ T.words afterName of
        value : _ -> Just value
        [] -> Nothing
  where
    (beforeName, _) = T.breakOn "(" line
    afterName = snd $ T.breakOnEnd ")" line


-- | The start ticks of a @/proc/<pid>/stat@ line, or why the line does
-- not carry them.
startTicksField :: Text -> Either Text StartTicks
startTicksField line = case procStatField 22 line >>= readMaybe . T.unpack of
    Just ticks -> Right $ StartTicks ticks
    Nothing -> Left $ "no start ticks in field 22 of: " <> T.strip line


-- | The identity a @/proc/<pid>/stat@ line describes: its pid (field 1)
-- and its start ticks (field 22). From @7 (sleep) S 1 7 7 0 -1 4194560 0
-- 0 0 0 0 0 0 0 20 0 1 0 12345 ...@ the identity is pid 7 at ticks 12345.
parseProcessIdentity :: Text -> Either Text ProcessIdentity
parseProcessIdentity line = do
    pid <- maybe (Left $ "no pid in field 1 of: " <> T.strip line) (Right . Pid) rawPid
    startTicks <- startTicksField line
    pure ProcessIdentity {pid, startTicks}
  where
    rawPid = procStatField 1 line >>= readMaybe . T.unpack
