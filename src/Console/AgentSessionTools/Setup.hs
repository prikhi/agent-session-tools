{- | What one invocation reads before its command: the checkout root and
origin of the current directory, every profile on the machine, and the
one in use (@--profile NAME@, else the one the origin picks); for a
command with state, that profile as a requirement, for a gate command
its @[gate]@ table and for @checks classify@ its @[checks]@ table; for a
GitHub command, the token and the client built with it. A local command
never asks gh for anything here.
-}
module Console.AgentSessionTools.Setup
    ( Setting (..)
    , Checkout (..)
    , locate
    , profileInUse
    , profileRequired
    , gateTableRequired
    , GateSetting (..)
    , gateSetting
    , gitHubClient
    , ChecksSetting (..)
    , checksSetting
    , checksTableRequired
    ) where

import Data.Text (Text)
import Effectful (Eff, IOE, liftIO, (:>))
import System.Directory (getCurrentDirectory)
import System.FilePath ((</>))

import Data.Text qualified as T

import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Doctor (Timed (..), timed)
import AgentSessionTools.Files (Files)
import AgentSessionTools.Git (Git, GitFailure, checkoutRoot, gitFailureExit, originUrl)
import AgentSessionTools.GitHub.Client (Client, ClientSettings (..), githubApi, newClient, toolUserAgent)
import AgentSessionTools.Process (Process)
import AgentSessionTools.Profile
    ( ChecksProfile
    , GateProfile
    , OriginHasNoProfileData (..)
    , Profile (..)
    , ProfileEntry (..)
    , ProfileError (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileTableAbsentData (..)
    , checksKeys
    , gateKeys
    , profileErrorExit
    , profileForOrigin
    , profileNamed
    , profilesDirectory
    , readProfiles
    )
import AgentSessionTools.Render (checkoutStop, profileStop, tokenStop)
import AgentSessionTools.State (StateDir, stateDirectory)
import AgentSessionTools.Token (ghProgram, readGhToken, tokenErrorExit)
import Console.AgentSessionTools.Finish (orStop, stop)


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
    readProfiles profilesDir >>= \case
        Left failure -> pure $ Left failure
        Right profiles -> do
            checkout <- timed $ do
                root <- checkoutRoot cwd
                either (pure . Left) (\found -> fmap (Checkout found) <$> originUrl found) root
            pure $ case wanted of
                Nothing -> Right Setting {checkout, profiles, named = Nothing, profilesDir}
                Just name -> case profileNamed name profiles of
                    Nothing -> Left $ ProfileNotFound ProfileNotFoundData {name, directory = profilesDir}
                    found -> Right Setting {checkout, profiles, named = found, profilesDir}


-- | The profile the run uses: the named one, else the one the checkout's
-- origin picks.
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


-- | The profile's @[gate]@ table, which every gate command reads: the
-- table, or the error naming the file, the table and its keys.
gateTableRequired :: Setting -> ProfileEntry -> Either ProfileError GateProfile
gateTableRequired setting entry = maybe (Left $ ProfileTableAbsent absent) Right entry.profile.gate
  where
    absent =
        ProfileTableAbsentData
            { file = setting.profilesDir </> T.unpack entry.name.unProfileName <> ".toml"
            , table = "gate"
            , keys = gateKeys
            }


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
    cwd <- liftIO getCurrentDirectory
    profilesDir <- liftIO profilesDirectory
    setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop command) profileErrorExit
    checkout <- orStop (checkoutStop command cwd) gitFailureExit setting.checkout.value
    entry <- orStop (profileStop command) profileErrorExit $ profileRequired setting checkout
    table <- orStop (profileStop command) profileErrorExit $ gateTableRequired setting entry
    stateDir <- liftIO $ stateDirectory entry.name checkout.root
    pure GateSetting {profileName = entry.name, table, root = checkout.root, stateDir}


-- | The client for a GitHub command: the token from gh, which the
-- command cannot run without (exit 6, with doctor as the next command).
gitHubClient :: (Process :> es, IOE :> es) => Text -> Eff es Client
gitHubClient command =
    readGhToken ghProgram >>= \case
        Left failure -> liftIO $ stop (tokenStop command failure) (tokenErrorExit failure)
        Right token -> liftIO $ newClient ClientSettings {baseUrl = githubApi, userAgent = toolUserAgent, token}


-- | What every checks command reads first.
data ChecksSetting = ChecksSetting
    { entry :: ProfileEntry
    -- ^ The profile in use, whose repository the commands read.
    , stateDir :: StateDir
    -- ^ The checkout's state dir under the profile, where
    -- @checks/\<pr\>.json@ lives.
    , client :: Client
    -- ^ The client with gh's token.
    , profilesDir :: FilePath
    -- ^ Where the profiles were read from, which a missing table's error
    -- names.
    }


-- | The checkout, the profile its origin picks, the state dir and the
-- client, or the stop line of whichever is missing, under the command's
-- name.
checksSetting
    :: (Git :> es, Files :> es, Clock :> es, Process :> es, IOE :> es) => Text -> Shared -> Eff es ChecksSetting
checksSetting command shared = do
    cwd <- liftIO getCurrentDirectory
    profilesDir <- liftIO profilesDirectory
    setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop command) profileErrorExit
    checkout <- orStop (checkoutStop command cwd) gitFailureExit setting.checkout.value
    entry <- orStop (profileStop command) profileErrorExit $ profileRequired setting checkout
    stateDir <- liftIO $ stateDirectory entry.name checkout.root
    client <- gitHubClient command
    pure ChecksSetting {entry, stateDir, client, profilesDir}


-- | The profile's @[checks]@ table, which @checks classify@ reads: the
-- table, or the error naming the file, the table and its keys.
checksTableRequired :: ChecksSetting -> Either ProfileError ChecksProfile
checksTableRequired setting = maybe (Left $ ProfileTableAbsent absent) Right setting.entry.profile.checks
  where
    absent =
        ProfileTableAbsentData
            { file = setting.profilesDir </> T.unpack setting.entry.name.unProfileName <> ".toml"
            , table = "checks"
            , keys = checksKeys
            }
