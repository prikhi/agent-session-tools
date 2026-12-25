{- | The wiring for @commit@: the checkout the current directory is in,
every profile on the machine (no profile need be in use: the terms are
every profile's, plus the ones built into the tool, as for @scan@), the
current directory the paths and the message file are read from, then
the command under the local stack (no token, no GitHub client), print,
exit. An error stops the run with its stop line, the refusals with
theirs, through 'orStop' and 'orStops'.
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
import AgentSessionTools.Doctor (Timed (..))
import AgentSessionTools.Git (gitFailureExit)
import AgentSessionTools.Profile (profileErrorExit, profilesDirectory)
import AgentSessionTools.Render (checkoutStop, commitRefusalStops, commitStop, profileStop, renderCommit)
import AgentSessionTools.Scan (scanTerms)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Checkout (..), Setting (..), locate)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @commit@: the checkout root and the current directory, every
-- profile's terms, the reads, the writes and the read-back under the
-- local stack; no state.
runCommit :: Shared -> CommitOptions -> IO ()
runCommit shared options = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop commitCommand) profileErrorExit
        checkout <- orStop (checkoutStop commitCommand cwd) gitFailureExit setting.checkout.value
        report <-
            commitPaths
                CommitInput
                    { root = checkout.root
                    , directory = cwd
                    , messageFile = options.messageFile
                    , paths = options.paths
                    , terms = scanTerms setting.profiles
                    }
                >>= orStop (commitStop commitCommand shared.profile checkout.root) commitErrorExit
                >>= orStops (commitRefusalStops commitCommand options.messageFile checkout.root) commitRefusalExit
        liftIO $ printReport shared renderCommit report
        liftIO $ finish $ commitExit report
