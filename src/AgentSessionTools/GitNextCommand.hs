{- | Git next commands: a git command run in the checkout root, git's own
words as they are and each value it carries quoted, so a path or a
branch runs as is whatever it holds ('gitNextCommand'); and the fetch of
a base branch into @origin/\<base\>@, deepening a shallow clone whole
('fetchBaseNext'), which needs a branch to name.
-}
module AgentSessionTools.GitNextCommand
    ( gitNextCommand
    , fetchBaseNext
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Branch (unBranch), NextCommand (..))
import AgentSessionTools.Text (quoted, showText)


-- | A git command run in the checkout root (the first argument): git's
-- own words (the second) as they are, then the values the command
-- carries (the third), each quoted, so a path or a branch runs as is
-- whatever it holds. In the root @\/w\/my repo@, the words @rm --cached
-- --@ and the value @msg.txt@ give
-- @git -C \'\/w\/my repo\' rm --cached -- \'msg.txt\'@.
gitNextCommand :: FilePath -> [Text] -> [Text] -> NextCommand
gitNextCommand root gitWords values =
    NextCommand $ T.unwords $ ["git", "-C", quoted $ T.pack root] <> gitWords <> map quoted values


-- | The fetch of the base branch (the second argument) into
-- @origin/\<base\>@ in the checkout root (the first), deepening a
-- shallow clone whole. In the root @\/w\/repo@ the base @main@ gives
-- @git -C \'\/w\/repo\' fetch --deepen=2147483647 origin \'+refs\/heads\/main:refs\/remotes\/origin\/main\'@.
-- The explicit refspec writes @origin/\<base\>@ whatever fetch refspec
-- the clone has, a single-branch clone's included (@git-fetch(1)@,
-- "CONFIGURED REMOTE-TRACKING BRANCHES"). The base reaches git only
-- inside that refspec, which begins with @+@, so a base beginning with
-- @-@ is never read as an option. @--deepen=2147483647@ deepens a
-- shallow clone by 2147483647 commits (@git-fetch(1)@), the depth git's
-- own @--unshallow@ asks for, and a complete clone takes it where git
-- refuses @--unshallow@ (the receipts beside the constant). The fetch
-- gives a merge base to a clone whose base was not fetched here or whose
-- history is shallow; a clone whose boundary commit @origin@ does not
-- hold (a clone of a fork whose @origin@ names the base) stays shallow
-- after it; a mistyped base fails it with @couldn't find remote ref@,
-- and a branch with no history shared with its base gets a merge base
-- from @git merge --allow-unrelated-histories@ once it has run.
fetchBaseNext :: FilePath -> Branch -> NextCommand
fetchBaseNext root base =
    gitNextCommand
        root
        ["fetch", "--deepen=" <> showText deepestFetch, "origin"]
        ["+refs/heads/" <> base.unBranch <> ":refs/remotes/origin/" <> base.unBranch]
  where
    -- INFINITE_DEPTH, 0x7fffffff: git 2.56.1, commit.h:260;
    -- builtin/fetch.c:2720 passes it for --unshallow.
    deepestFetch = 2147483647 :: Int
