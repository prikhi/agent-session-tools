{- | What @census commands@ decides over the sessions' commands: the
credential filter, the table over the kept commands and the samples'
rule. The filter: which commands look like a credential and are dropped
before analysis ('looksLikeCredential', over the command's text alone,
in any letter case, through the seven 'credentialTerms'), the rest
kept with their session ('keptCommands'). The table ('tabulate'): one
'ProcedureRow' per table row with its distinct sessions, its commands
and its samples, ranked by sessions, then commands, then name, and the
commands no row matched. The samples ('samplesOf'): 'sampleCount' of a
row's matched commands, whole, one per session, ordered by 'SampleKey'
(first by a match starting within the first 'nearStart' characters,
then by the session's own jsonl over a subagent's, then by the
shorter). Pure.
-}
module AgentSessionTools.Census.Internal.Commands
    ( CommandWithSession (..)
    , looksLikeCredential
    , credentialTerms
    , keptCommands
    , Tabulated (..)
    , tabulate
    , SampleKey (..)
    , samplesOf
    , sampleCount
    , nearStart
    ) where

import Data.List (sortBy, sortOn)
import Data.Ord (Down (..), comparing)
import Data.Text (Text)

import Data.Set qualified as Set
import Data.Text qualified as T

import AgentSessionTools.Census.Internal.Classify (matchingRows)
import AgentSessionTools.Census.Internal.Table (TableRow (..), rowClass, rowCover)
import AgentSessionTools.Census.Types (ProcedureRow (..))
import AgentSessionTools.Private (Term, parseTerm, within)
import AgentSessionTools.Profile (Pattern, patternMatchStart)
import AgentSessionTools.Transcript.Types (BashCommand (..), CommandSource (..), SessionCommands (..), SessionId)


-- | A command with the session it was typed in.
data CommandWithSession = CommandWithSession
    { session :: SessionId
    -- ^ The top-level session's id.
    , command :: BashCommand
    -- ^ The command and which file holds it.
    }
    deriving stock (Eq, Show)


-- | Whether a command looks like it carries a credential: its text
-- holds one of 'credentialTerms' anywhere, in any letter case. A
-- heuristic over seven words with no vetted reference behind it: a
-- credential with none of the words beside it (a token inside a URL)
-- is kept, not dropped. From @GH_TOKEN=x gh pr view 7@ it is 'True';
-- from @git status@, 'False'.
looksLikeCredential :: Text -> Bool
looksLikeCredential text = any (`within` text) credentialTerms


-- | The seven words that make a command credential-looking: @token@,
-- @secret@, @password@, @authorization@, @apikey@, @api_key@ and
-- @api-key@, each matched by 'within' ("AgentSessionTools.Private",
-- the private-term scan's matcher: anywhere in the text, in any letter
-- case; @tokens@ holds @token@).
credentialTerms :: [Term]
credentialTerms = map term ["token", "secret", "password", "authorization", "apikey", "api_key", "api-key"]
  where
    term spelling = either (error . T.unpack . ("a credential term does not parse: " <>)) id $ parseTerm spelling


-- | Every session's commands with their session, in order, the
-- credential-looking ones dropped, and how many were dropped. From one
-- session of @git status@ and @GH_TOKEN=x gh api user@, the one kept
-- command and 1.
keptCommands :: [SessionCommands] -> ([CommandWithSession], Int)
keptCommands sessions = (kept, length every - length kept)
  where
    every =
        [ CommandWithSession {session = sessionCommands.session, command}
        | sessionCommands <- sessions
        , command <- sessionCommands.commands
        ]
    kept = [withSession | withSession <- every, not $ looksLikeCredential withSession.command.text]


-- | The table's rows over the kept commands, and the commands no row
-- matched.
data Tabulated = Tabulated
    { rows :: [ProcedureRow]
    -- ^ One per table row, ranked.
    , unmatched :: Int
    -- ^ The kept commands no row matched.
    }
    deriving stock (Eq, Show)


-- | The table over the kept commands: every command matched against
-- every row once ('matchingRows', a command counting for every row
-- whose pattern matches it); per row, the distinct sessions among its
-- matches, the matches and the samples ('samplesOf'); the rows ranked
-- by sessions, then commands, both most first, then by name; and the
-- commands no row matched counted. From the rows @git-read@ and
-- @git-push@ over one session's @git status@ and @git status && git
-- push@, @git-read@ ranks first with 1 session and 2 commands,
-- @git-push@ with 1 and 1, and nothing is unmatched.
tabulate :: [TableRow] -> [CommandWithSession] -> Tabulated
tabulate table kept =
    Tabulated
        { rows = sortBy ranking $ map rowOf table
        , unmatched = length $ filter (null . snd) matched
        }
  where
    matched = [(withSession, matchingRows table withSession.command.text) | withSession <- kept]
    rowOf row =
        let hits =
                [ withSession
                | (withSession, matchedRows) <- matched
                , any (\matchedRow -> matchedRow.procedure == row.procedure) matchedRows
                ]
         in ProcedureRow
                { procedure = row.procedure
                , procedureClass = rowClass row.source
                , coveredBy = rowCover row.source
                , sessions = Set.size $ Set.fromList $ map (.session) hits
                , commands = length hits
                , samples = samplesOf row.rowPattern hits
                }
    ranking first second =
        comparing (Down . (.sessions)) first second
            <> comparing (Down . (.commands)) first second
            <> comparing (.procedure) first second


-- | What orders a row's matched commands for the samples; the fields in
-- the order they decide, so the derived 'Ord' is the rule: a match
-- starting near the command's start first ('startsLate' false), then
-- the session's own jsonl before a subagent's ('fromSubagent' false),
-- then the shorter command.
data SampleKey = SampleKey
    { startsLate :: Bool
    -- ^ Whether the row's pattern first matches at or past 'nearStart'
    -- characters into the command; a command it matches nowhere counts
    -- as late.
    , fromSubagent :: Bool
    -- ^ Whether a subagent's jsonl holds the command.
    , characters :: Int
    -- ^ The command's length in characters.
    }
    deriving stock (Eq, Ord, Show)


-- | A row's samples: its matched commands ordered by 'SampleKey', the
-- file's order among equals, one per session, the first 'sampleCount'
-- kept, each whole. From two matches of one session, both near the
-- start and from the jsonl, the shorter alone.
samplesOf :: Pattern -> [CommandWithSession] -> [Text]
samplesOf rowPattern matched = take sampleCount $ onePerSession Set.empty $ sortOn key matched
  where
    key withSession =
        SampleKey
            { startsLate = maybe True (>= nearStart) $ patternMatchStart rowPattern withSession.command.text
            , fromSubagent = withSession.command.source == FromSubagentJsonl
            , characters = T.length withSession.command.text
            }
    onePerSession seen = \case
        [] -> []
        withSession : rest
            | withSession.session `Set.member` seen -> onePerSession seen rest
            | otherwise ->
                withSession.command.text : onePerSession (Set.insert withSession.session seen) rest


-- | How many samples a row keeps: 2.
sampleCount :: Int
sampleCount = 2


-- | A match starting before this many characters into the command is
-- near its start: 80.
nearStart :: Int
nearStart = 80
