{- | The wiring for @mutate@: the checkout root, the profile in use and
its @[mutate]@ and @[gate]@ tables (through 'located' and
'tableRequired', as the gate wiring reads them), the gate log dir and
the state dir, then the command under the local stack (no token, no
GitHub client), print, exit. An error stops the run with its stop line,
the refusals with theirs, through 'orStop' and 'orStops'.
-}
module Console.AgentSessionTools.Command.Mutate
    ( runMutate
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Mutate (mutateCommand)
import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Gate (logDirectory)
import AgentSessionTools.Mutate (mutate, worktreePath)
import AgentSessionTools.Mutate.Failure (mutateErrorExit, mutateRefusalExit)
import AgentSessionTools.Mutate.Types (MutateInput (..), MutateOptions (..), mutateExit)
import AgentSessionTools.Profile
    ( GateProfile (..)
    , Profile (..)
    , ProfileEntry (..)
    , gateKeys
    , mutateKeys
    , profileErrorExit
    )
import AgentSessionTools.Render (mutateRefusalStops, mutateStop, profileStop, renderMutate)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Located (..), located, tableRequired)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @mutate@: the checkout, the profile's two tables, the gate log
-- dir and the state dir, the run under the local stack; no state file.
runMutate :: Shared -> MutateOptions -> IO ()
runMutate shared options = runLocal $ do
    here <- located mutateCommand shared
    table <- orStop (profileStop mutateCommand) profileErrorExit $ tableRequired "mutate" mutateKeys (.mutate) here
    gate <- orStop (profileStop mutateCommand) profileErrorExit $ tableRequired "gate" gateKeys (.gate) here
    let logDir = logDirectory gate.logDir here.entry.name here.root
    report <-
        mutate
            MutateInput
                { root = here.root
                , mutantsFile = options.mutantsFile
                , profile = table
                , logDir
                , stateDir = here.stateDir
                }
            >>= orStop (mutateStop mutateCommand shared.profile here.root options.mutantsFile logDir) mutateErrorExit
            >>= orStops (mutateRefusalStops mutateCommand here.root $ worktreePath here.stateDir) mutateRefusalExit
    liftIO $ printReport shared renderMutate report
    liftIO $ finish $ mutateExit report
