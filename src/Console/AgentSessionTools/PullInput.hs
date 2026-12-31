{- | The @pr@ commands' inputs: those that carry more than the repository
and a number, each built from what the wiring read before the command
(the 'GitHubSetting': the checkout root, the profile in use, every
profile's private terms, the scratch patterns of the profile in use and
the state root and the state dir, the working directory) and the
command line's options. @open@'s base comes in
decided ('Console.AgentSessionTools.Setup.baseRequired'); @body
--current@ takes the state dir beside the number; @update@ takes
its rule paths and definitions from the profile in use's @[repository]@
table; @finish@ takes the working directory and the profile's state
root as read. No decisions, and no IO: each field is a value read. A helper of
the @pr@ wiring beside "Console.AgentSessionTools.Setup", not a second
command wiring module (a @Console.AgentSessionTools.Command.*@ module)
of the group, so the wiring limit binds
"Console.AgentSessionTools.Command.Pull" alone.
-}
module Console.AgentSessionTools.PullInput
    ( openInput
    , bodyInput
    , currentInput
    , updateInput
    , finishInput
    ) where

import AgentSessionTools.Cli.Types (OpenOptions (..), PullFinishOptions (..), UpdateOptions (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber)
import AgentSessionTools.Profile (Profile (..), ProfileEntry (..), RepositoryProfile (..))
import AgentSessionTools.Pull.Body (BodyInput (..), CurrentInput (..))
import AgentSessionTools.Pull.Finish.Types (PullFinishInput (..))
import AgentSessionTools.Pull.Open (OpenInput (..))
import AgentSessionTools.Pull.Update (UpdateInput (..))
import Console.AgentSessionTools.Setup (GitHubSetting (..), Located (..), repositoryInUse)


-- | @pr open@'s input: the repository, the checkout root, the title,
-- the body file and the readiness given, the base decided, every
-- profile's terms, the state dir and the in-use profile's scratch
-- patterns. From the checkout @\/w@ and @--title T --body b.md@ with the
-- base @main@ it is the input with root @\/w@, title @T@, body file
-- @b.md@ and base @main@, the rest as read.
openInput :: GitHubSetting -> OpenOptions -> Branch -> OpenInput
openInput setting options base =
    OpenInput
        { repository = repositoryInUse setting.here
        , root = setting.here.root
        , title = options.title
        , bodyFile = options.bodyFile
        , base
        , readiness = options.readiness
        , terms = setting.here.terms
        , stateDir = setting.here.stateDir
        , scratch = setting.here.scratch
        }


-- | @pr body N FILE@'s input: the repository, the number, the file,
-- every profile's terms and the state dir. From pull request 7 and
-- @b.md@ it is the input with number 7 and body file @b.md@, the rest as
-- read.
bodyInput :: GitHubSetting -> PullNumber -> FilePath -> BodyInput
bodyInput setting number bodyFile =
    BodyInput
        { repository = repositoryInUse setting.here
        , number
        , bodyFile
        , terms = setting.here.terms
        , stateDir = setting.here.stateDir
        }


-- | @pr body N --current@'s input: the repository, the number and the
-- state dir. From pull request 7 it is the input with number 7, the rest
-- as read.
currentInput :: GitHubSetting -> PullNumber -> CurrentInput
currentInput setting number =
    CurrentInput {repository = repositoryInUse setting.here, number, stateDir = setting.here.stateDir}


-- | @pr update@'s input: the repository, the checkout root, the numbers
-- given, the in-use profile's rule paths and definitions (each 'Nothing'
-- without its key), every profile's terms with the built-in ones, the
-- mode and the state dir. From @pr update 7 --dry-run@ under a profile
-- with no @[repository] rule-paths@ it is the input with numbers @[7]@,
-- no rule paths and the mode 'AgentSessionTools.GitHub.Write.DryRun',
-- the rest as read.
updateInput :: GitHubSetting -> UpdateOptions -> UpdateInput
updateInput setting options =
    UpdateInput
        { repository = repositoryInUse setting.here
        , root = setting.here.root
        , numbers = options.numbers
        , rulePaths = table.rulePaths
        , definitions = table.definitions
        , terms = setting.here.terms
        , mode = options.mode
        , stateDir = setting.here.stateDir
        }
  where
    table = setting.here.entry.profile.repository


-- | @pr finish@'s input: the repository, the checkout root and the
-- working directory, the numbers given, the in-use profile's scratch
-- patterns, the profile's state root (as read: the dir that holds each
-- checkout's state dir by its key, since the copies go under the main
-- checkout's state dir, whose key may differ from the located
-- checkout's) and the mode. From
-- @pr finish 7@ run in @\/w\/sub@ of the checkout @\/w@ it is the input
-- with root @\/w@, directory @\/w\/sub@ and numbers @7@, the rest as
-- read.
finishInput :: GitHubSetting -> PullFinishOptions -> PullFinishInput
finishInput setting options =
    PullFinishInput
        { repository = repositoryInUse setting.here
        , root = setting.here.root
        , directory = setting.here.directory
        , numbers = options.numbers
        , scratch = setting.here.scratch
        , stateRoot = setting.here.stateRoot
        , mode = options.mode
        }
