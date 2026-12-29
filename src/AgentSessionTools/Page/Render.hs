{- | The @page@ text and stop lines: the page as its file holds it
('renderPage'), and, in the one stop-line form of
"AgentSessionTools.Render.Stop", the refusal of a word with no page
('pageRefusalStop'), which names the commands with one and the command
to run next, and the page that could not be read ('pageStop'), which
names its path.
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
    , NoPageReason (..)
    , PageError (..)
    , PageRefusal (..)
    , PageReport (..)
    )
import AgentSessionTools.Page.Internal.Table (pageCommands)
import AgentSessionTools.Render.Stop (Stop (..))


-- | The page's text as the file holds it, with no verdict line: the page
-- is the answer, and its first line is its title. From a report whose
-- text is @# Using gate and ps@ and a newline, the text is the same.
renderPage :: PageReport -> Text
renderPage report = report.text


-- | No page for the command's word: the word, the commands with a page,
-- and the command to run next, by the reason. From @status@, a word that
-- is no top-level command, the line reads @agent-session-tools: page: no
-- top-level command status (COMMAND); the commands with a page are scan,
-- gate, ps, threads, checks and watch, and the program's help lists the
-- top-level commands.@, then @next: agent-session-tools --help@. From
-- @doctor@, a command with no page, it reads @agent-session-tools: page:
-- no docs/use page for doctor (COMMAND); the commands with one are scan,
-- gate, ps, threads, checks and watch, and doctor --help holds doctor's
-- contract (the program's help says what a contract holds).@, then @next:
-- agent-session-tools doctor --help@. From @pr@, a group with no page, it
-- reads @agent-session-tools: page: no docs/use page for pr (COMMAND); the
-- commands with one are scan, gate, ps, threads, checks and watch, and pr
-- --help lists pr's commands, each with its own help.@, then @next:
-- agent-session-tools pr --help@.
pageRefusalStop :: PageRefusal -> Stop
pageRefusalStop refusal = case refusal.reason of
    NotACommand ->
        Stop
            { command = "page"
            , what = "no top-level command " <> word
            , site = "COMMAND"
            , why =
                "the commands with a page are " <> withPage <> ", and the program's help lists the top-level commands"
            , next = Just $ NextCommand "agent-session-tools --help"
            }
    CommandWithoutPage ->
        withoutPage $ word <> " --help holds " <> word <> "'s contract (the program's help says what a contract holds)"
    GroupWithoutPage ->
        withoutPage $ word <> " --help lists " <> word <> "'s commands, each with its own help"
  where
    -- A listed word with no page: the commands with one, what the word's own help holds, and that help next.
    withoutPage holds =
        Stop
            { command = "page"
            , what = "no docs/use page for " <> word
            , site = "COMMAND"
            , why = "the commands with one are " <> withPage <> ", and " <> holds
            , next = Just $ NextCommand $ "agent-session-tools " <> word <> " --help"
            }
    word = refusal.command.unCommandWord
    withPage = listed $ map (.unCommandWord) pageCommands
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
