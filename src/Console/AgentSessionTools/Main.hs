{- | The executable's dispatch table: parse the command line and hand the
invocation to its command wiring module
("Console.AgentSessionTools.Command.*") under the one catch of a signal
stop ("Console.AgentSessionTools.Finish"'s 'dyingBySignalStop', which
ends the tool by the signal a bounded run caught), nothing else.
-}
module Console.AgentSessionTools.Main
    ( run
    ) where

import System.Environment (getArgs)

import AgentSessionTools.Cli (parseArgv)
import AgentSessionTools.Cli.Types (Command (..), Invocation (..), Parsed (..))
import Console.AgentSessionTools.Command.Census qualified as Census
import Console.AgentSessionTools.Command.Checks qualified as Checks
import Console.AgentSessionTools.Command.Commit qualified as Commit
import Console.AgentSessionTools.Command.Diagram qualified as Diagram
import Console.AgentSessionTools.Command.Doctor qualified as Doctor
import Console.AgentSessionTools.Command.Gate qualified as Gate
import Console.AgentSessionTools.Command.Mutate qualified as Mutate
import Console.AgentSessionTools.Command.Page qualified as Page
import Console.AgentSessionTools.Command.Ps qualified as Ps
import Console.AgentSessionTools.Command.Pull qualified as Pull
import Console.AgentSessionTools.Command.Threads qualified as Threads
import Console.AgentSessionTools.Command.Transcript qualified as Transcript
import Console.AgentSessionTools.Command.Watch qualified as Watch
import Console.AgentSessionTools.Finish (dyingBySignalStop, stopUsage)


-- | Run the tool with the process's arguments; a stop of the tool by a
-- signal that a bounded run caught ends it by that signal.
run :: IO ()
run =
    dyingBySignalStop $
        getArgs >>= \argv -> case parseArgv argv of
            Left usage -> stopUsage usage
            Right (ShowText text) -> putStr text
            Right (Run invocation) -> dispatch invocation


-- | Each command to its command wiring module.
dispatch :: Invocation -> IO ()
dispatch Invocation {shared, command} = case command of
    Doctor -> Doctor.runDoctor shared
    Scan -> Doctor.runScan shared
    GateLaunch options -> Gate.runLaunch shared options
    GateRun options -> Gate.runSupervisor shared options
    GateWait options -> Gate.runWait shared options
    GateStatus -> Gate.runStatus shared
    GateLog name -> Gate.runLog shared name
    GateForget name -> Gate.runForget shared name
    Ps -> Ps.runPs shared
    Threads options -> Threads.runThreads shared options
    ChecksStatus options -> Checks.runChecksStatus shared options
    ChecksClassify options -> Checks.runClassify shared options
    ChecksRerun options -> Checks.runRerun shared options
    Watch options -> Watch.runWatch shared options
    PullOpen options -> Pull.runOpen shared options
    PullReady options -> Pull.runReady shared options
    PullBody options -> Pull.runBody shared options
    PullFiles options -> Pull.runFiles shared options
    PullUpdate options -> Pull.runUpdate shared options
    PullFinish options -> Pull.runFinish shared options
    TranscriptUsage options -> Transcript.runUsage shared options
    TranscriptTurns options -> Transcript.runTurns shared options
    CensusScripts options -> Census.runScripts shared options
    CensusCommands options -> Census.runCommands shared options
    CommitPaths options -> Commit.runCommit shared options
    Mutate options -> Mutate.runMutate shared options
    Page word -> Page.runPage shared word
    DiagramRender options -> Diagram.runRender shared options
