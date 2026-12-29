{- | The text of the @page@ report, the page as its file holds it
('renderPage'), and @page@'s stop lines in the one stop-line form of
"AgentSessionTools.Render.Stop": the refusal of a command's word with no
page ('pageRefusalStop'), which names the commands with one and the
command whose help to read instead, and the page that could not be read
('pageStop'), which names its path.
-}
module AgentSessionTools.Page.Render
    ( renderPage
    , pageRefusalStop
    , pageStop
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.GitHub.Types (NextCommand (..))
import AgentSessionTools.Page
    ( CommandWord (..)
    , PageError (..)
    , PageRefusal (..)
    , PageReport (..)
    , pageCommands
    )
import AgentSessionTools.Render.Stop (Stop (..))


-- | The page's text as the file holds it, with no verdict line: the page
-- is the answer, and its first line is its title. From a report whose
-- text is @# Using gate and ps@ and a newline, the text is the same.
renderPage :: PageReport -> Text
renderPage report = report.text


-- | No page for the command's word: the word, the commands with a page,
-- and the command's own help as the next command. From @doctor@ the
-- line reads @agent-session-tools: page: no docs/use page for doctor
-- (COMMAND); the commands with one are scan, gate, ps, threads, checks
-- and watch, and doctor --help holds doctor's contract.@, then @next:
-- agent-session-tools doctor --help@.
pageRefusalStop :: PageRefusal -> Stop
pageRefusalStop refusal =
    Stop
        { command = "page"
        , what = "no docs/use page for " <> word
        , site = "COMMAND"
        , why =
            "the commands with one are "
                <> listed (map (.unCommandWord) pageCommands)
                <> ", and "
                <> word
                <> " --help holds "
                <> word
                <> "'s contract"
        , next = Just $ NextCommand $ "agent-session-tools " <> word <> " --help"
        }
  where
    word = refusal.unNoPageFor.unCommandWord
    listed = \case
        [] -> "none"
        [only] -> only
        words' -> T.intercalate ", " (init words') <> " and " <> last words'


-- | The shipped page could not be read: its path is the site, with no
-- next command, since the install holds the file. From a missing page
-- the line reads @agent-session-tools: page: the page could not be read
-- (\<data dir\>/docs/use/scan.md); it does not exist; check the path.@
pageStop :: PageError -> Stop
pageStop failure =
    Stop
        { command = "page"
        , what = "the page could not be read"
        , site = T.pack failure.unPageUnread.path
        , why = describeFileProblem failure.unPageUnread.problem
        , next = Nothing
        }
