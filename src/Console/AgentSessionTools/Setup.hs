{- | What a run reads before its command: the checkout root and origin of
the current directory, every profile on the machine, and the one the run
uses (@--profile NAME@, else the one the origin picks); for a GitHub
command, the token and the client built with it. A local command never
asks gh for anything here.
-}
module Console.AgentSessionTools.Setup
    ( Setting (..)
    , Checkout (..)
    , locate
    , profileInUse
    , gitHubClient
    ) where

import Data.Text (Text)
import Effectful (Eff, IOE, liftIO, (:>))

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Doctor (Timed (..), timed)
import AgentSessionTools.Files (Files)
import AgentSessionTools.Git (Git, GitFailure, checkoutRoot, originUrl)
import AgentSessionTools.GitHub.Client (Client, ClientSettings (..), githubApi, newClient, toolUserAgent)
import AgentSessionTools.Process (Process)
import AgentSessionTools.Profile
    ( ProfileEntry (..)
    , ProfileError (ProfileNotFound)
    , ProfileName
    , ProfileNotFoundData (..)
    , profileForOrigin
    , profileNamed
    , readProfiles
    )
import AgentSessionTools.Render (tokenStop)
import AgentSessionTools.Token (ghProgram, readGhToken, tokenErrorExit)
import Console.AgentSessionTools.Finish (stop)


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


-- | The client for a GitHub command: the token from gh, which the
-- command cannot run without (exit 6, with doctor as the next command).
gitHubClient :: (Process :> es, IOE :> es) => Text -> Eff es Client
gitHubClient command =
    readGhToken ghProgram >>= \case
        Left failure -> liftIO $ stop (tokenStop command failure) (tokenErrorExit failure)
        Right token -> liftIO $ newClient ClientSettings {baseUrl = githubApi, userAgent = toolUserAgent, token}
