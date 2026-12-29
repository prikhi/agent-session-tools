{- | @agent-session-tools page@: the @docs/use/@ page of a command, read
from the tool's data directory and returned whole, so a session reads
the workflow behind a command without the repository. The one decision
is the table of the commands with a page ('pageTable', looked up by
'pageFor'); a command's word not in it is refused. The one read is the
page's file through the 'Files' effect. The report, the refusal and the
error live in "AgentSessionTools.Page.Types".
-}
module AgentSessionTools.Page
    ( -- * The report
      PageReport (..)
    , pageExit

      -- * Running the read
    , PageInput (..)
    , page
    , PageRefusal (..)
    , pageRefusalExit
    , PageError (..)
    , pageErrorExit

      -- * The table
    , CommandWord (..)
    , UsePage (..)
    , usePageFile
    , pageTable
    , pageFor
    , pageCommands
    ) where

import Effectful (Eff, (:>))
import System.FilePath ((</>))

import AgentSessionTools.Files (Files, readBytes)
import AgentSessionTools.Page.Types
    ( CommandWord (..)
    , PageError (..)
    , PageRefusal (..)
    , PageReport (..)
    , UsePage (..)
    , pageErrorExit
    , pageExit
    , pageRefusalExit
    , usePageFile
    )
import AgentSessionTools.Text (decodeLenient)


-- | What @page@ reads.
data PageInput = PageInput
    { command :: CommandWord
    -- ^ The command's word whose page to print.
    , dataDir :: FilePath
    -- ^ The tool's data directory (cabal's, through
    -- @Paths_agent_session_tools.getDataDir@), under which each page lies
    -- at its 'usePageFile'.
    }
    deriving stock (Eq, Show)


-- | The page of the command's word: refused when no command of that word
-- has one ('NoPageFor'), else the page's file read whole, its text
-- decoded leniently (the tool ships the file, so a byte that is not
-- UTF-8 reads as U+FFFD), or a 'PageError' when it could not be read.
page :: (Files :> es) => PageInput -> Eff es (Either PageError (Either PageRefusal PageReport))
page input = case pageFor input.command of
    Nothing -> pure $ Right $ Left $ NoPageFor input.command
    Just found ->
        readBytes (input.dataDir </> usePageFile found) >>= \case
            Left failure -> pure $ Left $ PageUnread failure
            Right bytes ->
                pure $ Right $ Right PageReport {command = input.command, page = found, text = decodeLenient bytes}


-- | The commands with a @docs/use/@ page, each with its page, in the
-- order the program's help lists the commands: the one table. A group's
-- word stands for every command of the group, since one page serves the
-- group's commands.
pageTable :: [(CommandWord, UsePage)]
pageTable =
    [ (CommandWord "scan", ScanPage)
    , (CommandWord "gate", GateAndPsPage)
    , (CommandWord "ps", GateAndPsPage)
    , (CommandWord "threads", ThreadsChecksAndWatchPage)
    , (CommandWord "checks", ThreadsChecksAndWatchPage)
    , (CommandWord "watch", ThreadsChecksAndWatchPage)
    ]


-- | The page of a command's word, through 'pageTable'; 'Nothing' for a
-- word with none. From @checks@ it is 'ThreadsChecksAndWatchPage'; from
-- @doctor@, 'Nothing'.
pageFor :: CommandWord -> Maybe UsePage
pageFor word = lookup word pageTable


-- | The words of the commands with a page, in 'pageTable''s order: what a
-- refusal names.
pageCommands :: [CommandWord]
pageCommands = map fst pageTable
