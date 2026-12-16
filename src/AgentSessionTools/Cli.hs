{- | The command line, parsed purely with cmdargs' Explicit interface into
an 'Invocation'. Each command is defined once, beside its mode: its flags
and arguments parse into their types as they are read, and its required
values are checked in one place when the line ends, giving the typed
'Command'. The program lists the command groups; 'programMode' is the
shape the suite counts the command words and flags from.
-}
module AgentSessionTools.Cli
    ( parseArgs
    , programMode
    ) where

import System.Console.CmdArgs.Explicit (Mode)

import AgentSessionTools.Cli.Doctor (doctor, scan)
import AgentSessionTools.Cli.Internal.Spec (Node (..), group)
import AgentSessionTools.Cli.Types (Parsed, UsageError)


-- | Parse the arguments; 'Left' is a usage error naming the command and
-- the flag or argument at fault.
parseArgs :: [String] -> Either UsageError Parsed
parseArgs = program.parse []


-- | The program's shape: every command group and command, with its flags.
programMode :: Mode ()
programMode = program.shape


-- | @agent-session-tools COMMAND ...@: every command, in the order help
-- lists them.
program :: Node
program =
    group
        "agent-session-tools"
        "One command per question a coding agent keeps asking of a GitHub repository, its checkout and its session."
        "give a command (doctor, scan); --help lists them"
        [doctor, scan]
