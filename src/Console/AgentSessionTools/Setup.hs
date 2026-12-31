{- | What one invocation reads before its command: the checkout root and
origin of the current directory, every profile on the machine, and the
one in use (@--profile NAME@, else the one matching the origin); every
profile alone, for a command that reads no origin ('everyProfile'); for a
command with state, that profile as a requirement with the state dir
('located', the one sequence every such command runs: 'Located' carries
every profile's private terms, which a posting command scans with, the
scratch patterns of the profile in use and the working directory), the table the command
requires ('tableRequired'):

- a gate command, its @[gate]@ table;
- @checks classify@, its @[checks]@ table;
- @watch@, its @[watch]@ table;
- a @transcript@ command and @census commands@, its @[transcript]@
  table;
- @census scripts@ without a @DIR@, its @[census]@ table;
- @diagram render@, its @[diagram]@ table.

Then, for @pr open@, its base ('baseRequired': @--base@, else the
profile's @default-base@, else a usage stop); the repository the
profile in use names ('repositoryInUse'); a profile's scratch patterns
('scratchPatterns'); the profile's file, which a
stop names as the file to edit ('profileFile'); for a GitHub command,
the token and the client built with it, and for one with state, the
client and the state dir together ('GitHubSetting'). A local command
never asks gh for anything here.
-}
module Console.AgentSessionTools.Setup
    ( Setting (..)
    , Checkout (..)
    , locate
    , everyProfile
    , profileInUse
    , profileRequired
    , Located (..)
    , located
    , repositoryInUse
    , scratchPatterns
    , tableRequired
    , GateSetting (..)
    , gateSetting
    , gitHubClient
    , GitHubSetting (..)
    , gitHubSetting
    , checksTableRequired
    , watchTableRequired
    , transcriptTableRequired
    , censusTableRequired
    , diagramTableRequired
    , profileFile
    , baseRequired
    ) where

import Data.Text (Text)
import Effectful (Eff, IOE, liftIO, (:>))
import System.Directory (getCurrentDirectory)
import System.FilePath ((</>))

import Data.Text qualified as T

import AgentSessionTools.Cli.Pull (openCommandWords)
import AgentSessionTools.Cli.Types (CommandLineError (..), Shared (..))
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Doctor (Timed (..), timed)
import AgentSessionTools.Files (Files)
import AgentSessionTools.Git (Git, GitFailure, checkoutRoot, gitFailureExit, originUrl)
import AgentSessionTools.GitHub.Client (Client, ClientSettings (..), githubApi, newClient, toolUserAgent)
import AgentSessionTools.GitHub.Types (Branch, Repository)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Process (Process)
import AgentSessionTools.Profile
    ( CensusProfile
    , ChecksProfile
    , DiagramProfile
    , GateProfile
    , OriginHasNoProfileData (..)
    , Profile (..)
    , ProfileEntry (..)
    , ProfileError (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileTableAbsentData (..)
    , RepositoryProfile (..)
    , ScratchProfile (..)
    , TranscriptProfile
    , WatchProfile
    , censusKeys
    , checksKeys
    , diagramKeys
    , gateKeys
    , profileErrorExit
    , profileForOrigin
    , profileNamed
    , profilesDirectory
    , readProfiles
    , transcriptKeys
    , watchKeys
    )
import AgentSessionTools.Pull.Open (openBase)
import AgentSessionTools.Render (checkoutStop, profileStop, tokenStop)
import AgentSessionTools.Scan (scanTerms)
import AgentSessionTools.ScratchFiles (ScratchPattern)
import AgentSessionTools.State (StateDir (..), stateDirectoryUnder, stateRootOf)
import AgentSessionTools.Token (ghProgram, readGhToken, tokenErrorExit)
import Console.AgentSessionTools.Finish (orStop, stop, stopUsage)


-- | What was read: the checkout, timed, every profile, and the one
-- @--profile NAME@ named.
data Setting = Setting
    { checkout :: Timed (Either GitFailure Checkout)
    -- ^ The checkout the current directory is in, or why git could not say.
    , profiles :: [ProfileEntry]
    -- ^ Every profile on the machine.
    , named :: Maybe ProfileEntry
    -- ^ The profile @--profile NAME@ named; the run stopped when the name
    -- matched no file.
    , profilesDir :: FilePath
    -- ^ Where the profiles were read from.
    }


-- | The checkout the current directory is in.
data Checkout = Checkout
    { root :: FilePath
    -- ^ The checkout root, absolute.
    , origin :: Text
    -- ^ The origin URL as the checkout spells it.
    }
    deriving stock (Eq, Show)


-- | Read the profiles from the directory, the checkout from the current
-- directory, and the named profile when @--profile@ was given.
locate
    :: (Git :> es, Files :> es, Clock :> es)
    => FilePath -> Maybe ProfileName -> FilePath -> Eff es (Either ProfileError Setting)
locate profilesDir wanted cwd =
    everyProfile profilesDir wanted >>= \case
        Left failure -> pure $ Left failure
        Right profiles -> do
            checkout <- timed $ do
                root <- checkoutRoot cwd
                either (pure . Left) (\found -> fmap (Checkout found) <$> originUrl found) root
            pure $ Right Setting {checkout, profiles, named = (`profileNamed` profiles) =<< wanted, profilesDir}


-- | Every profile on the machine, read from the directory, for a command
-- that reads no checkout origin: the profiles, or the error of a
-- @--profile NAME@ that names no profile file there.
everyProfile :: (Files :> es) => FilePath -> Maybe ProfileName -> Eff es (Either ProfileError [ProfileEntry])
everyProfile profilesDir wanted =
    readProfiles profilesDir >>= \case
        Left failure -> pure $ Left failure
        Right profiles -> pure $ case wanted of
            Just name
                | Nothing <- profileNamed name profiles ->
                    Left $ ProfileNotFound ProfileNotFoundData {name, directory = profilesDir}
            _ -> Right profiles


-- | The profile the run uses: the named one, else the one matching the
-- checkout's origin.
profileInUse :: Setting -> Maybe ProfileEntry
profileInUse setting = case setting.named of
    Just entry -> Just entry
    Nothing -> case setting.checkout.value of
        Right checkout -> profileForOrigin checkout.origin setting.profiles
        Left _ -> Nothing


-- | The profile the run uses, for a command that cannot run without one
-- (its state dir is the profile's): 'profileInUse', or the error naming
-- the origin no profile names.
profileRequired :: Setting -> Checkout -> Either ProfileError ProfileEntry
profileRequired setting checkout =
    maybe (Left $ OriginHasNoProfile none) Right $ profileInUse setting
  where
    none = OriginHasNoProfileData {origin = checkout.origin, directory = setting.profilesDir}


-- | What every command with state reads first: the checkout, the profile
-- in use, its state root and the state dir under it, the profiles
-- directory, the private terms of every profile on the machine, the
-- scratch patterns of the profile in use and the working directory.
data Located = Located
    { entry :: ProfileEntry
    -- ^ The profile in use.
    , root :: FilePath
    -- ^ The checkout root.
    , stateRoot :: FilePath
    -- ^ The profile's state root ('stateRootOf'), which holds every
    -- checkout's state dir for the profile.
    , stateDir :: StateDir
    -- ^ The checkout's state dir under the profile's state root.
    , profilesDir :: FilePath
    -- ^ Where the profiles were read from, which a missing table's error
    -- names.
    , terms :: [Term]
    -- ^ The terms a posting command's pre-checks run with, whichever
    -- profile is in use: every profile's on the machine, plus the ones
    -- built into the tool ('scanTerms').
    , scratch :: [ScratchPattern]
    -- ^ The scratch patterns of the profile in use ('scratchPatterns').
    , directory :: FilePath
    -- ^ The working directory the tool runs in, which @pr finish@'s
    -- @cd@ line reads.
    }


-- | The checkout the current directory is in, the profile in use (named,
-- else the origin's) and the state dir, or the stop line of whichever is
-- missing, under the command's name.
located :: (Git :> es, Files :> es, Clock :> es, IOE :> es) => Text -> Shared -> Eff es Located
located command shared = do
    cwd <- liftIO getCurrentDirectory
    profilesDir <- liftIO profilesDirectory
    setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop command) profileErrorExit
    checkout <- orStop (checkoutStop command cwd) gitFailureExit setting.checkout.value
    entry <- orStop (profileStop command) profileErrorExit $ profileRequired setting checkout
    stateRoot <- liftIO $ stateRootOf entry.name
    pure
        Located
            { entry
            , root = checkout.root
            , stateRoot
            , stateDir = StateDir $ stateDirectoryUnder stateRoot checkout.root
            , profilesDir
            , terms = scanTerms setting.profiles
            , scratch = scratchPatterns entry
            , directory = cwd
            }


-- | The base branch @pr open@ merges into, decided by
-- 'AgentSessionTools.Pull.Open.openBase' (@--base B@ when given, else
-- the profile's @[repository] default-base@); with neither, the usage
-- stop naming both, exit 2.
baseRequired :: (IOE :> es) => Maybe Branch -> Located -> Eff es Branch
baseRequired given here =
    maybe (liftIO $ stopUsage noBase) pure $ openBase given here.entry.profile.repository.defaultBase
  where
    noBase =
        CommandLineError
            { commandWords = openCommandWords
            , problem = "give --base B, or set default-base under [repository] in the profile"
            }


-- | The repository the profile in use names: its @[repository] origin@,
-- which every GitHub command reads.
repositoryInUse :: Located -> Repository
repositoryInUse here = here.entry.profile.repository.origin


-- | The scratch patterns of a profile: its @[scratch] patterns@, none
-- without the table.
scratchPatterns :: ProfileEntry -> [ScratchPattern]
scratchPatterns entry = maybe [] (.patterns) entry.profile.scratch


-- | A table of the profile in use that the command needs, read by the
-- function given: the table, or the error naming the file, the table
-- and its keys.
tableRequired :: Text -> [Text] -> (Profile -> Maybe table) -> Located -> Either ProfileError table
tableRequired table keys tableOf here = maybe (Left $ ProfileTableAbsent absent) Right $ tableOf here.entry.profile
  where
    absent = ProfileTableAbsentData {file = profileFile here, table, keys}


-- | The file of the profile in use: its name under the profiles
-- directory, with the extension. From the profile @example@ read under
-- @/srv/example/profiles@ it is @/srv/example/profiles/example.toml@.
profileFile :: Located -> FilePath
profileFile here = here.profilesDir </> T.unpack here.entry.name.unProfileName <> ".toml"


-- | What every gate command reads first.
data GateSetting = GateSetting
    { profileName :: ProfileName
    -- ^ The name of the profile in use, which the log path carries.
    , table :: GateProfile
    -- ^ Its @[gate]@ table.
    , root :: FilePath
    -- ^ The checkout root.
    , stateDir :: StateDir
    -- ^ The checkout's state dir under the profile.
    }


-- | The checkout, the profile, its @[gate]@ table and the state dir, or
-- the stop line of whichever is missing, under the command's name.
gateSetting :: (Git :> es, Files :> es, Clock :> es, IOE :> es) => Text -> Shared -> Eff es GateSetting
gateSetting command shared = do
    here <- located command shared
    table <- orStop (profileStop command) profileErrorExit $ tableRequired "gate" gateKeys (.gate) here
    pure GateSetting {profileName = here.entry.name, table, root = here.root, stateDir = here.stateDir}


-- | The client for a GitHub command: the token from gh, which the
-- command cannot run without (exit 6, with doctor as the next command).
gitHubClient :: (Process :> es, IOE :> es) => Text -> Eff es Client
gitHubClient command =
    readGhToken ghProgram >>= \case
        Left failure -> liftIO $ stop (tokenStop command failure) (tokenErrorExit failure)
        Right token -> liftIO $ newClient ClientSettings {baseUrl = githubApi, userAgent = toolUserAgent, token}


-- | What every GitHub command reads first: the @checks@ commands,
-- @watch@ and the @pr@ commands.
data GitHubSetting = GitHubSetting
    { here :: Located
    -- ^ Where the command runs, as 'located' read it: the checkout's
    -- root, the profile in use (whose repository the commands read), the
    -- private terms of every profile and the scratch patterns of the one
    -- in use. Last, the state dir, where @checks/\<pr\>.json@,
    -- @watch/\<pr\>.json@, @pulls/\<pr\>.json@ and @updates/\<pr\>.json@
    -- live.
    , client :: Client
    -- ^ The client with gh's token.
    }


-- | The checkout, the profile in use (@--profile@, else the one matching
-- the checkout's origin), the state dir and the client, or the stop line
-- of whichever is missing, under the command's name.
gitHubSetting
    :: (Git :> es, Files :> es, Clock :> es, Process :> es, IOE :> es) => Text -> Shared -> Eff es GitHubSetting
gitHubSetting command shared = do
    here <- located command shared
    client <- gitHubClient command
    pure GitHubSetting {here, client}


-- | The profile's @[checks]@ table, which @checks classify@ reads: the
-- table, or the error naming the file, the table and its keys.
checksTableRequired :: GitHubSetting -> Either ProfileError ChecksProfile
checksTableRequired setting = tableRequired "checks" checksKeys (.checks) setting.here


-- | The profile's @[watch]@ table, which @watch@ reads: the table, or
-- the error naming the file, the table and its keys.
watchTableRequired :: GitHubSetting -> Either ProfileError WatchProfile
watchTableRequired setting = tableRequired "watch" watchKeys (.watch) setting.here


-- | The profile's @[transcript]@ table, which both @transcript@ commands
-- read: the table, or the error naming the file, the table and its keys.
-- Over 'Located' alone, since a transcript command reads no GitHub and
-- builds no client.
transcriptTableRequired :: Located -> Either ProfileError TranscriptProfile
transcriptTableRequired = tableRequired "transcript" transcriptKeys (.transcript)


-- | The profile's @[census]@ table, which @census scripts@ reads when
-- the call names no @DIR@: the table, or the error naming the file, the
-- table and its keys. Takes only 'Located' (no client), like
-- 'transcriptTableRequired'.
censusTableRequired :: Located -> Either ProfileError CensusProfile
censusTableRequired = tableRequired "census" censusKeys (.census)


-- | The profile's @[diagram]@ table, which @diagram render@ reads: the
-- table, or the error naming the file, the table and its keys. Takes
-- only 'Located' (no client), like 'transcriptTableRequired'.
diagramTableRequired :: Located -> Either ProfileError DiagramProfile
diagramTableRequired = tableRequired "diagram" diagramKeys (.diagram)
