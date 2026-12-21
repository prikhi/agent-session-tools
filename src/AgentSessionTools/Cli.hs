{- | The command line, parsed purely into an 'Invocation'. Each command is
defined once, beside its mode (cmdargs' Explicit interface): its flags
and arguments parse into their types as they are read, and its required
values are checked in one place when the line ends, giving the typed
'Command'. The program lists the command groups; the suite counts the
command words and flags from its @--help@.
-}
module AgentSessionTools.Cli
    ( parseArgv
    ) where

import AgentSessionTools.Cli.Checks (checks)
import AgentSessionTools.Cli.Doctor (doctor, scan)
import AgentSessionTools.Cli.Gate (gate, ps)
import AgentSessionTools.Cli.Internal.Spec (Node (..), group)
import AgentSessionTools.Cli.Pull (pr)
import AgentSessionTools.Cli.Threads (threads)
import AgentSessionTools.Cli.Transcript (transcript)
import AgentSessionTools.Cli.Types (CommandLineError, Parsed, Shared (..))
import AgentSessionTools.Cli.Watch (watch)


-- | Parse the arguments; 'Left' is a command line error naming the
-- command and the flag or argument at fault.
parseArgv :: [String] -> Either CommandLineError Parsed
parseArgv = program.parse Shared {profile = Nothing, json = False} []


-- | @agent-session-tools COMMAND ...@: every command, in the order help
-- lists them.
program :: Node
program =
    group
        "agent-session-tools"
        ( "One command per question a coding agent keeps asking of a GitHub repository, its checkout and its "
            <> "session. Every command can exit 2 (the call or the profile is what to fix) or 6 (a file or GitHub "
            <> "the tool could not reach); a command's own list shows its other exits."
        )
        "give a command (doctor, scan, gate, ps, threads, checks, watch, pr, transcript)"
        [doctor, scan, gate, ps, threads, checks, watch, pr, transcript]
