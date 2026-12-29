{- | The @page@ spec: its help, its summary, its one exit list and its
request count. The one choice here: @COMMAND@ is one command's word, as
the program's help lists it, through 'parseCommandWord'; a group's word
names the page of every command of the group.
-}
module AgentSessionTools.Cli.Page
    ( page
    , pageRequests
    , pageExitHelp
    ) where

import Data.Bifunctor (first)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Node, Spec (..), leaf)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Page.Types (CommandWord, parseCommandWord)


-- | @page COMMAND@.
page :: Node
page =
    leaf
        Spec
            { name = "page"
            , summary = "Print a command's workflow page, as shipped under docs/use"
            , help =
                "Print the docs/use page of COMMAND as the shipped file holds it: the workflow behind the "
                    <> "command, where COMMAND --help holds its contract. Run it before a command's first use in a "
                    <> "session, or when its help names the page. COMMAND is one command's word as the program's "
                    <> "help lists it; a group's word names the page of the group's commands. No profile is read."
            , exits = pageExitHelp
            , requests = pageRequests
            , stateFiles = "none"
            , start = Nothing
            , flags = []
            , arguments = ([commandArgument], Nothing)
            , finish = \_ line -> maybe (Left missingCommand) (Right . Page) line
            }
  where
    missingCommand = "give COMMAND, a command's word as the program's help lists it"


-- | @COMMAND@: one command's word through 'parseCommandWord', refused in
-- its words, which name @COMMAND@.
commandArgument :: Arg (Maybe CommandWord)
commandArgument =
    Arg
        { argValue = \raw _ -> Just <$> first T.unpack (parseCommandWord $ T.pack raw)
        , argType = "COMMAND"
        , argRequire = False
        }


-- | The requests one @page@ run makes: none, since it reads a file the
-- tool ships.
pageRequests :: Int
pageRequests = 0


-- | @page@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Page.Types.pageExit' and
-- 'AgentSessionTools.Page.Types.pageRefusalExit' map a report and a
-- refusal to; a page that could not be read ends in 6, which every
-- command can return.
pageExitHelp :: [(Exit, String)]
pageExitHelp =
    [ (Done, "the page printed")
    , (Refused, "no page for COMMAND (the stop line names the commands with one, and COMMAND --help next)")
    ]
