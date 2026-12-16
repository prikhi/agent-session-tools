{- | What a run reads before its command: the checkout root and origin of
the current folder, every profile on the machine, and the one the run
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
import Effectful (Eff, (:>))

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Doctor (Timed (..), timed)
import AgentSessionTools.Exit (Exit (Unreachable))
import AgentSessionTools.Files (Files)
import AgentSessionTools.Git (Git, GitFailure, originUrl, repoRoot)
import AgentSessionTools.GitHub.Client (Client, ClientSettings (..), githubApi, newClient, toolUserAgent)
import AgentSessionTools.Profile
    ( ProfileEntry (..)
    , ProfileError (ProfileNotFound)
    , ProfileName
    , profileForOrigin
    , profileNamed
    , readProfiles
    )
import AgentSessionTools.Render (tokenRefusal)
import AgentSessionTools.Token (ghProgram, readGhToken)
import Console.AgentSessionTools.Finish (refuse)


-- | What was read: the checkout, timed, every profile, and the one
-- @--profile NAME@ named.
data Setting = Setting
    { checkout :: Timed (Either GitFailure Checkout)
    , profiles :: [ProfileEntry]
    , named :: Maybe ProfileEntry
    -- ^ The profile @--profile NAME@ named; the run refused when the name
    -- matched no file.
    , profilesDir :: FilePath
    }


-- | The checkout the current folder is in.
data Checkout = Checkout
    { root :: FilePath
    , origin :: Text
    -- ^ The origin URL as the checkout spells it.
    }
    deriving stock (Eq, Show)


-- | Read the profiles from the folder, the checkout from the current
-- folder, and the named profile when @--profile@ was given.
locate
    :: (Git :> es, Files :> es, Clock :> es)
    => FilePath -> Maybe ProfileName -> FilePath -> Eff es (Either ProfileError Setting)
locate profilesDir wanted cwd =
    readProfiles profilesDir >>= \case
        Left failure -> pure $ Left failure
        Right profiles -> do
            checkout <- timed $ do
                root <- repoRoot cwd
                either (pure . Left) (\r -> fmap (Checkout r) <$> originUrl r) root
            pure $ case wanted of
                Nothing -> Right Setting {checkout, profiles, named = Nothing, profilesDir}
                Just name -> case profileNamed name profiles of
                    Nothing -> Left $ ProfileNotFound name profilesDir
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
gitHubClient :: Text -> IO Client
gitHubClient command =
    readGhToken ghProgram >>= \case
        Left failure -> refuse (tokenRefusal command failure) Unreachable
        Right token -> newClient ClientSettings {baseUrl = githubApi, userAgent = toolUserAgent, token}
