{- | The @pr finish@ spec ('finishSpec', the leaf "AgentSessionTools.Cli.Pull"
lists in its group): the line so far ('FinishLine') with its setters
('finishNumbered', 'withFinishDryRun'), what the command does in the
order a run does it ('finishHelp'), and the copies' dir as the help
names it ('finishCopiesHelp'); its exits and its request count are
"AgentSessionTools.Cli.Internal.PullCounts"'s.
-}
module AgentSessionTools.Cli.Internal.PullFinish
    ( finishSpec
    , FinishLine (..)
    , finishNumbered
    , withFinishDryRun
    , finishHelp
    , finishCopiesHelp
    ) where

import Data.List.NonEmpty (nonEmpty)
import System.Console.CmdArgs.Explicit (Arg (..))

import AgentSessionTools.Cli.Internal.PullCounts (finishExitHelp, finishRequests)
import AgentSessionTools.Cli.Internal.PullNumber (parsePullNumberRaw)
import AgentSessionTools.Cli.Internal.Spec (Node, Spec (..), leaf, switch)
import AgentSessionTools.Cli.Types (Command (..), FinishOptions (..))
import AgentSessionTools.GitHub.Types (PullNumber)
import AgentSessionTools.GitHub.Write (WriteMode (..))


-- | @pr finish N... [--dry-run]@, under the word given.
finishSpec :: String -> Node
finishSpec word =
    leaf
        Spec
            { name = word
            , summary = "Close out a merged pull request: ticks, worktree, branch, base"
            , help = finishHelp
            , exits = finishExitHelp
            , requests = finishRequests
            , stateFiles = "none"
            , start = FinishLine {numbers = [], mode = Post}
            , flags =
                [ switch
                    ["dry-run"]
                    "Run the reads, the fetch and the pre-checks and print the plan and the requests, writing nothing"
                    withFinishDryRun
                ]
            , arguments = ([], Just numbersArgument)
            , finish = \_ line -> case nonEmpty line.numbers of
                Nothing -> Left "give N..., the merged pull requests to finish"
                Just numbers -> Right $ PullFinish FinishOptions {numbers, mode = line.mode}
            }
  where
    numbersArgument =
        Arg
            { argValue = \raw line -> (`finishNumbered` line) <$> parsePullNumberRaw raw
            , argType = "N..."
            , argRequire = False
            }


-- | A finish line so far: the numbers read, in order, and the mode.
data FinishLine = FinishLine
    { numbers :: [PullNumber]
    -- ^ The numbers read, in order.
    , mode :: WriteMode
    -- ^ Whether to write, or report the plan under @--dry-run@.
    }


-- | A finish line with one more number.
finishNumbered :: PullNumber -> FinishLine -> FinishLine
finishNumbered number line = FinishLine {numbers = line.numbers <> [number], mode = line.mode}


-- | A finish line with @--dry-run@ set or cleared.
withFinishDryRun :: Bool -> FinishLine -> FinishLine
withFinishDryRun on line = FinishLine {numbers = line.numbers, mode = if on then DryRun else Post}


-- | What @pr finish@ does: when to run it, the pre-checks, the fetch,
-- the two proofs, the ticks and their line form, the local writes, the
-- @cd@ line, the dry run and the request count.
finishHelp :: String
finishHelp =
    "Run it after pull requests N... merge. Refused unless each is merged, its head here, its worktree "
        <> "with no tracked change, submodule, lock or untracked file but [scratch] ones, and each Ticks line "
        <> "opens one box. After one fetch and two proofs (the merge commit on origin/<base>, the branch "
        <> "carried): the ticks (a body item \"- Ticks: #M words\" ticks that box with (#N)), scratch files "
        <> "copied to "
        <> finishCopiesHelp
        <> " under the state dir, the worktree removed, the branch deleted, the base fast-forwarded. "
        <> "--dry-run prints the plan."


-- | The copies' dir as the help names it, under the main checkout's
-- state dir; 'AgentSessionTools.Pull.Finish.Types.copiesDirectory'
-- builds its path.
finishCopiesHelp :: String
finishCopiesHelp = "finished/<pr>/"
