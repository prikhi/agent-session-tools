{- | @agent-session-tools page@: the @docs/use/@ page of a command, read
from the tool's data directory and returned whole, so a session reads
the workflow behind a command without the repository. The decision,
which page a command's word names and whether a word with none names a
command, is in "AgentSessionTools.Page.Internal.Table". The one read is
the page's file through the 'Files' effect. The report, the refusal and
the error live in "AgentSessionTools.Page.Types".
-}
module AgentSessionTools.Page
    ( -- * The report
      PageReport (..)
    , pageExit

      -- * Running the read
    , PageInput (..)
    , page
    , PageRefusal (..)
    , NoPageReason (..)
    , pageRefusalExit
    , PageError (..)
    , pageErrorExit

      -- * The pages
    , CommandWord (..)
    , UsePage (..)
    , usePageFile
    ) where

import Effectful (Eff, (:>))
import System.FilePath ((</>))

import AgentSessionTools.Files (Files, readBytes)
import AgentSessionTools.Page.Internal.Table (pageFor)
import AgentSessionTools.Page.Types
    ( CommandWord (..)
    , NoPageReason (..)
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
    , commands :: [CommandWord]
    -- ^ The words of the program's listing, its top-level commands: what
    -- tells a command with no page from a word that names no command.
    , dataDir :: FilePath
    -- ^ The tool's data directory (cabal's, through
    -- @Paths_agent_session_tools.getDataDir@), under which each page lies
    -- at its 'usePageFile'.
    }
    deriving stock (Eq, Show)


-- | The page of the command's word: refused when the word names no page
-- ('PageRefusal': no command of the listing has the word, or that command
-- has no page), else the page's file read whole, its text decoded
-- leniently (the tool ships the file, so a byte that is not UTF-8 reads
-- as U+FFFD), or a 'PageError' when it could not be read.
page :: (Files :> es) => PageInput -> Eff es (Either PageError (Either PageRefusal PageReport))
page input = case pageFor input.commands input.command of
    Left reason -> pure $ Right $ Left PageRefusal {command = input.command, reason}
    Right found ->
        readBytes (input.dataDir </> usePageFile found) >>= \case
            Left failure -> pure $ Left $ PageUnread failure
            Right bytes ->
                pure $ Right $ Right PageReport {command = input.command, page = found, text = decodeLenient bytes}
