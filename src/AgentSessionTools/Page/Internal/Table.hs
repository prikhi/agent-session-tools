{- | Which @docs/use/@ page a command's word names: the table of the
commands with a page ('pageTable', in the order the program's help lists
them), its lookup against the program's listing ('pageFor'), and the
words that have a page ('pageCommands'), which a refusal names.
-}
module AgentSessionTools.Page.Internal.Table
    ( pageFor
    , pageTable
    , pageCommands
    ) where

import AgentSessionTools.Page.Types (CommandWord (..), NoPageReason (..), UsePage (..))


-- | The page of a command's word, given the words of the program's
-- listing, the first clause that fits winning: the table's page for a
-- word it holds; 'CommandWithoutPage' for a word of the listing it does
-- not hold; 'NotACommand' for any other word. From @checks@ it is
-- 'ThreadsChecksAndWatchPage'; from @doctor@, 'CommandWithoutPage'; from
-- @status@, 'NotACommand'.
pageFor :: [CommandWord] -> CommandWord -> Either NoPageReason UsePage
pageFor listed word
    | Just found <- lookup word pageTable = Right found
    | word `elem` listed = Left CommandWithoutPage
    | otherwise = Left NotACommand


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


-- | The words of the commands with a page, in 'pageTable''s order: what a
-- refusal names.
pageCommands :: [CommandWord]
pageCommands = map fst pageTable
