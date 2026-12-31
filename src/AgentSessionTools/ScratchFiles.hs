{- | Scratch files: the profile's scratch patterns ('ScratchPattern', a
shell glob over a file's own name, with its parser) and which of the
files a branch adds, or of a worktree's untracked and ignored files,
they name
('scratchFilesAmong', each found file a 'ScratchFile'). A scratch file
is a file a session writes for its own use (a draft of a commit
message, a patch, a review's diff), never meant for the branch. The glob is the @Glob@ library's
("System.FilePath.Glob", Glob 0.10.2:
<https://hackage.haskell.org/package/Glob-0.10.2/docs/System-FilePath-Glob.html>):
@*@, @?@ and @[...]@, compiled with 'compPosix' and its error recovery
off, so an unclosed @[@ is refused; @**@ reads as @*@; there is no
number range and no escape character (@\\@ matches itself, @[*]@ a
literal star). A @*@ or a @?@ takes a leading dot, as git's ignore
rules do (@gitignore(5)@: "An asterisk "*" matches anything except a
slash"), and the match is case-sensitive. Pure.
-}
module AgentSessionTools.ScratchFiles
    ( ScratchPattern
    , parseScratchPattern
    , renderScratchPattern
    , ScratchFile (..)
    , scratchFilesAmong
    ) where

import Data.Aeson (ToJSON (..))
import Data.List (find)
import Data.Text (Text)
import GHC.Generics (Generic)
import System.FilePath (takeFileName)
import System.FilePath.Glob (CompOptions (..), MatchOptions (..), compPosix, matchDefault, matchWith, tryCompileWith)

import Data.Text qualified as T
import System.FilePath.Glob qualified as Glob


-- | A scratch pattern: a shell glob over a file's own name, compiled
-- once as the profile is read; equal when the sources are.
data ScratchPattern = ScratchPattern
    { source :: Text
    -- ^ As written.
    , compiled :: Glob.Pattern
    -- ^ The compiled form the match runs.
    }


-- | Equal when the sources are, since every pattern is compiled with the
-- same options.
instance Eq ScratchPattern where
    first' == second = first'.source == second.source


-- | The source, as a constructor call.
instance Show ScratchPattern where
    show glob = "ScratchPattern " <> show glob.source


-- | The pattern as written, a string.
instance ToJSON ScratchPattern where
    toJSON glob = toJSON glob.source


-- | A scratch pattern from its source: not empty, holding no @/@ (it
-- matches a file's own name, so a path in it would never match), and
-- one Glob compiles under 'compPosix' with its error recovery off; the
-- error says which, in Glob's own words for the last. From @msg*.txt@
-- it is that pattern; @docs/msg.txt@ and @[@ are refused, the second as
-- @compile :: unclosed [] in pattern: [@.
parseScratchPattern :: Text -> Either Text ScratchPattern
parseScratchPattern source
    | T.null source = Left "give a pattern, not an empty one"
    | "/" `T.isInfixOf` source =
        Left $ "a scratch pattern matches a file's own name, so it holds no /: " <> source
    | otherwise = case tryCompileWith compPosix {errorRecovery = False} $ T.unpack source of
        Left why -> Left $ T.pack why <> ": " <> source
        Right compiled -> Right ScratchPattern {source, compiled}


-- | The pattern as written.
renderScratchPattern :: ScratchPattern -> Text
renderScratchPattern glob = glob.source


-- | A file a branch adds whose name a scratch pattern matches.
data ScratchFile = ScratchFile
    { path :: FilePath
    -- ^ Relative to the checkout root, as git names it.
    , matchedBy :: ScratchPattern
    -- ^ The first pattern, in the profile's order, that its name matches.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScratchFile


-- | Every path whose own name (its last part) a pattern matches, in the
-- paths' order, each with the first pattern that matches it. From the
-- patterns @msg*.txt@ and @*.txt@ over @src/a.hs@, @docs/msg2.txt@ and
-- @.x.txt@ it is @docs/msg2.txt@ by @msg*.txt@, then @.x.txt@ by
-- @*.txt@.
scratchFilesAmong :: [ScratchPattern] -> [FilePath] -> [ScratchFile]
scratchFilesAmong patterns paths =
    [ ScratchFile {path, matchedBy}
    | path <- paths
    , Just matchedBy <- [find (`matchesName` path) patterns]
    ]
  where
    matchesName glob path = matchWith matchDefault {matchDotsImplicitly = True} glob.compiled $ takeFileName path
