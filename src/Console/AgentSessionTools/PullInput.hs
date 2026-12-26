{- | The @pr@ commands' inputs that carry more than the repository and a
number: each built from what the wiring read before the command (the
'GitHubSetting': the checkout root, the profile in use, every
profile's private terms, its scratch patterns and the state dir) and
the command line's options. @open@'s base comes in decided
('Console.AgentSessionTools.Setup.baseRequired'); @update@ takes its
rule paths and definitions from the profile in use's @[repository]@
table. No decisions: each field is a value read.
-}
module Console.AgentSessionTools.PullInput
    ( openInput
    , bodyInput
    , updateInput
    ) where

import AgentSessionTools.Cli.Types (OpenOptions (..), UpdateOptions (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber)
import AgentSessionTools.Profile (Profile (..), ProfileEntry (..), RepositoryProfile (..))
import AgentSessionTools.Pull.Body (BodyInput (..))
import AgentSessionTools.Pull.Open (OpenInput (..))
import AgentSessionTools.Pull.Update (UpdateInput (..))
import Console.AgentSessionTools.Setup (GitHubSetting (..), Located (..), repositoryInUse)


-- | @pr open@'s input: the repository, the checkout root, the title,
-- the body file and the readiness given, the base decided, every
-- profile's terms, the state dir and the in-use profile's scratch
-- patterns.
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
-- every profile's terms and the state dir.
bodyInput :: GitHubSetting -> PullNumber -> FilePath -> BodyInput
bodyInput setting number bodyFile =
    BodyInput
        { repository = repositoryInUse setting.here
        , number
        , bodyFile
        , terms = setting.here.terms
        , stateDir = setting.here.stateDir
        }


-- | @pr update@'s input: the repository, the checkout root, the numbers
-- given, the in-use profile's rule paths and definitions (each 'Nothing'
-- without its key) and the state dir.
updateInput :: GitHubSetting -> UpdateOptions -> UpdateInput
updateInput setting options =
    UpdateInput
        { repository = repositoryInUse setting.here
        , root = setting.here.root
        , numbers = options.numbers
        , rulePaths = table.rulePaths
        , definitions = table.definitions
        , stateDir = setting.here.stateDir
        }
  where
    table = setting.here.entry.profile.repository
