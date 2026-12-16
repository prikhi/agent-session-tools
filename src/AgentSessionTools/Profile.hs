{- | The profile: one TOML file per project under the profiles folder,
holding every fact about the project the tool needs, so none is in
code. Every key is read once into its type as the file is parsed
("AgentSessionTools.Profile.Internal.Toml" is the reader, the types are
"AgentSessionTools.Profile.Types", both re-exported here); a key the
parser does not know, a missing required key or a value that breaks its
rule is an error naming the key. The @[repo]@ table is required; every
other table is read when present, and a command that needs an absent
one refuses by name. The profile for a checkout is the one whose
@repo.origin@ matches the checkout's origin URL in any of the spellings
git uses for GitHub; @--profile NAME@ names one instead.
@profiles/example.toml@ shows every key.
-}
module AgentSessionTools.Profile
    ( -- * The profile
      Profile (..)
    , RepoProfile (..)
    , WatchProfile (..)
    , ChecksProfile (..)
    , GateProfile (..)
    , TranscriptProfile (..)
    , ModelName (..)
    , ModelPrices (..)
    , Price (unPrice)
    , mkPrice
    , CensusProfile (..)
    , ProcedureName (..)
    , Procedure (..)
    , Pattern
    , mkPattern
    , patternSource
    , patternMatches
    , EvalProfile (..)
    , DiagramProfile (..)
    , Puppeteer (..)
    , PrivateProfile (..)
    , parseProfile

      -- * The profiles on the machine
    , ProfileName (..)
    , ProfileEntry (..)
    , profilesDirectory
    , readProfiles
    , profileNamed
    , profileForOrigin
    , originRepo
    , ProfileError (..)
    , describeProfileError
    , profileErrorExit
    ) where

import Data.Bifunctor (first)
import Data.Foldable (asum)
import Data.List (find)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (Eff, (:>))
import System.Directory (XdgDirectory (XdgConfig), getXdgDirectory)
import System.FilePath (dropExtension, takeDirectory, takeExtension, (</>))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Exit (Exit (UsageError))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, describeFileProblem, listFiles, readBytes)
import AgentSessionTools.GitHub.Types (RepoRef, parseRepoRef)
import AgentSessionTools.Profile.Internal.Toml (parseProfile)
import AgentSessionTools.Profile.Types
    ( CensusProfile (..)
    , ChecksProfile (..)
    , DiagramProfile (..)
    , EvalProfile (..)
    , GateProfile (..)
    , ModelName (..)
    , ModelPrices (..)
    , Pattern
    , Price (unPrice)
    , PrivateProfile (..)
    , Procedure (..)
    , ProcedureName (..)
    , Profile (..)
    , Puppeteer (..)
    , RepoProfile (..)
    , TranscriptProfile (..)
    , WatchProfile (..)
    , mkPattern
    , mkPrice
    , patternMatches
    , patternSource
    )
import AgentSessionTools.Token (ghHost)


-- | A profile's name: its file's name without @.toml@.
newtype ProfileName = ProfileName {unProfileName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A profile read from the folder, by name.
data ProfileEntry = ProfileEntry
    { name :: ProfileName
    , profile :: Profile
    }
    deriving stock (Eq, Show)


-- | @$XDG_CONFIG_HOME/agent-session-tools/profiles@, with
-- @$XDG_CONFIG_HOME@ falling back to @~/.config@ (the XDG base directory
-- rule, as @directory@'s 'getXdgDirectory' applies it).
profilesDirectory :: IO FilePath
profilesDirectory = getXdgDirectory XdgConfig $ "agent-session-tools" </> "profiles"


-- | Every @*.toml@ file at the top of the folder, parsed, in name order;
-- a folder that is not there holds no profiles. One file that does not
-- parse stops the read by name.
readProfiles :: (Files :> es) => FilePath -> Eff es (Either ProfileError [ProfileEntry])
readProfiles dir =
    listFiles dir >>= \case
        Left failure
            | failure.problem == Missing -> pure $ Right []
            | otherwise -> pure $ Left $ ProfilesUnlisted dir failure.problem
        Right paths ->
            sequenceA <$> traverse entry [p | p <- paths, takeExtension p == ".toml", takeDirectory p == "."]
  where
    entry relative = do
        let file = dir </> relative
        readBytes file >>= \case
            Left failure -> pure $ Left $ ProfileUnreadable file failure.problem
            Right bytes -> pure $ do
                text <- first (const $ ProfileInvalid file ["the file is not UTF-8"]) $ TE.decodeUtf8' bytes
                profile <- first (ProfileInvalid file) $ parseProfile text
                pure ProfileEntry {name = ProfileName $ T.pack $ dropExtension relative, profile}


-- | The profile with the name, if one was read.
profileNamed :: ProfileName -> [ProfileEntry] -> Maybe ProfileEntry
profileNamed wanted = find $ \entry -> entry.name == wanted


-- | The profile whose @repo.origin@ the origin URL names, if one was
-- read.
profileForOrigin :: Text -> [ProfileEntry] -> Maybe ProfileEntry
profileForOrigin url entries = do
    repo <- originRepo url
    find (\entry -> entry.profile.repo.origin == repo) entries


-- | The repository an origin URL names, in the spellings git uses for
-- GitHub: @git\@github.com:O/R.git@, @https://github.com/O/R@ (@.git@
-- optional) and @ssh://git\@github.com/O/R.git@. From
-- @git\@github.com:example-org/example-repo.git@ the repository is
-- @example-org/example-repo@; a URL of another host or shape is
-- 'Nothing'.
originRepo :: Text -> Maybe RepoRef
originRepo url = do
    rest <- asum $ map (`T.stripPrefix` url) prefixes
    let noSlash = fromMaybe rest $ T.stripSuffix "/" rest
        slug = fromMaybe noSlash $ T.stripSuffix ".git" noSlash
    either (const Nothing) Just $ parseRepoRef slug
  where
    prefixes = ["git@" <> ghHost <> ":", "https://" <> ghHost <> "/", "ssh://git@" <> ghHost <> "/"]


-- | Why the profiles could not be used.
data ProfileError
    = -- | The profiles folder could not be listed (a folder that is not
      -- there is no profiles, not this).
      ProfilesUnlisted FilePath FileProblem
    | -- | A profile file could not be read.
      ProfileUnreadable FilePath FileProblem
    | -- | A profile file is not TOML, or not the shape: every problem
      -- found.
      ProfileInvalid FilePath [Text]
    | -- | @--profile NAME@ names no file in the folder.
      ProfileNotFound ProfileName FilePath
    deriving stock (Eq, Show)


-- | One line per problem, naming the file.
describeProfileError :: ProfileError -> Text
describeProfileError = \case
    ProfilesUnlisted dir problem -> T.pack dir <> ": " <> describeFileProblem problem
    ProfileUnreadable file problem -> T.pack file <> ": " <> describeFileProblem problem
    ProfileInvalid file problems -> T.intercalate "\n" $ map ((T.pack file <> ": ") <>) problems
    ProfileNotFound wanted dir ->
        "no profile named "
            <> wanted.unProfileName
            <> " ("
            <> T.pack (dir </> T.unpack wanted.unProfileName <> ".toml")
            <> ")"


-- | A profile error is a usage or profile error: nothing ran.
profileErrorExit :: ProfileError -> Exit
profileErrorExit _ = UsageError
