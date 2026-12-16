{- | The profile file's decoder: every table and key of the TOML read
once into "AgentSessionTools.Profile.Types" with toml-parser's
@ParseTable@. A key the parser does not know, a missing required key or
a value that breaks its rule is an error naming the key. The
@ProfileFile@ newtype keeps the TOML instance off the domain types.
-}
module AgentSessionTools.Profile.Internal.Toml
    ( parseProfile
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Toml (Result (..), decode)
import Toml.Schema
    ( FromValue (..)
    , Matcher
    , ParseTable
    , Value' (..)
    , mapOf
    , optKeyOf
    , parseTableFromValue
    , reqKeyOf
    )

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Branch (..), Login (..), Seconds (..), parseRepoRef)
import AgentSessionTools.Private (mkTerm)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile.Types
    ( CensusProfile (..)
    , ChecksProfile (..)
    , DiagramProfile (..)
    , EvalProfile (..)
    , GateProfile (..)
    , ModelName (..)
    , ModelPrices (..)
    , Price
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
    )


-- | Read a file's text into a profile. A key the parser does not know is
-- an error, not a warning; every problem found is returned.
parseProfile :: Text -> Either [Text] Profile
parseProfile text = case decode text of
    Failure problems -> Left $ map T.pack problems
    Success [] (ProfileFile profile) -> Right profile
    Success warnings _ -> Left $ map T.pack warnings


-- | The file's decoder; the domain types stay free of TOML instances.
newtype ProfileFile = ProfileFile Profile


instance FromValue ProfileFile where
    fromValue = parseTableFromValue $ ProfileFile <$> profileTable


-- | The file: @[repo]@ required, every other table optional.
profileTable :: ParseTable l Profile
profileTable = do
    repo <- reqKeyOf "repo" $ parseTableFromValue repoTable
    watch <- optKeyOf "watch" $ parseTableFromValue watchTable
    checks <- optKeyOf "checks" $ parseTableFromValue checksTable
    gate <- optKeyOf "gate" $ parseTableFromValue gateTable
    transcript <- optKeyOf "transcript" $ parseTableFromValue transcriptTable
    census <- optKeyOf "census" $ parseTableFromValue censusTable
    eval <- optKeyOf "eval" $ parseTableFromValue evalTable
    diagram <- optKeyOf "diagram" $ parseTableFromValue diagramTable
    private <- optKeyOf "private" $ parseTableFromValue privateTable
    pure Profile {repo, watch, checks, gate, transcript, census, eval, diagram, private}


-- | @[repo]@: @origin@ as @owner/name@, @default-base@ a branch name.
repoTable :: ParseTable l RepoProfile
repoTable = do
    origin <- reqKeyOf "origin" $ validated "origin" parseRepoRef
    defaultBase <- optKeyOf "default-base" $ validated "default-base" branch
    pure RepoProfile {origin, defaultBase}


-- | @[watch]@.
watchTable :: ParseTable l WatchProfile
watchTable = do
    bots <- reqKeyOf "bots" $ validatedList "bots" login
    pollSeconds <- reqKeyOf "poll-seconds" $ whole "poll-seconds" positiveSeconds
    boundSeconds <- reqKeyOf "bound-seconds" $ whole "bound-seconds" bound
    pure WatchProfile {bots, pollSeconds, boundSeconds}


-- | @[checks]@.
checksTable :: ParseTable l ChecksProfile
checksTable = do
    recentRuns <- reqKeyOf "recent-runs" $ whole "recent-runs" positive
    setupSteps <- fromMaybe [] <$> optKeyOf "setup-steps" (validatedList "setup-steps" mkPattern)
    pure ChecksProfile {recentRuns, setupSteps}


-- | @[gate]@.
gateTable :: ParseTable l GateProfile
gateTable = do
    logDir <- reqKeyOf "log-dir" $ validated "log-dir" path
    pollSeconds <- reqKeyOf "poll-seconds" $ whole "poll-seconds" positiveSeconds
    boundSeconds <- reqKeyOf "bound-seconds" $ whole "bound-seconds" bound
    pure GateProfile {logDir, pollSeconds, boundSeconds}


-- | @[transcript]@ and its @prices@ table, one row per model.
transcriptTable :: ParseTable l TranscriptProfile
transcriptTable = do
    projectsDir <- reqKeyOf "projects-dir" $ validated "projects-dir" path
    prices <- reqKeyOf "prices" $ mapOf (\_ key -> pure $ ModelName key) (\_ -> parseTableFromValue pricesTable)
    pure TranscriptProfile {projectsDir, prices}


-- | One model's prices.
pricesTable :: ParseTable l ModelPrices
pricesTable = do
    input <- reqKeyOf "input" $ price "input"
    cacheWrite <- reqKeyOf "cache-write" $ price "cache-write"
    cacheRead <- reqKeyOf "cache-read" $ price "cache-read"
    output <- reqKeyOf "output" $ price "output"
    pure ModelPrices {input, cacheWrite, cacheRead, output}


-- | @[census]@ and its @procedures@ table, one row per procedure.
censusTable :: ParseTable l CensusProfile
censusTable = do
    notesRoot <- reqKeyOf "notes-root" $ validated "notes-root" path
    procedures <-
        reqKeyOf "procedures" $ mapOf (\_ key -> pure $ ProcedureName key) (\_ -> parseTableFromValue procedureTable)
    pure CensusProfile {notesRoot, procedures}


-- | One procedure row.
procedureTable :: ParseTable l Procedure
procedureTable = do
    regex <- reqKeyOf "pattern" $ validated "pattern" mkPattern
    logic <- reqKeyOf "logic" $ validated "logic" path
    pure Procedure {regex, logic}


-- | @[eval]@.
evalTable :: ParseTable l EvalProfile
evalTable = do
    marker <- reqKeyOf "marker" $ validated "marker" nonEmpty
    wait <- reqKeyOf "wait" $ argv "wait"
    firstPath <- reqKeyOf "first-path" $ validated "first-path" nonEmpty
    pure EvalProfile {marker, wait, firstPath}


-- | @[diagram]@ and its inline @puppeteer@ table.
diagramTable :: ParseTable l DiagramProfile
diagramTable = do
    renderer <- reqKeyOf "renderer" $ argv "renderer"
    initLine <- reqKeyOf "init" $ validated "init" nonEmpty
    puppeteer <- reqKeyOf "puppeteer" $ parseTableFromValue puppeteerTable
    pure DiagramProfile {renderer, initLine, puppeteer}


-- | The @puppeteer@ table.
puppeteerTable :: ParseTable l Puppeteer
puppeteerTable = do
    headless <- reqKeyOf "headless" $ validated "headless" nonEmpty
    args <- reqKeyOf "args" $ validatedList "args" nonEmpty
    pure Puppeteer {headless, args}


-- | @[private]@.
privateTable :: ParseTable l PrivateProfile
privateTable = PrivateProfile <$> reqKeyOf "terms" (validatedList "terms" mkTerm)


-- | A text value through a validating constructor; the error names the
-- key.
validated :: Text -> (Text -> Either Text a) -> Value' l -> Matcher l a
validated key mk v = fromValue v >>= refusing key . mk


-- | A list of text values, each through the constructor.
validatedList :: Text -> (Text -> Either Text a) -> Value' l -> Matcher l [a]
validatedList key mk v = fromValue v >>= refusing key . traverse mk


-- | A whole number through a validating constructor.
whole :: Text -> (Integer -> Either Text a) -> Value' l -> Matcher l a
whole key mk v = fromValue v >>= refusing key . mk


-- | A price: a whole number or a decimal, zero or more.
price :: Text -> Value' l -> Matcher l Price
price key = \case
    Integer' _ n -> refusing key $ mkPrice $ fromInteger n
    Double' _ d -> refusing key $ mkPrice d
    _ -> fail $ T.unpack key <> ": give a number"


-- | A program as an argv: a non-empty list of strings, the first the
-- program.
argv :: Text -> Value' l -> Matcher l Argv
argv key v =
    fromValue v >>= \case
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


-- | A path as written; expansion of @~@ is its reader's.
path :: Text -> Either Text FilePath
path = fmap T.unpack . nonEmpty


-- | A branch name: not empty, no space.
branch :: Text -> Either Text Branch
branch raw
    | T.null raw || T.any (== ' ') raw = Left $ "not a branch name: " <> raw
    | otherwise = Right $ Branch raw


-- | A login: not empty, no space; bots keep their @[bot]@ suffix.
login :: Text -> Either Text Login
login raw
    | T.null raw || T.any (== ' ') raw = Left $ "not a login: " <> raw
    | otherwise = Right $ Login raw


-- | A whole number above zero.
positive :: Integer -> Either Text Int
positive n
    | n < 1 || n > fromIntegral (maxBound :: Int) = Left $ "give a whole number above 0, not " <> T.pack (show n)
    | otherwise = Right $ fromInteger n


-- | Seconds above zero.
positiveSeconds :: Integer -> Either Text Seconds
positiveSeconds = fmap Seconds . positive


-- | A wait's bound: seconds above zero, under the harness's 600 s
-- ceiling on one foreground command.
bound :: Integer -> Either Text Seconds
bound n = do
    seconds <- positive n
    if seconds >= 600
        then Left $ "a bound sits under the harness's 600 s ceiling, not at " <> T.pack (show seconds)
        else Right $ Seconds seconds
