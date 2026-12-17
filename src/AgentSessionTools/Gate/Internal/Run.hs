{- | What the supervisor writes around the command's output, and how a
reader takes it apart again: the log's header line, which names the
gate, when it started and the supervisor's pid, and the @EXIT=@ line
that ends the log once the command has exited; whether a log ends in a
newline; and the tree state from git's status rows. Pure; the
supervisor and the readers are in "AgentSessionTools.Gate".
-}
module AgentSessionTools.Gate.Internal.Run
    ( HeaderLine (..)
    , headerLine
    , parseHeaderLine
    , exitLine
    , parseExitLine
    , endsInNewline
    , treeState
    ) where

import Data.ByteString (ByteString)
import Data.Text (Text)
import Data.Time (UTCTime)
import Data.Time.Format.ISO8601 (iso8601ParseM, iso8601Show)

import Data.ByteString qualified as BS
import Data.Text qualified as T

import AgentSessionTools.Gate.Types (GateName (unGateName), TreeState (..), parseGateName)
import AgentSessionTools.Git (StatusRow)
import AgentSessionTools.Process (Pid (..))
import AgentSessionTools.Text (readDecimal, showText)


-- | What the log's first line says.
data HeaderLine = HeaderLine
    { name :: GateName
    -- ^ The gate's name.
    , startedAt :: UTCTime
    -- ^ When the supervisor wrote the line.
    , supervisorPid :: Pid
    -- ^ The supervisor's own pid.
    }
    deriving stock (Eq, Show)


-- | The header as one line, without its newline:
-- @# agent-session-tools gate NAME started TIME supervisor N@, the time
-- in ISO 8601 UTC. From gate @build@ started at 2026-12-17T08:00:00Z
-- under pid 7 the line is
-- @# agent-session-tools gate build started 2026-12-17T08:00:00Z supervisor 7@.
headerLine :: HeaderLine -> Text
headerLine header =
    T.unwords
        [ "#"
        , "agent-session-tools"
        , "gate"
        , header.name.unGateName
        , "started"
        , T.pack $ iso8601Show header.startedAt
        , "supervisor"
        , showText header.supervisorPid.unPid
        ]


-- | The header a line says, or 'Nothing' for a line in another form:
-- 'headerLine' read back, so the example there parses to its input.
parseHeaderLine :: Text -> Maybe HeaderLine
parseHeaderLine line = case T.words line of
    ["#", "agent-session-tools", "gate", rawName, "started", rawTime, "supervisor", rawPid] -> do
        name <- either (const Nothing) Just $ parseGateName rawName
        startedAt <- iso8601ParseM $ T.unpack rawTime
        supervisorPid <- Pid <$> readDecimal rawPid
        pure HeaderLine {name, startedAt, supervisorPid}
    _ -> Nothing


-- | The line that ends the log when the supervisor's writes landed (its
-- own stop line follows it when one did not), without its newline:
-- from exit code 3 it is @EXIT=3@.
exitLine :: Int -> Text
exitLine code = "EXIT=" <> showText code


-- | The exit code a line carries, or 'Nothing' for any other line: from
-- @EXIT=3@ it is 3; @EXIT=@, @EXIT=-1@, @EXIT=256@ and a number past
-- 'Int' (which 'readDecimal' refuses, where a read at 'Int' would wrap
-- it to 0) are not exit lines, since the supervisor writes 0 to 255
-- alone (a command killed by a signal as 128 plus the signal).
parseExitLine :: Text -> Maybe Int
parseExitLine line = do
    code <- readDecimal =<< T.stripPrefix "EXIT=" line
    if code <= 255 then Just code else Nothing


-- | Whether the bytes end in a newline, so the next line appended starts
-- fresh; an empty log does. From @"out\\n"@ it is true; from @"out"@,
-- false.
endsInNewline :: ByteString -> Bool
endsInNewline bytes = BS.null bytes || "\n" `BS.isSuffixOf` bytes


-- | The tree state from the rows @git status@ listed: clean with none,
-- else dirty with the rows. From one row for @a.txt@ the tree is dirty
-- with that row.
treeState :: [StatusRow] -> TreeState
treeState = \case
    [] -> Clean
    rows -> Dirty rows
