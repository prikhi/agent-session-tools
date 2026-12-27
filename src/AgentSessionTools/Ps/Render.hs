{- | The text of the @ps@ report: the verdict with the counts, then one
aligned line per process: its pid, the ports it listens on, its argv.
The tool's own words are ASCII; the argv and the root, which it echoes,
keep their characters; a control that would break a line is shown as
@?@, while the JSON form keeps it exact. The first line is the verdict.
Also here, for every text that names processes: a count with its noun
('processCount') and one line naming a process, its pid then its argv
('processLine').
-}
module AgentSessionTools.Ps.Render
    ( renderPs
    , processCount
    , processLine
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Process (Argv (..), Pid (unPid), ProcessIdentity (..))
import AgentSessionTools.Ps (Port (unPort), PsReport (..), RunningProcess (..))
import AgentSessionTools.Text (plainText, showText)


-- | The verdict (@OK: 2 processes under /srv/example-repo@, the root
-- folded as an echoed line is, then @, 3 could not be read@ when the
-- account could not read some), then one line per process in pid order:
-- the pid, the ports it listens on joined by commas (@-@ for none) and
-- its argv as words, in aligned columns. From one process, pid 70
-- listening on 8080 and running @sleep 30@, the text is
-- @OK: 1 process under /srv/example-repo@, then @70  8080  sleep 30@.
renderPs :: PsReport -> Text
renderPs report = T.unlines $ verdict : map processRow report.processes
  where
    verdict =
        "OK: " <> processCount (length report.processes) <> " under " <> plainText (T.pack report.root) <> unreadable
    unreadable
        | report.unreadable > 0 = ", " <> showText report.unreadable <> " could not be read"
        | otherwise = ""
    processRow process =
        T.justifyLeft pidWidth ' ' (pidText process)
            <> "  "
            <> T.justifyLeft portsWidth ' ' (portsText process)
            <> "  "
            <> argvText process.argv
    pidWidth = maximum $ 1 : map (T.length . pidText) report.processes
    portsWidth = maximum $ 1 : map (T.length . portsText) report.processes
    pidText process = showText process.identity.pid.unPid
    portsText process = case process.ports of
        [] -> "-"
        ports -> T.intercalate "," $ map (showText . (.unPort)) ports
    argvText argv = plainText $ T.unwords $ T.pack argv.program : argv.arguments


-- | @1 process@, @2 processes@.
processCount :: Int -> Text
processCount number = showText number <> if number == 1 then " process" else " processes"


-- | One line naming a process: its pid, then its argv's words, echoed
-- through 'plainText'. From pid 100 running @sleep 30@ it is
-- @100 sleep 30@.
processLine :: RunningProcess -> Text
processLine process =
    showText process.identity.pid.unPid
        <> " "
        <> plainText (T.unwords $ T.pack process.argv.program : process.argv.arguments)
