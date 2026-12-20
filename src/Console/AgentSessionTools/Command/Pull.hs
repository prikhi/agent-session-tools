{- | The wiring for the @pr@ commands: the checkout and the profile its
origin picks, the client with gh's token and the state dir, the private
terms of every profile on the machine, then the command under the
GitHub stack (the stack that posts nothing under @--dry-run@), print,
exit. @open@'s base is @--base@, else the profile's @[repository]
default-base@, else a usage stop naming both. A read that fails stops
the command with its stop line and exit, through 'orStop'; a refusal
prints every line, then one next command, through 'orStops'.
-}
module Console.AgentSessionTools.Command.Pull
    ( runOpen
    , runReady
    , runBody
    , runFiles
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , FilesOptions (..)
    , OpenOptions (..)
    , ReadyOptions (..)
    , Shared (..)
    )
import AgentSessionTools.Pull.Body (BodyInput (..), CurrentInput (..), currentBody, replaceBody)
import AgentSessionTools.Pull.Failure
    ( pullBodyRefusalExit
    , pullErrorExit
    , pullOpenRefusalExit
    , pullReadyRefusalExit
    )
import AgentSessionTools.Pull.Files (FilesInput (..), listFiles)
import AgentSessionTools.Pull.Open (OpenInput (..), openPull)
import AgentSessionTools.Pull.Ready (ReadyInput (..), readyPull)
import AgentSessionTools.Pull.State (pullStateFile)
import AgentSessionTools.Pull.Types
    ( BodyFile (..)
    , BodySource (..)
    , pullBodyCurrentExit
    , pullBodyExit
    , pullFilesExit
    , pullOpenExit
    , pullReadyExit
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
-- post under the GitHub stack; the refusals are the second stop.
runOpen :: Shared -> OpenOptions -> IO ()
runOpen shared options = do
    setting <- runLocal $ gitHubSetting "pr open" shared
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
                >>= orStop (pullStop "pr open" shared.profile) pullErrorExit
                >>= orStops (pullOpenRefusalStop shared.profile options.bodyFile) pullOpenRefusalExit
        liftIO $ printReport shared renderPullOpen report
        liftIO $ finish $ pullOpenExit report


-- | Run @pr ready@: the search, the mutation and the read-back under the
-- GitHub stack; no state.
runReady :: Shared -> ReadyOptions -> IO ()
runReady shared options = do
    setting <- runLocal $ gitHubSetting "pr ready" shared
    runGitHubFor options.mode setting.client $ do
        report <-
            readyPull ReadyInput {repository = repositoryInUse setting.here, number = options.number}
                >>= orStop (pullStop "pr ready" shared.profile) pullErrorExit
                >>= orStop (pullReadyRefusalStop options.number) pullReadyRefusalExit
        liftIO $ printReport shared renderPullReady report
        liftIO $ finish $ pullReadyExit report


-- | Run @pr body@: from the file, the terms of every profile and the
-- state file, the reads and the edit under the GitHub stack, the
-- refusals the second stop; under @--current@, the read and the save.
runBody :: Shared -> BodyOptions -> IO ()
runBody shared options = do
    setting <- runLocal $ gitHubSetting "pr body" shared
    let repository = repositoryInUse setting.here
        stateFile = pullStateFile setting.here.stateDir options.number
    case options.source of
        FromFile held -> runGitHubFor held.mode setting.client $ do
            report <-
                replaceBody
                    BodyInput
                        { repository
                        , number = options.number
                        , bodyFile = held.path
                        , terms = scanTerms setting.here.profiles
                        , stateFile
                        }
                    >>= orStop (pullStop "pr body" shared.profile) pullErrorExit
                    >>= orStops (pullBodyRefusalStop shared.profile options.number held.path) pullBodyRefusalExit
            liftIO $ printReport shared renderPullBody report
            liftIO $ finish $ pullBodyExit report
        CurrentBody -> runGitHub setting.client $ do
            report <-
                currentBody CurrentInput {repository, number = options.number, stateFile}
                    >>= orStop (pullStop "pr body" shared.profile) pullErrorExit
            liftIO $ printReport shared renderPullBodyCurrent report
            liftIO $ finish $ pullBodyCurrentExit report


-- | Run @pr files@: the paged listing under the GitHub stack; no state.
runFiles :: Shared -> FilesOptions -> IO ()
runFiles shared options = do
    setting <- runLocal $ gitHubSetting "pr files" shared
    runGitHub setting.client $ do
        report <-
            listFiles FilesInput {repository = repositoryInUse setting.here, number = options.number}
                >>= orStop (pullStop "pr files" shared.profile) pullErrorExit
        liftIO $ printReport shared renderPullFiles report
        liftIO $ finish $ pullFilesExit report
