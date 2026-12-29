{- | The command line, parsed purely into a 'Parsed': an 'Invocation' to
run, or a text (help, the version) to print. Each command is defined
once, as a 'Spec' in its group's module (the type and its machinery are
"AgentSessionTools.Cli.Internal.Spec"), and parses into the typed
'Command'. The program's top level lists every command and command
group, in the order help shows them, each by its word and its summary;
'programWords' are the words of that listing.
-}
module AgentSessionTools.Cli
    ( parseArgv
    , programWords
    ) where

import Data.Text qualified as T

import AgentSessionTools.Cli.Census (census)
import AgentSessionTools.Cli.Checks (checks)
import AgentSessionTools.Cli.Commit (commit)
import AgentSessionTools.Cli.Doctor (doctor, scan)
import AgentSessionTools.Cli.Gate (gate, ps)
import AgentSessionTools.Cli.Internal.Spec (Node (..), group, nodeWord)
import AgentSessionTools.Cli.Mutate (mutate)
import AgentSessionTools.Cli.Page (page)
import AgentSessionTools.Cli.Pull (pr)
import AgentSessionTools.Cli.Threads (threads)
import AgentSessionTools.Cli.Transcript (transcript)
import AgentSessionTools.Cli.Types (CommandLineError, Parsed, Shared (..))
import AgentSessionTools.Cli.Watch (watch)
import AgentSessionTools.Page.Types (CommandWord (..))


-- | Parse the arguments; 'Left' is a command line error naming the
-- command and the flag or argument at fault.
parseArgv :: [String] -> Either CommandLineError Parsed
parseArgv = program.parse Shared {profile = Nothing, json = False} []


-- | The words of the program's listing, its top-level commands, in the
-- order its help lists them: what @page@ tells a command from a word that
-- names none.
programWords :: [CommandWord]
programWords = map (CommandWord . T.pack . nodeWord) topLevel


-- | @agent-session-tools COMMAND ...@: every command, in the order help
-- lists them, each in one line: its word and its summary. Its summary,
-- which 'group' takes for a listing, is shown nowhere, since the program
-- is no listing's child.
program :: Node
program =
    group
        "agent-session-tools"
        "One command per question a coding agent keeps asking"
        ( "One command per question a coding agent keeps asking of a GitHub repository, its checkout and its "
            <> "session, each listed below in one line. COMMAND --help holds a command's contract (its flags, its "
            <> "exits, its request count and its state files); agent-session-tools page COMMAND prints the "
            <> "command's docs/use page where one exists. Every command can exit 2 (the call or the profile is "
            <> "what to fix) or 6 (a file, GitHub, a git call or a program the tool could not reach, read or run); "
            <> "a command's own list shows its other exits."
        )
        ( "give a command (doctor, scan, gate, ps, threads, checks, watch, pr, transcript, census, commit, mutate, "
            <> "page)"
        )
        topLevel


-- | The program's commands and command groups, in the order help lists
-- them.
topLevel :: [Node]
topLevel = [doctor, scan, gate, ps, threads, checks, watch, pr, transcript, census, commit, mutate, page]
