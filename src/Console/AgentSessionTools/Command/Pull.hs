{- | The wiring for the @pr@ commands: the checkout, the profile its
origin URL selects, the client with gh's token and the state dir, the
private terms of every profile, then the command under the GitHub
stack, print, exit; @open@'s base is 'baseRequired'. Each chain reads
the command's answer (an @Either@ error of an @Either@ refusals of the
report) in order, the error through 'orStop', the refusals through
'orStops'; the stop builders take the command's words
("AgentSessionTools.Cli.Pull") and the profile the next commands carry.
-}
module Console.AgentSessionTools.Command.Pull
    ( runOpen
    , runReady
    , runBody
    , runFiles
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Pull (bodyCommand, filesCommand, openCommand, readyCommand)
import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , FilesOptions (..)
    , OpenOptions (..)
    , ReadyOptions (..)
    , Shared (..)
    )
import AgentSessionTools.Pull.Body (BodyInput (..), CurrentInput (..), currentBody, replacePullBody)
import AgentSessionTools.Pull.Failure (pullErrorExit)
import AgentSessionTools.Pull.Files (FilesInput (..), listFiles)
import AgentSessionTools.Pull.Open (OpenInput (..), openPull)
import AgentSessionTools.Pull.Ready (ReadyInput (..), readyPull)
import AgentSessionTools.Pull.State (pullStateFile)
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
import AgentSessionTools.Render
    ( pullBodyRefusalStop
    , pullOpenRefusalStop
    , pullReadyRefusalStop
    , pullStop
    , renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullOpen
    , renderPullReady
    )
import AgentSessionTools.Scan (scanTerms)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup
    ( GitHubSetting (..)
    , Located (..)
    , baseRequired
    , gitHubSetting
    , repositoryInUse
    )
import Console.AgentSessionTools.Stack (runGitHub, runGitHubFor, runLocal)


-- | Run @pr open@: the base defaulted from the profile, the terms of
-- every profile, the state file under the state dir, the reads and the
-- post under the GitHub stack.
runOpen :: Shared -> OpenOptions -> IO ()
runOpen shared options = do
    setting <- runLocal $ gitHubSetting openCommand shared
    base <- runLocal $ baseRequired options.base setting.here
    runGitHubFor options.mode setting.client $ do
        report <-
            openPull
                OpenInput
                    { repository = repositoryInUse setting.here
                    , root = setting.here.root
                    , title = options.title
                    , bodyFile = options.bodyFile
                    , base
                    , readiness = options.readiness
                    , terms = scanTerms setting.here.profiles
                    , stateDir = setting.here.stateDir
                    }
                >>= orStop (pullStop openCommand shared.profile) pullErrorExit
                >>= orStops (pullOpenRefusalStop openCommand shared.profile options.bodyFile) pullOpenRefusalExit
        liftIO $ printReport shared renderPullOpen report
        liftIO $ finish $ pullOpenExit report


-- | Run @pr ready@: the search, the mutation and the read-back under the
-- GitHub stack; no state.
runReady :: Shared -> ReadyOptions -> IO ()
runReady shared options = do
    setting <- runLocal $ gitHubSetting readyCommand shared
    runGitHubFor options.mode setting.client $ do
        report <-
            readyPull ReadyInput {repository = repositoryInUse setting.here, number = options.number}
                >>= orStop (pullStop readyCommand shared.profile) pullErrorExit
                >>= orStop (pullReadyRefusalStop readyCommand options.number) pullReadyRefusalExit
        liftIO $ printReport shared renderPullReady report
        liftIO $ finish $ pullReadyExit report


-- | Run @pr body@: from the file, the terms of every profile and the
-- state file, the reads and the replace under the GitHub stack; under
-- @--current@, the read and the save.
runBody :: Shared -> BodyOptions -> IO ()
runBody shared options = do
    setting <- runLocal $ gitHubSetting bodyCommand shared
    let repository = repositoryInUse setting.here
        stateFile = pullStateFile setting.here.stateDir options.number
        refusalStop = pullBodyRefusalStop bodyCommand shared.profile options.number
    case options.source of
        FromFile file -> runGitHubFor file.mode setting.client $ do
            report <-
                replacePullBody
                    BodyInput
                        { repository
                        , number = options.number
                        , bodyFile = file.path
                        , terms = scanTerms setting.here.profiles
                        , stateFile
                        }
                    >>= orStop (pullStop bodyCommand shared.profile) pullErrorExit
                    >>= orStops (refusalStop file.path) pullBodyRefusalExit
            liftIO $ printReport shared renderPullBody report
            liftIO $ finish $ pullBodyExit report
        CurrentBody -> runGitHub setting.client $ do
            report <-
                currentBody CurrentInput {repository, number = options.number, stateFile}
                    >>= orStop (pullStop bodyCommand shared.profile) pullErrorExit
            liftIO $ printReport shared renderPullBodyCurrent report
            liftIO $ finish $ pullBodyCurrentExit report


-- | Run @pr files@: the paged listing under the GitHub stack; no state.
runFiles :: Shared -> FilesOptions -> IO ()
runFiles shared options = do
    setting <- runLocal $ gitHubSetting filesCommand shared
    runGitHub setting.client $ do
        report <-
            listFiles FilesInput {repository = repositoryInUse setting.here, number = options.number}
                >>= orStop (pullStop filesCommand shared.profile) pullErrorExit
        liftIO $ printReport shared renderPullFiles report
        liftIO $ finish $ pullFilesExit report
