{- | Rule paths: the profile's @[repository] rule-paths@ entries
('RulePath', a path from the checkout root or a directory and every path
under it, with its parser) and which of a list of changed paths they
name ('ruleFilesAmong'). A rule file is a file of the project's rules
(an agents' page, a decision record, an architecture page) whose change
on the base an update shows before it merges. The parse is a check by
hand over the text, split on each @/@: no library models a relative
path prefix with these refusals (@filepath@'s @isRelative@ and
@normalise@ were read, and @normalise@ turns @a\/\/b@ into @a\/b@ where
the profile refuses it), and @splitDirectories@ drops an empty
component too (filepath 1.5.5.0's haddock: @splitDirectories
\"\/test\/\/\/file\" == [\"\/\",\"test\",\"file\"]@). Pure.
-}
module AgentSessionTools.RulePaths
    ( RulePath
    , parseRulePath
    , renderRulePath
    , ruleFilesAmong
    ) where

import Data.List (isPrefixOf)
import Data.Maybe (fromMaybe)
import Data.Text (Text)

import Data.Text qualified as T


-- | One rule-paths entry: a directory, naming every path under it, or
-- one path.
data RulePath
    = -- | An entry ending in @/@: every path under the directory, as
      -- written with its closing slash.
      RuleDirectory FilePath
    | -- | Any other entry: that one path.
      RuleFile FilePath
    deriving stock (Eq, Show)


-- | An entry from its text: not empty, relative (no leading @/@), and no
-- empty, @.@ or @..@ component, the one closing @/@ of a directory
-- aside; the error says which rule it breaks. From @docs/agents/@ it is
-- that directory; from @AGENTS.md@ that file; @./x@, @a\/\/b@, @a\/.\/b@,
-- @..\/x@ and @\/abs@ are refused.
parseRulePath :: Text -> Either Text RulePath
parseRulePath raw
    | T.null raw = Left "give a path, not an empty one"
    | "/" `T.isPrefixOf` raw = Left $ "a rule path is relative to the checkout root, with no leading /: " <> raw
    | any badComponent components =
        Left $ "a rule path has no empty, . or .. component: " <> raw
    | "/" `T.isSuffixOf` raw = Right $ RuleDirectory $ T.unpack raw
    | otherwise = Right $ RuleFile $ T.unpack raw
  where
    -- The components between the slashes, the one closing slash of a
    -- directory dropped first, so that slash is no empty component.
    components = T.splitOn "/" $ fromMaybe raw $ T.stripSuffix "/" raw
    badComponent component = component `elem` ["", ".", ".."]


-- | The entry as written. From the directory @docs/agents/@ it is
-- @docs/agents/@.
renderRulePath :: RulePath -> Text
renderRulePath = \case
    RuleDirectory directory -> T.pack directory
    RuleFile path -> T.pack path


-- | The paths an entry names, in the paths' order: a directory entry
-- names every path that begins with it, a file entry the path equal to
-- it. From the entries @docs/agents/@ and @AGENTS.md@ over @AGENTS.md@,
-- @docs/agents/cli.md@, @docs/agentsx@ and @src/a.hs@ it is the first
-- two.
ruleFilesAmong :: [RulePath] -> [FilePath] -> [FilePath]
ruleFilesAmong entries = filter (\path -> any (`names` path) entries)
  where
    names entry path = case entry of
        RuleDirectory directory -> directory `isPrefixOf` path
        RuleFile file -> file == path
