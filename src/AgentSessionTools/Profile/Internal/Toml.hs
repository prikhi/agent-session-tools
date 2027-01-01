{- | The profile file's decoder: every table and key of the TOML read
once into "AgentSessionTools.Profile.Types" with toml-parser's
@ParseTable@. A key the parser does not know, a missing required key or
a value that breaks its rule is an error naming the key. The
@ProfileFile@ newtype keeps the TOML instance off the domain types. The
key names of the tables a command requires ('watchKeys', 'checksKeys',
'gateKeys', 'transcriptKeys', 'censusKeys', 'mutateKeys', 'diagramKeys'), the
harness's ceiling on one foreground command ('harnessCeiling') and the
rule of a profile's bound ('parseBound') live here beside the reader of
the keys they rule.
-}
module AgentSessionTools.Profile.Internal.Toml
    ( parseProfile
    , watchKeys
    , gateKeys
    , checksKeys
    , transcriptKeys
    , censusKeys
    , mutateKeys
    , diagramKeys
    , harnessCeiling
    , parseBound
    ) where

import Control.Monad ((>=>))
import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Toml (Result (..), decode)
import Toml.Schema
    ( FromValue (..)
    , Matcher
    , ParseTable
    , Value' (..)
    , listOf
    , mapOf
    , optKeyOf
    , parseTableFromValue
    , reqKeyOf
    )

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Seconds (..), parseBranch, parseLogin, parseRepository)
import AgentSessionTools.Private (Term, isHeld, parseTerm)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile.Types
    ( AllowEntry (..)
    , CensusProfile (..)
    , ChecksProfile (..)
    , Definition (..)
    , DiagramProfile (..)
    , EvalProfile (..)
    , GateProfile (..)
    , ModelName (..)
    , ModelPrices (..)
    , MutateProfile (..)
    , Price
    , PrivateProfile (..)
    , Procedure (..)
    , ProcedureName (..)
    , Profile (..)
    , Puppeteer (..)
    , RepositoryProfile (..)
    , ScratchProfile (..)
    , TranscriptProfile (..)
    , WatchProfile (..)
    , defaultRenderer
    , parseGroupedPattern
    , parseInitDirective
    , parseLogDir
    , parseNotesRoot
    , parsePattern
    , parsePrice
    , parseProjectsDir
    , parseRecentRuns
    )
import AgentSessionTools.RulePaths (parseRulePath)
import AgentSessionTools.ScratchFiles (parseScratchPattern)
import AgentSessionTools.Text (showText)


-- | Read a file's text into a profile. A key the parser does not know is
-- an error, not a warning; every problem found is returned.
parseProfile :: Text -> Either (NonEmpty Text) Profile
parseProfile text = case decode text of
    Failure problems -> Left $ problemsOf problems
    Success [] (ProfileFile profile) -> Right profile
    Success warnings _ -> Left $ problemsOf warnings
  where
    problemsOf = fromMaybe (pure "the file does not parse") . NE.nonEmpty . map T.pack


-- | The file's decoder; the domain types stay free of TOML instances.
newtype ProfileFile = ProfileFile Profile


-- | The whole file as 'profileTable'.
instance FromValue ProfileFile where
    fromValue = parseTableFromValue $ ProfileFile <$> profileTable


-- | The file: @[repository]@ required, every other table optional.
profileTable :: ParseTable l Profile
profileTable = do
    repository <- reqKeyOf "repository" $ parseTableFromValue repositoryTable
    watch <- optKeyOf "watch" $ parseTableFromValue watchTable
    checks <- optKeyOf "checks" $ parseTableFromValue checksTable
    gate <- optKeyOf "gate" $ parseTableFromValue gateTable
    transcript <- optKeyOf "transcript" $ parseTableFromValue transcriptTable
    census <- optKeyOf "census" $ parseTableFromValue censusTable
    mutate <- optKeyOf "mutate" $ parseTableFromValue mutateTable
    eval <- optKeyOf "eval" $ parseTableFromValue evalTable
    diagram <- optKeyOf "diagram" $ parseTableFromValue diagramTable
    private <- optKeyOf "private" $ parseTableFromValue privateTable
    scratch <- optKeyOf "scratch" $ parseTableFromValue scratchTable
    pure Profile {repository, watch, checks, gate, transcript, census, mutate, eval, diagram, private, scratch}


-- | @[repository]@: @origin@ as @owner/name@, @default-base@ a branch
-- name, @rule-paths@ a list of rule paths ('parseRulePath') and
-- @definitions@ a list of inline tables, each a @files@ and a @pattern@
-- regex ('parsePattern'). With @rule-paths = ["docs/"]@ the one entry is
-- the directory @docs/@; @rule-paths = ["../x"]@ is refused, naming the
-- key.
repositoryTable :: ParseTable l RepositoryProfile
repositoryTable = do
    origin <- reqKeyOf "origin" $ validated "origin" parseRepository
    defaultBase <- optKeyOf "default-base" $ validated "default-base" parseBranch
    rulePaths <- optKeyOf "rule-paths" $ validatedList "rule-paths" parseRulePath
    definitions <- optKeyOf "definitions" $ listOf $ \_ -> parseTableFromValue definitionTable
    pure RepositoryProfile {origin, defaultBase, rulePaths, definitions}


-- | One @definitions@ entry: @files@ and @pattern@, both regexes.
definitionTable :: ParseTable l Definition
definitionTable = do
    filePattern <- reqKeyOf "files" $ validated "files" parsePattern
    linePattern <- reqKeyOf "pattern" $ validated "pattern" parsePattern
    pure Definition {filePattern, linePattern}


-- | The @poll-seconds@ key, which @[watch]@ and @[gate]@ both read.
pollSecondsKey :: Text
pollSecondsKey = "poll-seconds"


-- | The @bound-seconds@ key, which @[watch]@ and @[gate]@ both read.
boundSecondsKey :: Text
boundSecondsKey = "bound-seconds"


-- | @[watch]@: @bots@ a list of logins, the poll and the bound as
-- @[gate]@ takes them.
watchTable :: ParseTable l WatchProfile
watchTable = do
    bots <- reqKeyOf botsKey $ validatedList botsKey parseLogin
    pollSeconds <- reqKeyOf pollSecondsKey $ whole pollSecondsKey positiveSeconds
    boundSeconds <- reqKeyOf boundSecondsKey $ whole boundSecondsKey parseBound
    pure WatchProfile {bots, pollSeconds, boundSeconds}


-- | The @[watch]@ table's keys, in @profiles/example.toml@'s order: what
-- the table's parser reads, and what a missing table's error names.
watchKeys :: [Text]
watchKeys = [botsKey, pollSecondsKey, boundSecondsKey]


-- | @[watch]@'s @bots@.
botsKey :: Text
botsKey = "bots"


-- | @[checks]@: @recent-runs@ from 1 to 100, one page of runs.
checksTable :: ParseTable l ChecksProfile
checksTable = do
    recentRuns <- reqKeyOf recentRunsKey $ whole recentRunsKey parseRecentRuns
    setupSteps <- fromMaybe [] <$> optKeyOf setupStepsKey (validatedList setupStepsKey parsePattern)
    pure ChecksProfile {recentRuns, setupSteps}


-- | The @[checks]@ table's keys, in @profiles/example.toml@'s order: what
-- the table's parser reads, and what a missing table's error names.
checksKeys :: [Text]
checksKeys = [recentRunsKey, setupStepsKey]


-- | @[checks]@'s @recent-runs@.
recentRunsKey :: Text
recentRunsKey = "recent-runs"


-- | @[checks]@'s @setup-steps@.
setupStepsKey :: Text
setupStepsKey = "setup-steps"


-- | @[gate]@: @log-dir@ an absolute path.
gateTable :: ParseTable l GateProfile
gateTable = do
    logDir <- reqKeyOf logDirKey $ validated logDirKey parseLogDir
    pollSeconds <- reqKeyOf pollSecondsKey $ whole pollSecondsKey positiveSeconds
    boundSeconds <- reqKeyOf boundSecondsKey $ whole boundSecondsKey parseBound
    pure GateProfile {logDir, pollSeconds, boundSeconds}


-- | The @[gate]@ table's keys, in @profiles/example.toml@'s order: what
-- the table's parser reads, and what a missing table's error names.
gateKeys :: [Text]
gateKeys = [logDirKey, pollSecondsKey, boundSecondsKey]


-- | @[gate]@'s @log-dir@.
logDirKey :: Text
logDirKey = "log-dir"


-- | @[transcript]@: @projects-dir@ an absolute path, and its @prices@
-- table, one row per model.
transcriptTable :: ParseTable l TranscriptProfile
transcriptTable = do
    projectsDir <- reqKeyOf projectsDirKey $ validated projectsDirKey parseProjectsDir
    prices <- reqKeyOf pricesKey $ mapOf (\_ key -> pure $ ModelName key) (\_ -> parseTableFromValue pricesTable)
    pure TranscriptProfile {projectsDir, prices}


-- | The @[transcript]@ table's keys, in @profiles/example.toml@'s order:
-- what the table's parser reads, and what a missing table's error
-- names.
transcriptKeys :: [Text]
transcriptKeys = [projectsDirKey, pricesKey]


-- | @[transcript]@'s @projects-dir@.
projectsDirKey :: Text
projectsDirKey = "projects-dir"


-- | @[transcript]@'s @prices@, the @[transcript.prices]@ table.
pricesKey :: Text
pricesKey = "prices"


-- | One model's prices.
pricesTable :: ParseTable l ModelPrices
pricesTable = do
    input <- reqKeyOf "input" $ price "input"
    cacheWrite <- reqKeyOf "cache-write" $ price "cache-write"
    cacheRead <- reqKeyOf "cache-read" $ price "cache-read"
    output <- reqKeyOf "output" $ price "output"
    pure ModelPrices {input, cacheWrite, cacheRead, output}


-- | @[census]@: @notes-root@, required, an absolute path; @procedures@
-- (a table, one row per procedure) and @skip-dirs@ (a list of
-- regexes), both optional: no rows, no skipped names, when absent.
censusTable :: ParseTable l CensusProfile
censusTable = do
    notesRoot <- reqKeyOf notesRootKey $ validated notesRootKey parseNotesRoot
    procedures <-
        fromMaybe Map.empty
            <$> optKeyOf
                proceduresKey
                (mapOf (\_ key -> pure $ ProcedureName key) (\_ -> parseTableFromValue procedureTable))
    skipDirs <- fromMaybe [] <$> optKeyOf skipDirsKey (validatedList skipDirsKey parsePattern)
    pure CensusProfile {notesRoot, procedures, skipDirs}


-- | The @[census]@ table's keys, in @profiles/example.toml@'s order:
-- what the table's parser reads, and what a missing table's error
-- names.
censusKeys :: [Text]
censusKeys = [notesRootKey, proceduresKey, skipDirsKey]


-- | @[census]@'s @notes-root@.
notesRootKey :: Text
notesRootKey = "notes-root"


-- | @[census]@'s @procedures@, the @[census.procedures]@ table.
proceduresKey :: Text
proceduresKey = "procedures"


-- | @[census]@'s @skip-dirs@.
skipDirsKey :: Text
skipDirsKey = "skip-dirs"


-- | One procedure row.
procedureTable :: ParseTable l Procedure
procedureTable = do
    commandPattern <- reqKeyOf "pattern" $ validated "pattern" parsePattern
    logic <- reqKeyOf "logic" $ validated "logic" path
    pure Procedure {commandPattern, logic}


-- | @[mutate]@: @suite@ an argv, and @failed-test@ a regex whose first
-- group is a failed test's name ('parseGroupedPattern', which refuses a
-- regex with no group). With @suite = ["cabal", "test"]@ and
-- @failed-test = '^ +(.*): +FAIL'@ the table parses to that argv and
-- that pattern; @suite = []@ and @failed-test = 'FAIL'@ are refused,
-- naming the key.
mutateTable :: ParseTable l MutateProfile
mutateTable = do
    suite <- reqKeyOf suiteKey $ argv suiteKey
    failedTest <- reqKeyOf failedTestKey $ validated failedTestKey parseGroupedPattern
    pure MutateProfile {suite, failedTest}


-- | The @[mutate]@ table's keys, in @profiles/example.toml@'s order:
-- what the table's parser reads, and what a missing table's error
-- names.
mutateKeys :: [Text]
mutateKeys = [suiteKey, failedTestKey]


-- | @[mutate]@'s @suite@.
suiteKey :: Text
suiteKey = "suite"


-- | @[mutate]@'s @failed-test@.
failedTestKey :: Text
failedTestKey = "failed-test"


-- | @[eval]@.
evalTable :: ParseTable l EvalProfile
evalTable = do
    marker <- reqKeyOf "marker" $ validated "marker" nonEmpty
    wait <- reqKeyOf "wait" $ argv "wait"
    firstPath <- reqKeyOf "first-path" $ validated "first-path" nonEmpty
    pure EvalProfile {marker, wait, firstPath}


-- | @[diagram]@ and its inline @puppeteer@ table: @renderer@ an argv,
-- optional, 'defaultRenderer' when absent; @init@, Mermaid's init
-- directive, and @puppeteer@ required.
diagramTable :: ParseTable l DiagramProfile
diagramTable = do
    renderer <- fromMaybe defaultRenderer <$> optKeyOf "renderer" (argv "renderer")
    initLine <- reqKeyOf "init" $ validated "init" parseInitDirective
    puppeteer <- reqKeyOf "puppeteer" $ parseTableFromValue puppeteerTable
    pure DiagramProfile {renderer, initLine, puppeteer}


-- | The @[diagram]@ table's keys, in @profiles/example.toml@'s order:
-- what the table's parser reads, and what a missing table's error names.
diagramKeys :: [Text]
diagramKeys = ["renderer", "init", "puppeteer"]


-- | The @puppeteer@ table.
puppeteerTable :: ParseTable l Puppeteer
puppeteerTable = do
    headless <- reqKeyOf "headless" $ validated "headless" nonEmpty
    args <- reqKeyOf "args" $ validatedList "args" nonEmpty
    pure Puppeteer {headless, args}


-- | @[private]@: @terms@, then the @[[private.allow]]@ tables, none when
-- the @allow@ key is absent.
privateTable :: ParseTable l PrivateProfile
privateTable = do
    terms <- reqKeyOf "terms" $ validatedList "terms" parseTerm
    allow <- optKeyOf "allow" $ listOf $ \_ -> parseTableFromValue $ allowTable terms
    pure PrivateProfile {terms, allow = fromMaybe [] allow}


-- | One @[[private.allow]]@ table: @term@ one of @[private]@'s @terms@,
-- as spelled there, and never a spelling that matches the same lines as
-- a term built into the tool (any letter case, the same word end;
-- 'isHeld'); @paths@ one path or more, none empty, each taken as
-- written: nothing here asks git whether it is a tracked file. The scan
-- asks git when it runs (@allowPathsNotFiles@ in
-- "AgentSessionTools.Scan.Internal.Allow"), matching a path exactly, as
-- @git ls-files -z@ lists it from the checkout root; a path git does
-- not track as a regular or executable file or as a symbolic link (a
-- submodule's path, say) passes here and stops the scan with exit 2.
-- With @terms = ["me\@example.org"]@, @term = "me\@example.org"@ and
-- @paths = ["a.cabal"]@ parse to that term allowed at @a.cabal@;
-- @term = "ME\@example.org"@ is refused: it is not spelled as listed.
allowTable :: [Term] -> ParseTable l AllowEntry
allowTable terms = do
    term <- reqKeyOf "term" $ validated "term" allowableTerm
    paths <- reqKeyOf "paths" $ validatedList "paths" path >=> (refusing "paths" . atLeastOne)
    pure AllowEntry {term, paths}
  where
    allowableTerm spelling = parseTerm spelling >>= listedNotHeld spelling
    listedNotHeld spelling term
        | isHeld term = Left $ "a term built into the tool is never allowed: " <> spelling
        | term `elem` terms = Right term
        | otherwise = Left $ "not one of [private] terms as spelled there: " <> spelling
    atLeastOne = maybe (Left "give one path or more, not an empty list") Right . NE.nonEmpty


-- | @[scratch]@: @patterns@, a list of scratch patterns, each a shell
-- glob over a file's own name ('parseScratchPattern'); an empty list is
-- allowed. With @patterns = ["msg*.txt"]@ the one pattern is
-- @msg*.txt@; @patterns = ["docs/msg.txt"]@ is refused, naming the key.
scratchTable :: ParseTable l ScratchProfile
scratchTable = ScratchProfile <$> reqKeyOf "patterns" (validatedList "patterns" parseScratchPattern)


-- | A text value through a validating parser; the error names the key.
validated :: Text -> (Text -> Either Text a) -> Value' l -> Matcher l a
validated key parse value = fromValue value >>= refusing key . parse


-- | A list of text values, each through the parser.
validatedList :: Text -> (Text -> Either Text a) -> Value' l -> Matcher l [a]
validatedList key parse value = fromValue value >>= refusing key . traverse parse


-- | A whole number through a validating parser.
whole :: Text -> (Integer -> Either Text a) -> Value' l -> Matcher l a
whole key parse value = fromValue value >>= refusing key . parse


-- | A price: a whole number or a decimal, zero or more.
price :: Text -> Value' l -> Matcher l Price
price key = \case
    Integer' _ number -> refusing key $ parsePrice $ fromInteger number
    Double' _ number -> refusing key $ parsePrice number
    _ -> fail $ T.unpack key <> ": give a number"


-- | A program as an argv: a non-empty list of strings, the first the
-- program.
argv :: Text -> Value' l -> Matcher l Argv
argv key value =
    fromValue value >>= \case
        [] -> fail $ T.unpack key <> ": give the program and its arguments, not an empty list"
        program : arguments -> pure Argv {program = T.unpack program, arguments}


-- | Fail the match with the key named.
refusing :: Text -> Either Text a -> Matcher l a
refusing key = either (fail . T.unpack . ((key <> ": ") <>)) pure


-- | A value that is not empty.
nonEmpty :: Text -> Either Text Text
nonEmpty raw
    | T.null raw = Left "give a value, not an empty one"
    | otherwise = Right raw


-- | A path as written, checked non-empty; @~@ is not expanded, since
-- the tool expands it nowhere.
path :: Text -> Either Text FilePath
path = fmap T.unpack . nonEmpty


-- | A whole number above zero.
positive :: Integer -> Either Text Int
positive number
    | number < 1 || number > fromIntegral (maxBound :: Int) =
        Left $ "give a whole number above 0, not " <> showText number
    | otherwise = Right $ fromInteger number


-- | Seconds above zero.
positiveSeconds :: Integer -> Either Text Seconds
positiveSeconds = fmap Seconds . positive


-- | The harness's ceiling on one foreground command: its Bash tool
-- documents its @timeout@ parameter as at most 600000 ms. A profile's
-- bound sits under it, and so does a @--bound@ given to a foreground
-- call, so a waiting command can return before the harness stops it (a
-- read still running at the bound runs past it); a @--bound@ at or over
-- it is for a background command.
harnessCeiling :: Seconds
harnessCeiling = Seconds 600


-- | A profile's bound: seconds above zero, under 'harnessCeiling'; the
-- rule for the profile's @bound-seconds@ keys, the bound of a call that
-- gives no @--bound@, which runs as a foreground command (a call's
-- @--bound SECS@ has its own rule, @parseBoundFlag@ in
-- "AgentSessionTools.Cli.Internal.Spec").
parseBound :: Integer -> Either Text Seconds
parseBound number = do
    seconds <- positive number
    if seconds >= harnessCeiling.unSeconds
        then
            Left $
                "a bound sits under the harness's "
                    <> showText harnessCeiling.unSeconds
                    <> " s ceiling, not at "
                    <> showText seconds
        else Right $ Seconds seconds
