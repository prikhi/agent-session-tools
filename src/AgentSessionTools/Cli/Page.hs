{- | The @page@ spec: its summary, its help, its one exit list and its
request count. The one choice here: @COMMAND@ is one command's word, as
the program's help lists it, through 'parseCommandWord'; a group's word
names its commands' page where the group has one.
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
            , summary = "Print a command's docs/use page, as the tool ships it"
            , help =
                "Print the docs/use page of COMMAND as the tool ships it. The page holds the command's workflow; "
                    <> "COMMAND --help holds its contract (the program's help says what a contract holds), or, for a "
                    <> "group, lists its commands, each with its own help. Run it before a command's first use in a "
                    <> "session, or when its help names its docs/use page. COMMAND is one top-level command's word as "
                    <> "the program's help lists it; a group's word names its commands' page where the group has one. "
                    <> "--profile is accepted and ignored: no profile is read."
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
    ,
        ( Refused
        , "no page for COMMAND (the stop line names the commands with a page; the next line is "
            <> "agent-session-tools --help for a word that is no top-level command, else COMMAND --help)"
        )
    ]
