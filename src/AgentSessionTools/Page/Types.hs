{- | The @page@ types: a command's word as @page COMMAND@ takes it
('CommandWord', with its parse 'parseCommandWord'); a command of the
program's listing ('ListedCommand'), its word and what it runs
('CommandKind'); the @docs/use/@ pages the tool ships ('UsePage', with
each one's file 'usePageFile'); the report ('PageReport') with its exit
function 'pageExit' beside it; why @page@ refused ('PageRefusal', its
word and its 'NoPageReason', which 'noPageReason' gives a listed word by
its kind) with 'pageRefusalExit'; and why it stopped after the table
named the page ('PageError') with 'pageErrorExit'.
-}
module AgentSessionTools.Page.Types
    ( CommandWord (..)
    , parseCommandWord
    , ListedCommand (..)
    , CommandKind (..)
    , UsePage (..)
    , usePageFile
    , PageReport (..)
    , pageExit
    , PageRefusal (..)
    , NoPageReason (..)
    , noPageReason
    , pageRefusalExit
    , PageError (..)
    , pageErrorExit
    ) where

import Data.Aeson (ToJSON (..))
import Data.Char (isAsciiLower, isDigit)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure)


-- | A command's word as the program's help lists it (@watch@, @checks@):
-- lower-case letters, digits and dashes, not empty.
newtype CommandWord = CommandWord {unCommandWord :: Text}
    deriving stock (Eq, Show)


instance ToJSON CommandWord where
    toJSON = toJSON . (.unCommandWord)


-- | A command's word from the text given, refused in words naming
-- @COMMAND@ when it is empty or holds a character a command's word never
-- holds. From @checks@ it is the word; from @checks status@, a refusal.
parseCommandWord :: Text -> Either Text CommandWord
parseCommandWord text
    | T.null text = Left "give COMMAND, a command's word as the program's help lists it"
    | T.all wordCharacter text = Right $ CommandWord text
    | otherwise = Left $ "COMMAND is one command's word (lower-case letters, digits and dashes), not " <> text
  where
    wordCharacter character = isAsciiLower character || isDigit character || character == '-'


-- | A command of the program's listing: its word, and whether it runs one
-- command or names a group of them.
data ListedCommand = ListedCommand
    { word :: CommandWord
    -- ^ The command's word, as the program's help lists it.
    , kind :: CommandKind
    -- ^ What the word runs: one command, or a group of commands.
    }
    deriving stock (Eq, Show)


-- | What a word of the program's listing runs.
data CommandKind
    = -- | One command, whose help holds its contract.
      SingleCommand
    | -- | A group of commands, whose help lists its commands, each with its
      -- own help.
      CommandGroup
    deriving stock (Eq, Show, Bounded, Enum)


-- | A page under @docs/use/@ that the tool ships with its binary, one
-- constructor per file.
data UsePage
    = -- | @docs/use/gate-and-ps.md@: the gate commands and @ps@.
      GateAndPsPage
    | -- | @docs/use/threads-checks-and-watch.md@: @threads@, the @checks@
      -- commands and @watch@.
      ThreadsChecksAndWatchPage
    | -- | @docs/use/scan.md@: the way out of a missing merge base.
      ScanPage
    deriving stock (Eq, Show, Bounded, Enum)


-- | A page as its JSON form names it: its file, as 'usePageFile' spells it.
instance ToJSON UsePage where
    toJSON = toJSON . usePageFile


-- | A page's file, relative to the package's root, which is also where
-- the tool's data directory holds it. From 'ScanPage' it is
-- @docs/use/scan.md@.
usePageFile :: UsePage -> FilePath
usePageFile = \case
    GateAndPsPage -> "docs/use/gate-and-ps.md"
    ThreadsChecksAndWatchPage -> "docs/use/threads-checks-and-watch.md"
    ScanPage -> "docs/use/scan.md"


-- | The @page@ report: the command's word as given, its page, and the
-- page's text as the file holds it.
data PageReport = PageReport
    { command :: CommandWord
    -- ^ The command's word, as given.
    , page :: UsePage
    -- ^ The page the command's word names.
    , text :: Text
    -- ^ The page's text, as the shipped file holds it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PageReport


-- | A report is done, whatever it holds: a printed page has no failing
-- state.
pageExit :: PageReport -> Exit
pageExit _ = Done


-- | Why @page@ refused before any read: the command's word, as given, and
-- why it names no page.
data PageRefusal = PageRefusal
    { command :: CommandWord
    -- ^ The command's word, as given.
    , reason :: NoPageReason
    -- ^ Why the word names no page.
    }
    deriving stock (Eq, Show)


-- | Why a word names no @docs/use/@ page.
data NoPageReason
    = -- | No top-level command has the word (a leaf's word, such as
      -- @status@, among them).
      NotACommand
    | -- | One command of the listing has the word and no page.
      CommandWithoutPage
    | -- | A group of the listing has the word and no page: its help lists
      -- its commands, each with its own help.
      GroupWithoutPage
    deriving stock (Eq, Show, Bounded, Enum)


-- | Why a listed word with no page names none, by what it runs. From
-- 'CommandGroup' it is 'GroupWithoutPage'; from 'SingleCommand',
-- 'CommandWithoutPage'.
noPageReason :: CommandKind -> NoPageReason
noPageReason = \case
    SingleCommand -> CommandWithoutPage
    CommandGroup -> GroupWithoutPage


-- | A refusal is 'Refused': nothing was read, and the stop line names the
-- commands with a page and the command to run next.
pageRefusalExit :: PageRefusal -> Exit
pageRefusalExit _ = Refused


-- | Why @page@ stopped after its check: the shipped page could not be
-- read ('PageUnread'), with the read's failure, which names the path.
newtype PageError = PageUnread {unPageUnread :: FileFailure}
    deriving stock (Eq, Show)


-- | A page the tool could not read is 'Unreachable': a file the tool
-- ships, which the install lacks or the account cannot read.
pageErrorExit :: PageError -> Exit
pageErrorExit _ = Unreachable
