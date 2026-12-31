{- | The longer argument lists of the git interpreter's reads and writes:
each with its reason, built beside each other so the interpreter reads
as a table: the files a branch adds against a base or every file of
@HEAD@ ('addedFilesArguments'), the named paths that differ from @HEAD@
('changedArguments'), paths taken as themselves ('literalPathspecs'), a
branch's remote-tracking ref and the refspec of the fetch, a read of
the remote that writes the remote-tracking refs ('remoteRef',
'refspec'), the add of a detached worktree ('worktreeAddArguments'),
the log of the commits a head holds that no remote-tracking ref
holds ('logBeyondOrigin'), and the refspecs of a merged pull request's
close-out fetch ('pullFetchRefspecs', over each pull request's
'PullFetchRefs'). Pure.
-}
module AgentSessionTools.Git.Internal.Arguments
    ( addedFilesArguments
    , changedArguments
    , literalPathspecs
    , remoteRef
    , refspec
    , worktreeAddArguments
    , logBeyondOrigin
    , PullFetchRefs (..)
    , pullFetchRefspecs
    ) where

import Data.List (nub)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Branch (..), PullNumber, Sha (..), numberText)


-- | The arguments listing the files @HEAD@ adds against a base, or every
-- file of @HEAD@'s tree with none. With a base: the names the diff from
-- it to @HEAD@ adds (git-diff(1): @-z@ prints each name raw and
-- NUL-ended, @--no-renames@ lists a name renamed into the range as
-- added, @--diff-filter=A@ keeps the added ones;
-- @--ignore-submodules=none@ lists an added submodule over a checkout's
-- @diff.ignoreSubmodules@ or a @.gitmodules@ ignore setting; the closing
-- @--@ as the interpreter's comment above its @CommitsSince@ case says).
-- With none: every name @HEAD@'s tree holds (git-ls-tree(1)). From no
-- base the arguments open @ls-tree@.
addedFilesArguments :: Maybe Sha -> [Text]
addedFilesArguments = \case
    Just sha ->
        [ "diff"
        , "-z"
        , "--name-only"
        , "--no-renames"
        , "--diff-filter=A"
        , "--ignore-submodules=none"
        , sha.unSha
        , "HEAD"
        , "--"
        ]
    Nothing -> ["ls-tree", "-r", "-z", "--name-only", "--full-tree", "HEAD"]


-- | The arguments of the diff that lists the named paths whose work
-- tree differs from @HEAD@, before the paths (git-diff(1): a commit and
-- no @--cached@ compares the work tree with it; @-z@ prints each name
-- raw, @--no-renames@ lists both halves of a rename,
-- @--ignore-submodules=dirty@ lists a moved submodule even under a
-- @.gitmodules@ ignore = all, and never one dirty only inside, which no
-- commit by path takes; the closing @--@ as above).
changedArguments :: [Text]
changedArguments = ["diff", "-z", "--name-only", "--no-renames", "--ignore-submodules=dirty", "HEAD", "--"]


-- | Each path as @:(literal)<path>@ (gitglossary(7), pathspec magic): no
-- glob and no other magic. Not @--literal-pathspecs@, since git hands
-- that flag to the hooks it runs as @GIT_LITERAL_PATHSPECS=1@ (git(1)),
-- which would change what a hook's own git calls read. From @a.txt@
-- alone the one pathspec is @:(literal)a.txt@.
literalPathspecs :: NonEmpty FilePath -> [Text]
literalPathspecs = map (\path -> ":(literal)" <> T.pack path) . NE.toList


-- | The full name of a branch's remote-tracking ref, which names it even
-- beside a local branch named @origin/<b>@. From @main@ it is
-- @refs/remotes/origin/main@.
remoteRef :: Branch -> Text
remoteRef branch = "refs/remotes/origin/" <> branch.unBranch


-- | The refspec that fetches a branch into its remote-tracking ref
-- whatever fetch refspec the clone has (git-fetch(1), CONFIGURED
-- REMOTE-TRACKING BRANCHES), the branch reaching git only after the
-- @+@, so a name beginning with @-@ is never an option. From @main@ it
-- is @+refs/heads/main:refs/remotes/origin/main@.
refspec :: Branch -> Text
refspec branch = "+refs/heads/" <> branch.unBranch <> ":" <> remoteRef branch


-- | The arguments that add a detached worktree at a path, at a commit
-- (git-worktree(1)): @add --detach@ checks the commit out at the path
-- with @HEAD@ detached, so no branch is made or taken; @--force@
-- overrides the refusal of a path that is already registered but
-- missing (a worktree directory removed by hand stays registered), the
-- one safeguard it lifts on a detached add, where a missing but locked
-- path needs it twice and is left refused; @--quiet@ keeps git's
-- progress line (@Preparing worktree ...@) off stderr, so the line a
-- failure carries (the first non-empty line) is git's @fatal:@ line,
-- which names the reason: the path already there, or missing but
-- locked. No closing @--@: @worktree add@ takes no path after its
-- commit (@add <path> [<commit-ish>]@), so a file named like the commit
-- cannot be read in its place; @git worktree list@ shows the worktree.
-- From @/s/wt@ at @abc@ the arguments are @worktree add --quiet
-- --detach --force /s/wt abc@.
worktreeAddArguments :: FilePath -> Sha -> [Text]
worktreeAddArguments path sha = ["worktree", "add", "--quiet", "--detach", "--force", T.pack path, sha.unSha]


-- | The arguments of the log of the commits a head holds that no
-- remote-tracking ref of @origin@ holds, in the format given
-- (git-log(1): @--not@ before @--remotes=origin@ excludes every commit a
-- ref under @refs/remotes/origin/@ reaches). The pattern @origin@ takes
-- @/*@ at its end, since a pattern lacking @?@, @*@ or @[@ does
-- (@--remotes[=<pattern>]@). @log.showSignature=false@ keeps a
-- signature's lines out. From the format @%H %s@ the arguments end
-- @--format=%H %s <sha> --not --remotes=origin --@.
logBeyondOrigin :: Text -> Sha -> [Text]
logBeyondOrigin format head' =
    ["-c", "log.showSignature=false", "log", "-z", "--format=" <> format]
        <> [head'.unSha, "--not", "--remotes=origin", "--"]


-- | One pull request's refs the close-out's fetch names: its base, its
-- head branch and its pull ref.
data PullFetchRefs = PullFetchRefs
    { number :: PullNumber
    -- ^ The pull request, whose pull ref is fetched.
    , base :: Branch
    -- ^ Its base.
    , headBranch :: Branch
    -- ^ Its head branch.
    }
    deriving stock (Eq, Show)


-- | The close-out fetch's refspecs: each base once, in order, then per
-- pull request its head, each branch as a pattern over its name, which
-- fetches every branch whose name begins with that name into its
-- remote-tracking ref, so a single-branch clone's @origin/\<base\>@ is
-- written (git-fetch(1), CONFIGURED REMOTE-TRACKING BRANCHES), and under
-- @--prune@ prunes each such ref the remote no longer has; a pattern
-- that matches no branch fails no fetch, where an explicit refspec of a
-- deleted branch fails the whole fetch (exit 128, "couldn't find remote
-- ref"); and the pull request's pull ref, @refs\/pull\/\<n\>\/head@,
-- GitHub's ref for its head commit, with no destination, which brings
-- that commit into the clone (GitHub's page "Checking out pull requests
-- locally"). From pull request 7 of @topic@ into @main@ they are
-- @+refs\/heads\/main*:refs\/remotes\/origin\/main*@,
-- @+refs\/heads\/topic*:refs\/remotes\/origin\/topic*@ and
-- @refs\/pull\/7\/head@.
pullFetchRefspecs :: NonEmpty PullFetchRefs -> [Text]
pullFetchRefspecs fetches =
    map branchPattern (nub $ map (.base) listed) <> concatMap pullRefspecs listed
  where
    listed = NE.toList fetches
    branchPattern branch = "+refs/heads/" <> branch.unBranch <> "*:refs/remotes/origin/" <> branch.unBranch <> "*"
    pullRefspecs one = [branchPattern one.headBranch, "refs/pull/" <> numberText one.number <> "/head"]
