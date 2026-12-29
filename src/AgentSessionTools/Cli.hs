{- | The command line, parsed purely into a 'Parsed': an 'Invocation' to
run, or a text (help, the version) to print. Each command is defined
once, as a 'Spec' in its group's module (the type and its machinery are
"AgentSessionTools.Cli.Internal.Spec"), and parses into the typed
'Command'. The program's top level lists every command and command
group, in the order help shows them, each by its word and its summary.
-}
module AgentSessionTools.Cli
    ( parseArgv
    ) where

import AgentSessionTools.Cli.Census (census)
import AgentSessionTools.Cli.Checks (checks)
import AgentSessionTools.Cli.Commit (commit)
import AgentSessionTools.Cli.Doctor (doctor, scan)
import AgentSessionTools.Cli.Gate (gate, ps)
import AgentSessionTools.Cli.Internal.Spec (Node (..), group)
import AgentSessionTools.Cli.Mutate (mutate)
import AgentSessionTools.Cli.Page (page)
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
-- lists them, each in one line: its word and its summary.
program :: Node
program =
    group
        "agent-session-tools"
        "One command per question a coding agent keeps asking"
        ( "One command per question a coding agent keeps asking of a GitHub repository, its checkout and its "
            <> "session, each listed below in one line. COMMAND --help holds a command's contract (its flags, its "
            <> "exits, its request count and its state files); agent-session-tools page COMMAND prints the "
            <> "command's workflow page where one exists. Every command can exit 2 (the call or the profile is what "
            <> "to fix) or 6 (a file, GitHub, a git call or a program the tool could not reach, read or run); a "
            <> "command's own list shows its other exits."
        )
        ( "give a command (doctor, scan, gate, ps, threads, checks, watch, pr, transcript, census, commit, mutate, "
            <> "page)"
        )
        [doctor, scan, gate, ps, threads, checks, watch, pr, transcript, census, commit, mutate, page]
