{- | The wiring for the @pr@ commands: the checkout, the profile its
origin URL selects, the client with gh's token and the state dir, every
profile's private terms and the in-use profile's scratch patterns, rule
paths and definitions, the command under the GitHub stack, print, exit (@finish@'s
working directory and state root in its input too);
@open@'s base is 'baseRequired', and the inputs that carry more than a
number are "Console.AgentSessionTools.PullInput"'s. Each chain reads the
command's answer (an @Either@ error of an @Either@ refusals of the
report) in order, the error through 'orStop', the refusals through
'orStops', the report through 'reportAndFinish' (@update@'s failed
save prints its report first, 'reportOfError'); the stop builders take
the command's words ("AgentSessionTools.Cli.Pull") and the profile the
next commands carry.
-}
module Console.AgentSessionTools.Command.Pull
    ( runOpen
    , runReady
    , runBody
    , runFiles
    , runUpdate
    , runFinish
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Pull (bodyCommand, filesCommand, finishCommand, openCommand, readyCommand, updateCommand)
import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , FilesOptions (..)
    , OpenOptions (..)
    , PullFinishOptions (..)
    , ReadyOptions (..)
    , Shared (..)
    , UpdateOptions (..)
    )
import AgentSessionTools.Pull.Body (currentBody, replacePullBody)
import AgentSessionTools.Pull.Failure (pullErrorExit)
import AgentSessionTools.Pull.Files (FilesInput (..), listFiles)
import AgentSessionTools.Pull.Finish (finishPulls)
import AgentSessionTools.Pull.Finish.Types (pullFinishErrorExit, pullFinishExit, pullFinishRefusalExit)
import AgentSessionTools.Pull.Open (openPull)
import AgentSessionTools.Pull.Ready (ReadyInput (..), readyPull)
import AgentSessionTools.Pull.Types
    ( BodyFile (..)
    , BodySource (..)
    , pullBodyCurrentExit
    , pullBodyExit
    , pullBodyRefusalExit
    , pullFilesExit
    , pullOpenExit
    , pullOpenRefusalExit
    , pullReadyExit
    , pullReadyRefusalExit
    )
import AgentSessionTools.Pull.Update (updatePulls)
import AgentSessionTools.Pull.Update.Types
    ( PullUpdateError (report)
    , pullUpdateErrorExit
    , pullUpdateExit
    , pullUpdateRefusalExit
    )
import AgentSessionTools.Render
    ( pullBodyRefusalStops
    , pullFinishRefusalStops
    , pullFinishStop
    , pullOpenRefusalStops
    , pullReadyRefusalStop
    , pullStop
    , pullUpdateRefusalStops
    , pullUpdateStop
    , renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullFinish
    , renderPullOpen
    , renderPullReady
    , renderPullUpdate
    , renderPullUpdateUnsaved
    )
import Console.AgentSessionTools.Finish (orStop, orStops)
import Console.AgentSessionTools.Print (reportAndFinish, reportOfError)
import Console.AgentSessionTools.PullInput (bodyInput, currentInput, finishInput, openInput, updateInput)
import Console.AgentSessionTools.Setup (GitHubSetting (..), Located (..), baseRequired, gitHubSetting, repositoryInUse)
import Console.AgentSessionTools.Stack (runGitHub, runGitHubFor, runLocal)


-- | Run @pr open@: the base defaulted from the profile, the terms and
-- the scratch patterns, the state file under the state dir, the reads
-- and the post under the GitHub stack.
runOpen :: Shared -> OpenOptions -> IO ()
runOpen shared options = do
    setting <- runLocal $ gitHubSetting openCommand shared
    base <- runLocal $ baseRequired options.base setting.here
    let refusalStops = pullOpenRefusalStops openCommand shared.profile options.bodyFile setting.here.root
    runGitHubFor options.mode setting.client $
        openPull (openInput setting options base)
            >>= orStop (pullStop openCommand shared.profile) pullErrorExit
            >>= orStops refusalStops pullOpenRefusalExit
            >>= liftIO . reportAndFinish shared renderPullOpen pullOpenExit


-- | Run @pr ready@: the search, the mutation and the read-back under the
-- GitHub stack; no state.
runReady :: Shared -> ReadyOptions -> IO ()
runReady shared options = do
    setting <- runLocal $ gitHubSetting readyCommand shared
    runGitHubFor options.mode setting.client $
        readyPull ReadyInput {repository = repositoryInUse setting.here, number = options.number}
            >>= orStop (pullStop readyCommand shared.profile) pullErrorExit
            >>= orStop (pullReadyRefusalStop readyCommand options.number) pullReadyRefusalExit
            >>= liftIO . reportAndFinish shared renderPullReady pullReadyExit


-- | Run @pr body@: from the file, the terms of every profile and the
-- state file, the reads and the replace under the GitHub stack; under
-- @--current@, the read and the save.
runBody :: Shared -> BodyOptions -> IO ()
runBody shared options = do
    setting <- runLocal $ gitHubSetting bodyCommand shared
    let refusalStops = pullBodyRefusalStops bodyCommand shared.profile options.number
    case options.source of
        FromFile file ->
            runGitHubFor file.mode setting.client $
                replacePullBody (bodyInput setting options.number file.path)
                    >>= orStop (pullStop bodyCommand shared.profile) pullErrorExit
                    >>= orStops (refusalStops file.path) pullBodyRefusalExit
                    >>= liftIO . reportAndFinish shared renderPullBody pullBodyExit
        CurrentBody ->
            runGitHub setting.client $
                currentBody (currentInput setting options.number)
                    >>= orStop (pullStop bodyCommand shared.profile) pullErrorExit
                    >>= liftIO . reportAndFinish shared renderPullBodyCurrent pullBodyCurrentExit


-- | Run @pr files@: the paged listing under the GitHub stack; no state.
runFiles :: Shared -> FilesOptions -> IO ()
runFiles shared options = do
    setting <- runLocal $ gitHubSetting filesCommand shared
    runGitHub setting.client $
        listFiles FilesInput {repository = repositoryInUse setting.here, number = options.number}
            >>= orStop (pullStop filesCommand shared.profile) pullErrorExit
            >>= liftIO . reportAndFinish shared renderPullFiles pullFilesExit


-- | Run @pr update@: the profile's rule paths and definitions, the state
-- files under the state dir, the reads, the fetch, the merges and the
-- pushes under the GitHub stack in the mode @--dry-run@ picks; a failed
-- save prints the report, its verdict naming the save, before its stop.
runUpdate :: Shared -> UpdateOptions -> IO ()
runUpdate shared options = do
    setting <- runLocal $ gitHubSetting updateCommand shared
    runGitHubFor options.mode setting.client $
        updatePulls (updateInput setting options)
            >>= liftIO . reportOfError shared (renderPullUpdateUnsaved shared.profile) (.report)
            >>= orStop (pullUpdateStop updateCommand shared.profile) pullUpdateErrorExit
            >>= orStops (pullUpdateRefusalStops updateCommand) pullUpdateRefusalExit
            >>= liftIO . reportAndFinish shared (renderPullUpdate shared.profile) pullUpdateExit


-- | Run @pr finish@: the reads, the pre-checks, the fetch, the ticks and
-- the local writes under the GitHub stack in the mode @--dry-run@ picks.
runFinish :: Shared -> PullFinishOptions -> IO ()
runFinish shared options = do
    setting <- runLocal $ gitHubSetting finishCommand shared
    runGitHubFor options.mode setting.client $
        finishPulls (finishInput setting options)
            >>= orStop (pullFinishStop finishCommand shared.profile) pullFinishErrorExit
            >>= orStops (pullFinishRefusalStops finishCommand shared.profile) pullFinishRefusalExit
            >>= liftIO . reportAndFinish shared renderPullFinish pullFinishExit
