{- | The wiring for @commit@: every profile on the machine (no profile
need be in use: the terms are every profile's, plus the ones built into
the tool, as for @scan@; @--profile NAME@ must still name a profile
file), the checkout root the current directory is in (no origin read),
the current directory the paths and the message file are read from,
then the command under the local stack (no token, no GitHub client),
print, exit. An error stops the run with its stop line, the refusals
with theirs, through 'orStop' and 'orStops'.
-}
module Console.AgentSessionTools.Command.Commit
    ( runCommit
    ) where

import Effectful (liftIO)
import System.Directory (getCurrentDirectory)

import AgentSessionTools.Cli.Commit (commitCommand)
import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Commit (CommitInput (..), commitPaths)
import AgentSessionTools.Commit.Types (CommitOptions (..), commitErrorExit, commitExit, commitRefusalExit)
import AgentSessionTools.Git (checkoutRoot, gitFailureExit)
import AgentSessionTools.Profile (profileErrorExit, profilesDirectory)
import AgentSessionTools.Render (checkoutStop, commitRefusalStops, commitStop, profileStop, renderCommit)
import AgentSessionTools.Scan (scanTerms)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (everyProfile)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @commit@: every profile's terms, the checkout root and the
-- current directory, the reads, the writes and the read-back under the
-- local stack; no state.
runCommit :: Shared -> CommitOptions -> IO ()
runCommit shared options = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        profiles <- everyProfile profilesDir shared.profile >>= orStop (profileStop commitCommand) profileErrorExit
        root <- checkoutRoot cwd >>= orStop (checkoutStop commitCommand cwd) gitFailureExit
        report <-
            commitPaths
                CommitInput
                    { root
                    , directory = cwd
                    , messageFile = options.messageFile
                    , paths = options.paths
                    , -- Every profile's terms and the built-in ones, as scan reads them.
                      terms = scanTerms profiles
                    }
                >>= orStop (commitStop commitCommand shared.profile root) commitErrorExit
                >>= orStops (commitRefusalStops commitCommand options.messageFile root) commitRefusalExit
        liftIO $ printReport shared renderCommit report
        liftIO $ finish $ commitExit report
