{- | The wiring for the @pr@ commands: the checkout, the profile its
origin URL selects, the client with gh's token and the state dir, every
profile's private terms and the in-use profile's scratch patterns, rule
paths and definitions, the command under the GitHub stack, print, exit;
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
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Pull (bodyCommand, filesCommand, openCommand, readyCommand, updateCommand)
import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , FilesOptions (..)
    , OpenOptions (..)
    , ReadyOptions (..)
    , Shared (..)
    , UpdateOptions (..)
    )
import AgentSessionTools.Pull.Body (CurrentInput (..), currentBody, replacePullBody)
import AgentSessionTools.Pull.Failure (pullErrorExit)
import AgentSessionTools.Pull.Files (FilesInput (..), listFiles)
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
import AgentSessionTools.Pull.Update.Types (pullUpdateErrorExit, pullUpdateExit, pullUpdateRefusalExit)
import AgentSessionTools.Pull.Update.Types qualified as Update (PullUpdateError (report))
import AgentSessionTools.Render
    ( pullBodyRefusalStop
    , pullOpenRefusalStop
    , pullReadyRefusalStop
    , pullStop
    , pullUpdateRefusalStops
    , pullUpdateStop
    , renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullOpen
    , renderPullReady
    , renderPullUpdate
    )
import Console.AgentSessionTools.Finish (orStop, orStops)
import Console.AgentSessionTools.Print (reportAndFinish, reportOfError)
import Console.AgentSessionTools.PullInput (bodyInput, openInput, updateInput)
import Console.AgentSessionTools.Setup (GitHubSetting (..), Located (..), baseRequired, gitHubSetting, repositoryInUse)
import Console.AgentSessionTools.Stack (runGitHub, runGitHubFor, runLocal)


-- | Run @pr open@: the base defaulted from the profile, the terms and
-- the scratch patterns, the state file under the state dir, the reads
-- and the post under the GitHub stack.
runOpen :: Shared -> OpenOptions -> IO ()
runOpen shared options = do
    setting <- runLocal $ gitHubSetting openCommand shared
    base <- runLocal $ baseRequired options.base setting.here
    let refusalStop = pullOpenRefusalStop openCommand shared.profile options.bodyFile setting.here.root
    runGitHubFor options.mode setting.client $
        openPull (openInput setting options base)
            >>= orStop (pullStop openCommand shared.profile) pullErrorExit
            >>= orStops refusalStop pullOpenRefusalExit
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
    let refusalStop = pullBodyRefusalStop bodyCommand shared.profile options.number
    case options.source of
        FromFile file ->
            runGitHubFor file.mode setting.client $
                replacePullBody (bodyInput setting options.number file.path)
                    >>= orStop (pullStop bodyCommand shared.profile) pullErrorExit
                    >>= orStops (refusalStop file.path) pullBodyRefusalExit
                    >>= liftIO . reportAndFinish shared renderPullBody pullBodyExit
        CurrentBody ->
            runGitHub setting.client $
                currentBody
                    CurrentInput
                        { repository = repositoryInUse setting.here
                        , number = options.number
                        , stateDir = setting.here.stateDir
                        }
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
-- save prints the report before its stop.
runUpdate :: Shared -> UpdateOptions -> IO ()
runUpdate shared options = do
    setting <- runLocal $ gitHubSetting updateCommand shared
    runGitHubFor options.mode setting.client $
        updatePulls (updateInput setting options)
            >>= liftIO . reportOfError shared (renderPullUpdate shared.profile) (.report)
            >>= orStop (pullUpdateStop updateCommand shared.profile) pullUpdateErrorExit
            >>= orStops (pullUpdateRefusalStops updateCommand) pullUpdateRefusalExit
            >>= liftIO . reportAndFinish shared (renderPullUpdate shared.profile) pullUpdateExit
