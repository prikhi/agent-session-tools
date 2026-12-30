{- | The @pr finish@ ticks: one 'IssueTicks' per issue a @Ticks:@ line
names, each 'Tick' as read with its 'TickState', the line once ticked
('tickedLine'), what became of the issue's body ('TicksWrite'), and an
issue a body names after @Part of@ that no @Ticks:@ line names
('UnnamedIssue'). Re-exported by "AgentSessionTools.Pull.Finish.Types";
the parse and the match are "AgentSessionTools.Pull.Internal.Ticks"'s.
-}
module AgentSessionTools.Pull.Finish.Tick
    ( IssueTicks (..)
    , TicksWrite (..)
    , Tick (..)
    , TickState (..)
    , tickedLine
    , UnnamedIssue (..)
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Issue (IssueNumber)
import AgentSessionTools.GitHub.Types (PullNumber, numberText)
import AgentSessionTools.GitHub.Write (WriteRequest)


-- | One issue's ticks and its write.
data IssueTicks = IssueTicks
    { issue :: IssueNumber
    -- ^ The issue.
    , ticks :: [Tick]
    -- ^ Its ticks, by line number.
    , write :: TicksWrite
    -- ^ What became of its body.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON IssueTicks


-- | What became of an issue's body.
data TicksWrite
    = -- | Replaced once with every tick, and read back holding each.
      TicksReplaced
    | -- | Every tick present already: nothing sent.
      TicksUnchanged
    | -- | Under @--dry-run@: the request not sent.
      TicksNotSent WriteRequest
    deriving stock (Eq, Show, Generic)


instance ToJSON TicksWrite


-- | One tick, as read: the issue, the box's line, and its state.
data Tick = Tick
    { issue :: IssueNumber
    -- ^ The issue whose body holds the box.
    , pull :: PullNumber
    -- ^ The pull request that finished it.
    , lineNumber :: Int
    -- ^ The box's line in the body, from 1.
    , line :: Text
    -- ^ The box's line as read, a carriage return ending it kept.
    , state :: TickState
    -- ^ To tick, or ticked already by this pull request.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Tick


-- | Whether a tick changes its box.
data TickState
    = -- | The box is open: it is ticked.
      ToTick
    | -- | The box is ticked and its line ends with this pull request's
      -- number: an unchanged tick.
      TickPresent
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON TickState


-- | The box's line once ticked: for 'ToTick', its first @[ ]@ (the box,
-- the first after the list marker) turned to @[x]@ and @ (#\<pr\>)@ put
-- at the line's end, before a carriage return ending it, every other
-- character kept; for 'TickPresent', the line as read. From @- [ ] Ship
-- it\r@ and pull request 7 it is @- [x] Ship it (#7)\r@.
tickedLine :: Tick -> Text
tickedLine tick = case tick.state of
    TickPresent -> tick.line
    ToTick ->
        let (before, from) = T.breakOn "[ ]" tick.line
            rest = T.drop 3 from
            (text, ending) = maybe (rest, "") (,"\r") $ T.stripSuffix "\r" rest
         in before <> "[x]" <> text <> " (#" <> numberText tick.pull <> ")" <> ending


-- | An issue a body names after @Part of@ that no @Ticks:@ line of that
-- body names.
data UnnamedIssue = UnnamedIssue
    { pull :: PullNumber
    -- ^ The pull request whose body names it.
    , issue :: IssueNumber
    -- ^ The issue.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON UnnamedIssue
