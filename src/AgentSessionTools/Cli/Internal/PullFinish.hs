{- | The @pr finish@ spec: its leaf, its line, its help and its copies' dir.
'finishSpec' is the leaf "AgentSessionTools.Cli.Pull" lists in its group;
the line so far ('PullFinishLine') with its setters
('finishNumbered', 'withFinishDryRun'), what the command does in the
order a run does it ('finishHelp'), and the copies' dir as the help
names it ('finishCopiesHelp'); its exits and its request count are
"AgentSessionTools.Cli.Internal.PullCounts"'s.
-}
module AgentSessionTools.Cli.Internal.PullFinish
    ( finishSpec
    , PullFinishLine (..)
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
import AgentSessionTools.Cli.Types (Command (..), PullFinishOptions (..))
import AgentSessionTools.GitHub.Types (PullNumber)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Finish.Types (finishedSegment)


-- | @pr finish N... [--dry-run]@, under the word given: the word is
-- "AgentSessionTools.Cli.Pull"'s, which builds the group's commands from
-- its words, so this module names none of its own.
finishSpec :: String -> Node
finishSpec word =
    leaf
        Spec
            { name = word
            , summary = "Close out merged pull requests here: ticks, worktree, branch, base"
            , help = finishHelp
            , exits = finishExitHelp
            , requests = finishRequests
            , stateFiles = "none (the copies under " <> finishCopiesHelp <> " are plain files)"
            , start = PullFinishLine {numbers = [], mode = Post}
            , flags =
                [ switch
                    ["dry-run"]
                    ( "Run the reads, the pre-checks, then the fetch, which prunes and writes the remote-tracking refs"
                        <> " and FETCH_HEAD; send no tick, and copy, remove, switch, delete or move nothing"
                    )
                    withFinishDryRun
                ]
            , arguments = ([], Just numbersArgument)
            , finish = \_ line -> case nonEmpty line.numbers of
                Nothing -> Left "give N..., the merged pull requests to finish"
                Just numbers -> Right $ PullFinish PullFinishOptions {numbers, mode = line.mode}
            }
  where
    numbersArgument =
        Arg
            { argValue = \raw line -> (`finishNumbered` line) <$> parsePullNumberRaw raw
            , argType = "N..."
            , argRequire = False
            }


-- | A finish line so far: the numbers read, in order, and the mode.
data PullFinishLine = PullFinishLine
    { numbers :: [PullNumber]
    -- ^ The numbers read, in order.
    , mode :: WriteMode
    -- ^ Whether to write, or report the plan under @--dry-run@.
    }


-- | A finish line with one more number.
finishNumbered :: PullNumber -> PullFinishLine -> PullFinishLine
finishNumbered number line = PullFinishLine {numbers = line.numbers <> [number], mode = line.mode}


-- | A finish line with @--dry-run@ set or cleared.
withFinishDryRun :: Bool -> PullFinishLine -> PullFinishLine
withFinishDryRun on line = PullFinishLine {numbers = line.numbers, mode = if on then DryRun else Post}


-- | What @pr finish@ does, in the order a run does it: where to run it
-- and the @cd@ line; the pre-checks with the refusals' next lines; the
-- fetch and the two proofs in plain words; the ticks and their item
-- form; the local writes (the scratch files' copies and their dir, a
-- linked worktree removed with its ignored entries, the main checkout
-- switched and never removed, the branch deleted, the base moved); the
-- read again before each pull request's local writes; what a failed
-- proof leaves; the run the request count measures; and that a dry run
-- exits as the real run would.
finishHelp :: String
finishHelp =
    "Run it after pull requests N... merge, from any worktree of the checkout; when it removes the worktree "
        <> "your shell is in, its last line is cd '<main checkout>'. Refused unless each is merged (an open one: "
        <> "watch N --wait next), its head branch in this repository, and the worktree holding its head ready: "
        <> "a linked one with no tracked change, submodule or lock (git worktree lock), each untracked file one a "
        <> "[scratch] pattern of the profile names; the main checkout with no tracked change and the base in no "
        <> "linked worktree. After one fetch, two proofs: the merge proof (the commit GitHub put on the base is on "
        <> "origin/<base>) and the branch proof (the local branch holds no commit the pull request's head lacks). "
        <> "Then the ticks: each item \"- Ticks: #M <the box's opening words>\" of the pull request's body ticks "
        <> "the one box of issue M whose text starts with those words and adds (#N) to its line (no Ticks item, "
        <> "no tick; an item whose words start no box's text or several, a box ticked with another number, or a "
        <> "box two pull requests of the run share refuses, pr body N --current next). Then the local writes: a "
        <> "linked worktree's scratch files (untracked, or ignored and named by a pattern) copied to "
        <> finishCopiesHelp
        <> " under the main checkout's state dir, then removed; a linked worktree removed with its other ignored "
        <> "entries uncopied (an ignored dir named once, its files going with it), or the main checkout switched "
        <> "to the base, never removed; the local branch deleted; the base fast-forwarded. Before each pull "
        <> "request's local writes the worktrees and the tips are read again: a write an earlier pull request "
        <> "made is skipped, the run's own changes are the next one's start, and a head something else moved "
        <> "stops it (exit 1). A failed merge proof writes "
        <> "nothing local for that pull request; a failed branch proof keeps the worktree, the scratch files and "
        <> "the branch, and still moves the base; the ticks are made either way. The request count below is for "
        <> "one pull request ticking one issue; each further pull request adds 1, each further issue 3. "
        <> "--dry-run exits as the real run would, never 5."


-- | The copies' dir as the help names it, under the main checkout's
-- state dir: 'finishedSegment' then the pull request's number, the
-- segment 'AgentSessionTools.Pull.Finish.Types.copiesDirectory' builds
-- its path with.
finishCopiesHelp :: String
finishCopiesHelp = finishedSegment <> "/<pr>/"
