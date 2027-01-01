{- | The profile: one TOML file per project under the profiles directory,
holding every fact about the project the tool needs, so none is in code.
"AgentSessionTools.Profile.Internal.Toml" reads every key once into
"AgentSessionTools.Profile.Types", both re-exported here; a key the
reader does not know, a missing required key or a value that breaks its
rule is an error naming the key. @[repository]@ is required; every other
table is read when present, and a command that needs an absent one
refuses by name. The profile for a checkout is the one whose
@repository.origin@ matches the checkout's origin URL in any of the
spellings git uses for GitHub; @--profile NAME@ names one instead. Also
here: the profiles on the machine, listed from the profiles directory,
and why a profile could not be used (@ProfileError@: the directory
unlisted, a file unreadable or invalid, the named one not found, no
profile for the origin, a table the command needs absent), described
one line per problem, with its exit function beside it. The reader
also gives the rule of a profile's bound ('parseBound': above zero and
under 'harnessCeiling') and the key list of each table a command may
need.
-}
module AgentSessionTools.Profile
    ( -- * The profile
      Profile (..)
    , RepositoryProfile (..)
    , Definition (..)
    , WatchProfile (..)
    , ChecksProfile (..)
    , RecentRuns (..)
    , parseRecentRuns
    , GateProfile (..)
    , LogDir (..)
    , parseLogDir
    , watchKeys
    , gateKeys
    , checksKeys
    , transcriptKeys
    , censusKeys
    , mutateKeys
    , diagramKeys
    , harnessCeiling
    , parseBound
    , TranscriptProfile (..)
    , ProjectsDir (..)
    , parseProjectsDir
    , ModelName (..)
    , ModelPrices (..)
    , Price (unPrice)
    , parsePrice
    , CensusProfile (..)
    , NotesRoot (..)
    , parseNotesRoot
    , ProcedureName (..)
    , Procedure (..)
    , Pattern
    , parsePattern
    , literalPattern
    , patternSource
    , patternMatches
    , patternMatchStart
    , GroupedPattern
    , parseGroupedPattern
    , groupedPattern
    , patternGroup
    , MutateProfile (..)
    , EvalProfile (..)
    , DiagramProfile (..)
    , defaultRenderer
    , InitDirective
    , parseInitDirective
    , initDirectiveText
    , initLinePrefix
    , Puppeteer (..)
    , PrivateProfile (..)
    , AllowEntry (..)
    , ScratchProfile (..)
    , parseProfile

      -- * The profiles on the machine
    , ProfileName (..)
    , ProfileEntry (..)
    , profilesDirectory
    , readProfiles
    , profileNamed
    , profileForOrigin
    , originRepository
    , ProfileError (..)
    , ProfilesUnlistedData (..)
    , ProfileUnreadableData (..)
    , ProfileInvalidData (..)
    , ProfileNotFoundData (..)
    , OriginHasNoProfileData (..)
    , ProfileTableAbsentData (..)
    , describeProfileError
    , profileErrorExit
    ) where

import Data.Bifunctor (first)
import Data.Foldable (asum)
import Data.List (find)
import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (Eff, (:>))
import System.Directory (XdgDirectory (XdgConfig), getXdgDirectory)
import System.FilePath (dropExtension, takeDirectory, takeExtension, (</>))

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Exit (Exit (UsageError))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, describeFileProblem, listFiles, readBytes)
import AgentSessionTools.GitHub.Types (Repository, parseRepository)
import AgentSessionTools.Profile.Internal.Toml
    ( censusKeys
    , checksKeys
    , diagramKeys
    , gateKeys
    , harnessCeiling
    , mutateKeys
    , parseBound
    , parseProfile
    , transcriptKeys
    , watchKeys
    )
import AgentSessionTools.Profile.Types
    ( AllowEntry (..)
    , CensusProfile (..)
    , ChecksProfile (..)
    , Definition (..)
    , DiagramProfile (..)
    , EvalProfile (..)
    , GateProfile (..)
    , GroupedPattern
    , InitDirective
    , LogDir (..)
    , ModelName (..)
    , ModelPrices (..)
    , MutateProfile (..)
    , NotesRoot (..)
    , Pattern
    , Price (unPrice)
    , PrivateProfile (..)
    , Procedure (..)
    , ProcedureName (..)
    , Profile (..)
    , ProjectsDir (..)
    , Puppeteer (..)
    , RecentRuns (..)
    , RepositoryProfile (..)
    , ScratchProfile (..)
    , TranscriptProfile (..)
    , WatchProfile (..)
    , defaultRenderer
    , groupedPattern
    , initDirectiveText
    , initLinePrefix
    , literalPattern
    , parseGroupedPattern
    , parseInitDirective
    , parseLogDir
    , parseNotesRoot
    , parsePattern
    , parsePrice
    , parseProjectsDir
    , parseRecentRuns
    , patternGroup
    , patternMatchStart
    , patternMatches
    , patternSource
    )
import AgentSessionTools.Token (ghHost)


-- | A profile's name: its file's name without @.toml@.
newtype ProfileName = ProfileName {unProfileName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A profile read from the directory, by name.
data ProfileEntry = ProfileEntry
    { name :: ProfileName
    -- ^ The file's stem.
    , profile :: Profile
    -- ^ The file, parsed.
    }
    deriving stock (Eq, Show)


-- | @$XDG_CONFIG_HOME/agent-session-tools/profiles@, with
-- @$XDG_CONFIG_HOME@ falling back to @~/.config@ (the XDG base directory
-- rule, as @directory@'s 'getXdgDirectory' applies it).
profilesDirectory :: IO FilePath
profilesDirectory = getXdgDirectory XdgConfig $ "agent-session-tools" </> "profiles"


-- | Every @*.toml@ file at the top of the directory, parsed, in name
-- order; a directory that is not there holds no profiles. One file that
-- does not parse stops the read by name.
readProfiles :: (Files :> es) => FilePath -> Eff es (Either ProfileError [ProfileEntry])
readProfiles directory =
    listFiles directory >>= \case
        Left failure
            | failure.problem == Missing -> pure $ Right []
            | otherwise ->
                pure $ Left $ ProfilesUnlisted ProfilesUnlistedData {directory, problem = failure.problem}
        Right paths ->
            sequenceA
                <$> traverse entry [relative | relative <- paths, takeExtension relative == ".toml", atTop relative]
  where
    atTop relative = takeDirectory relative == "."
    entry relative = do
        let file = directory </> relative
        readBytes file >>= \case
            Left failure -> pure $ Left $ ProfileUnreadable ProfileUnreadableData {file, problem = failure.problem}
            Right bytes -> pure $ do
                text <- first (const $ invalid file $ pure "the file is not UTF-8") $ TE.decodeUtf8' bytes
                profile <- first (invalid file) $ parseProfile text
                pure ProfileEntry {name = ProfileName $ T.pack $ dropExtension relative, profile}
    invalid file problems = ProfileInvalid ProfileInvalidData {file, problems}


-- | The profile with the name, if one was read.
profileNamed :: ProfileName -> [ProfileEntry] -> Maybe ProfileEntry
profileNamed wanted = find $ \entry -> entry.name == wanted


-- | The profile whose @repository.origin@ the origin URL names, if one
-- was read.
profileForOrigin :: Text -> [ProfileEntry] -> Maybe ProfileEntry
profileForOrigin url entries = do
    repository <- originRepository url
    find (\entry -> entry.profile.repository.origin == repository) entries


-- | The repository an origin URL names, in the spellings git uses for
-- GitHub: @git\@github.com:O/R.git@, @https://github.com/O/R@ (@.git@
-- optional) and @ssh://git\@github.com/O/R.git@. From
-- @git\@github.com:example-org/example-repo.git@ the repository is
-- @example-org/example-repo@; a URL of another host or shape is
-- 'Nothing'.
originRepository :: Text -> Maybe Repository
originRepository url = do
    rest <- asum $ map (`T.stripPrefix` url) prefixes
    let noSlash = fromMaybe rest $ T.stripSuffix "/" rest
        ownerAndName = fromMaybe noSlash $ T.stripSuffix ".git" noSlash
    either (const Nothing) Just $ parseRepository ownerAndName
  where
    prefixes = ["git@" <> ghHost <> ":", "https://" <> ghHost <> "/", "ssh://git@" <> ghHost <> "/"]


-- | Why the profiles could not be used.
data ProfileError
    = -- | The profiles directory could not be listed (a directory that is
      -- not there is no profiles, not this).
      ProfilesUnlisted ProfilesUnlistedData
    | -- | A profile file could not be read.
      ProfileUnreadable ProfileUnreadableData
    | -- | A profile file is not TOML, or not the shape.
      ProfileInvalid ProfileInvalidData
    | -- | @--profile NAME@ names no file in the directory.
      ProfileNotFound ProfileNotFoundData
    | -- | No profile names the checkout's origin, and the command needs
      -- one.
      OriginHasNoProfile OriginHasNoProfileData
    | -- | The profile in use lacks a table the command needs.
      ProfileTableAbsent ProfileTableAbsentData
    deriving stock (Eq, Show)


-- | The directory that could not be listed, and why.
data ProfilesUnlistedData = ProfilesUnlistedData
    { directory :: FilePath
    -- ^ The profiles directory.
    , problem :: FileProblem
    -- ^ Why it could not be listed.
    }
    deriving stock (Eq, Show)


-- | The file that could not be read, and why.
data ProfileUnreadableData = ProfileUnreadableData
    { file :: FilePath
    -- ^ The profile file.
    , problem :: FileProblem
    -- ^ Why it could not be read.
    }
    deriving stock (Eq, Show)


-- | The file that does not parse, and every problem found.
data ProfileInvalidData = ProfileInvalidData
    { file :: FilePath
    -- ^ The profile file.
    , problems :: NonEmpty Text
    -- ^ Every problem the reader found, each naming its key.
    }
    deriving stock (Eq, Show)


-- | The name that matched no file, and where it was looked for.
data ProfileNotFoundData = ProfileNotFoundData
    { name :: ProfileName
    -- ^ The name @--profile@ gave.
    , directory :: FilePath
    -- ^ The profiles directory.
    }
    deriving stock (Eq, Show)


-- | The origin no profile names, and where the profiles were looked for.
data OriginHasNoProfileData = OriginHasNoProfileData
    { origin :: Text
    -- ^ The checkout's origin URL as the checkout spells it.
    , directory :: FilePath
    -- ^ The profiles directory.
    }
    deriving stock (Eq, Show)


-- | The profile that lacks a table, the table, and the keys it takes.
data ProfileTableAbsentData = ProfileTableAbsentData
    { file :: FilePath
    -- ^ The profile file.
    , table :: Text
    -- ^ The table's name, without brackets.
    , keys :: [Text]
    -- ^ The keys the table takes, as @profiles/example.toml@ shows them.
    }
    deriving stock (Eq, Show)


-- | One line per problem, naming the file.
describeProfileError :: ProfileError -> Text
describeProfileError = \case
    ProfilesUnlisted unlisted -> T.pack unlisted.directory <> ": " <> describeFileProblem unlisted.problem
    ProfileUnreadable unreadable -> T.pack unreadable.file <> ": " <> describeFileProblem unreadable.problem
    ProfileInvalid invalid ->
        T.intercalate "\n" $ map ((T.pack invalid.file <> ": ") <>) $ NE.toList invalid.problems
    ProfileNotFound notFound ->
        "no profile named "
            <> notFound.name.unProfileName
            <> " ("
            <> T.pack (notFound.directory </> T.unpack notFound.name.unProfileName <> ".toml")
            <> ")"
    OriginHasNoProfile none ->
        "no profile in "
            <> T.pack none.directory
            <> " names the checkout's origin "
            <> none.origin
            <> "; doctor writes the smallest one"
    ProfileTableAbsent absent ->
        T.pack absent.file
            <> ": no ["
            <> absent.table
            <> "] table; add it with "
            <> T.intercalate ", " absent.keys
            <> ", as profiles/example.toml shows"


-- | A profile error is a usage or profile error: nothing ran.
profileErrorExit :: ProfileError -> Exit
profileErrorExit = \case
    ProfilesUnlisted _ -> UsageError
    ProfileUnreadable _ -> UsageError
    ProfileInvalid _ -> UsageError
    ProfileNotFound _ -> UsageError
    OriginHasNoProfile _ -> UsageError
    ProfileTableAbsent _ -> UsageError
