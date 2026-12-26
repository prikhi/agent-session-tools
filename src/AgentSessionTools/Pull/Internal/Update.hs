{- | What @pr update@ decides: which worktree holds a pull request's
branch ('worktreeOf'), what a run refuses before any write
('updateRefusals', over each pull request's 'UpdateCandidate'; which
merge states it acts on is 'AgentSessionTools.GitHub.Types.isActedOn',
beside the type), which branches the one fetch
names ('fetchedBranches'), the step a pull request takes after the
fetch ('updateStep', the first clause that fits winning: no merge base,
up to date, merge and push what was shown, or show), what a merge
git declined was ('mergeStopped'), the terms a commit's message holds
('messageTerms') and which commits a push would send hold one
('heldCommits'), the merges and the push a dry run would make
('dryRunPlan'), and what the base gained
('baseGained', the definitions' files read first, 'definitionFiles').
Pure.
-}
module AgentSessionTools.Pull.Internal.Update
    ( worktreeOf
    , UpdateCandidate (..)
    , WorktreeFacts (..)
    , updateRefusals
    , fetchedBranches
    , StepFacts (..)
    , UpdateStep (..)
    , updateStep
    , MergeStop (..)
    , mergeStopped
    , messageTerms
    , heldCommits
    , RemoteHeadFacts (..)
    , DryRunFacts (..)
    , DryRunPlan (..)
    , dryRunPlan
    , definitionFiles
    , GainedFacts (..)
    , baseGained
    ) where

import Data.List (find, nub, sortOn)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (isJust, listToMaybe)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text qualified as T

import AgentSessionTools.Commit.Types (TermOnLine (..))
import AgentSessionTools.Git
    ( Commit (..)
    , GitDeclinedData
    , Hunk (..)
    , HunkLine (..)
    , InProgress (..)
    , RangeCommit
    , StatusLetter (..)
    , StatusRow (..)
    , Worktree (..)
    , isUnmerged
    , quotedByGit
    )
import AgentSessionTools.GitHub.Activity (HeadRepository (..), PullBranches (..))
import AgentSessionTools.GitHub.Pull (PullHead (..), PullState (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Sha)
import AgentSessionTools.Private (Hit (..), Term, everyHit)
import AgentSessionTools.Profile (Definition (..), patternMatches)
import AgentSessionTools.Pull.State (SavedShow (..))
import AgentSessionTools.Pull.Update.Types
    ( BaseGained (..)
    , ChangedSides (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , DefinitionChange (..)
    , DefinitionLine (..)
    , Definitions (..)
    , GainedFile (..)
    , HeldCommit (..)
    , MergeLeft (..)
    , RefusedPull (..)
    , RuleFiles (..)
    , UpdateOutcome (..)
    , UpdateRefusal (..)
    , WorktreeBusyData (..)
    , WorktreeChangedData (..)
    )
import AgentSessionTools.RulePaths (RulePath, ruleFilesAmong)


-- | The worktree that has the branch checked out, the first git lists;
-- 'Nothing' when none has. From the worktrees @\/w@ on @main@ and
-- @\/w\/t@ on @topic@, @topic@'s is @\/w\/t@.
worktreeOf :: Branch -> [Worktree] -> Maybe FilePath
worktreeOf branch = fmap (.path) . find ((== Just branch) . (.branch))


-- | One pull request as the pre-checks read it.
data UpdateCandidate = UpdateCandidate
    { number :: PullNumber
    -- ^ Its number.
    , branches :: PullBranches
    -- ^ Its branches, state and merge state, as GitHub read them.
    , worktree :: Maybe WorktreeFacts
    -- ^ The worktree holding its head branch, read; 'Nothing' when none
    -- does.
    }
    deriving stock (Eq, Show)


-- | A worktree's facts the pre-checks read.
data WorktreeFacts = WorktreeFacts
    { path :: FilePath
    -- ^ Its root.
    , rows :: [StatusRow]
    -- ^ Its status rows.
    , inProgress :: Maybe InProgress
    -- ^ The merge or the cherry-pick in progress there, if any.
    }
    deriving stock (Eq, Show)


-- | Every refusal of the run, by pull request in the candidates' order;
-- 'Nothing' when none refuses. Per pull request the first clause that
-- fits: not open; its head in another repository; no worktree holding
-- its branch; else its worktree's refusals, both where both hold: a
-- tracked change (every row that is not untracked or ignored), then a
-- merge or a cherry-pick in progress. From an open pull request whose
-- worktree holds the row @ M a.hs@ and nothing in progress, the one
-- refusal is 'WorktreeChanged' with that row.
updateRefusals :: [UpdateCandidate] -> Maybe (NonEmpty RefusedPull)
updateRefusals = nonEmpty . concatMap refusalsOf
  where
    refusalsOf candidate = RefusedPull candidate.number <$> refusals candidate
    refusals candidate = case (candidate.branches, candidate.worktree) of
        (branches, _) | branches.state /= Open -> [PullNotOpen branches.state]
        (branches, _) | branches.headRepository == HeadInAnotherRepository -> [ForkHead branches.head.branch]
        (branches, Nothing) -> [NoWorktree branches.head.branch]
        (_, Just facts) -> changed facts <> busy facts
    changed facts =
        [ WorktreeChanged WorktreeChangedData {worktree = facts.path, rows}
        | Just rows <- [nonEmpty $ filter tracked facts.rows]
        ]
    busy facts =
        [WorktreeBusy WorktreeBusyData {worktree = facts.path, inProgress} | Just inProgress <- [facts.inProgress]]
    tracked row = row.index `notElem` [Untracked, Ignored]


-- | The branches the one fetch names: each pull request's base, then
-- its head, each branch once, in that order. From @topic@ into @main@
-- and @fix@ into @main@ it is @main@, @topic@, @fix@.
fetchedBranches :: NonEmpty PullBranches -> NonEmpty Branch
fetchedBranches = NE.nub . (>>= \branches -> branches.base NE.:| [branches.head.branch])


-- | What a pull request's worktree read after the fetch.
data StepFacts = StepFacts
    { baseTip :: Sha
    -- ^ @origin/\<base\>@.
    , headTip :: Sha
    -- ^ @origin/\<head\>@.
    , headNow :: Sha
    -- ^ The worktree's @HEAD@.
    , baseInHead :: Bool
    -- ^ Whether the base's tip is an ancestor of @HEAD@.
    , headTipInHead :: Bool
    -- ^ Whether the remote head's tip is an ancestor of @HEAD@.
    , mergeBase :: Maybe Sha
    -- ^ The merge base of @HEAD@ and the base's tip; 'Nothing' when none.
    , saved :: Maybe SavedShow
    -- ^ The state file of the last show, if any.
    }
    deriving stock (Eq, Show)


-- | The step a pull request takes after the fetch.
data UpdateStep
    = -- | No merge base: stop, naming the base.
      StopNoMergeBase
    | -- | Both tips in @HEAD@ and @HEAD@ at the remote head: nothing to do.
      AlreadyUpToDate
    | -- | The tips and @HEAD@ are the ones the last show saved: merge what
      -- @HEAD@ lacks (nothing when it holds both tips), then push.
      MergeShown
    | -- | Show what the base gained since the merge base (the commit
      -- carried) and the commits the push would send, and save it with the
      -- tips and @HEAD@.
      ShowGained Sha
    deriving stock (Eq, Show)


-- | The step, the first clause that fits winning: no merge base; both
-- tips in @HEAD@ and @HEAD@ the remote head's tip; the saved tips and
-- @HEAD@ equal to the read ones; else a show since the merge base. So
-- nothing reaches the remote unshown: a base or a @HEAD@ that moved since
-- the show is shown again, never merged or pushed unread, and a @HEAD@
-- ahead of the remote head with both tips in it (a conflict resolved and
-- committed, a merge not yet pushed) is shown before its push. From a
-- merge base @m@, the base's tip not in @HEAD@ and no state file it is
-- 'ShowGained' @m@.
updateStep :: StepFacts -> UpdateStep
updateStep facts = case facts.mergeBase of
    Nothing -> StopNoMergeBase
    Just since
        | facts.baseInHead && facts.headTipInHead && facts.headNow == facts.headTip -> AlreadyUpToDate
        | Just saved <- facts.saved, savedAsRead saved -> MergeShown
        | otherwise -> ShowGained since
  where
    savedAsRead saved =
        saved.baseTip == facts.baseTip && saved.headTip == facts.headTip && saved.localHead == facts.headNow


-- | A merge git declined, with what the worktree read after it.
data MergeStop = MergeStop
    { stopped :: Branch
    -- ^ The remote branch whose merge git declined.
    , merged :: [Branch]
    -- ^ The remote branches merged before it.
    , worktree :: FilePath
    -- ^ The worktree it ran in.
    , output :: GitDeclinedData
    -- ^ git's exit and output.
    , rows :: [StatusRow]
    -- ^ The worktree's status rows after it.
    , inProgress :: Maybe InProgress
    -- ^ The operation in progress there after it.
    }
    deriving stock (Eq, Show)


-- | What the declined merge was, the first clause that fits: a conflict
-- when a status row is unmerged (its paths, in the rows' order); else a
-- merge git declined otherwise, naming whether @MERGE_HEAD@ is left. From
-- the rows @UU a.hs@ and @ M b.hs@ it is a conflict on @a.hs@.
mergeStopped :: MergeStop -> UpdateOutcome
mergeStopped stop = case nonEmpty [row.path | row <- stop.rows, isUnmerged row] of
    Just unmerged ->
        Conflicted ConflictData {stopped = stop.stopped, merged = stop.merged, unmerged, worktree = stop.worktree}
    Nothing ->
        MergeDeclined
            DeclinedMergeData
                { stopped = stop.stopped
                , merged = stop.merged
                , output = stop.output
                , left = if stop.inProgress == Just MergeInProgress then MergeLeftInProgress else NoMergeLeft
                , worktree = stop.worktree
                }


-- | The terms a commit's message holds, each with its line, in the
-- message's order; 'Nothing' when it holds none. From the message @Merge
-- x@, a blank line and the attribution trailer's line, under the built-in
-- terms, it is the trailer on line 3.
messageTerms :: [Term] -> Text -> Maybe (NonEmpty TermOnLine)
messageTerms terms message = nonEmpty [TermOnLine {line = hit.line, term = hit.term} | hit <- everyHit terms message]


-- | The commits whose messages hold a term, in the order given, each
-- with its terms ('messageTerms'); 'Nothing' when none holds one. From
-- two commits, @a@ whose message holds the attribution trailer on line 3
-- and @b@ whose message holds no term, it is @a@ alone, with that trailer
-- on line 3.
heldCommits :: [Term] -> [Commit] -> Maybe (NonEmpty HeldCommit)
heldCommits terms commits =
    nonEmpty
        [ HeldCommit {commit = commit.sha, terms = found}
        | commit <- commits
        , Just found <- [messageTerms terms commit.message]
        ]


-- | What a dry run read of the remote head when @HEAD@ lacks its tip.
data RemoteHeadFacts = RemoteHeadFacts
    { headBehind :: Bool
    -- ^ Whether @HEAD@ is an ancestor of the remote head's tip.
    , baseInRemote :: Bool
    -- ^ Whether the remote head's tip holds the base's tip.
    }
    deriving stock (Eq, Show)


-- | What a dry run's merge-and-push step reads.
data DryRunFacts = DryRunFacts
    { headBranch :: Branch
    -- ^ The head branch, merged as @origin/\<head\>@.
    , base :: Branch
    -- ^ The base branch, merged as @origin/\<base\>@.
    , baseInHead :: Bool
    -- ^ Whether @HEAD@ holds the base's tip.
    , remoteHead :: Maybe RemoteHeadFacts
    -- ^ The remote head's facts; 'Nothing' when @HEAD@ holds its tip.
    }
    deriving stock (Eq, Show)


-- | The merges and the push a dry run would make.
data DryRunPlan = DryRunPlan
    { merges :: [Branch]
    -- ^ The remote branches it would merge, in order.
    , pushes :: Bool
    -- ^ Whether a push would follow; not when the merges would
    -- fast-forward @HEAD@ to the remote head's tip.
    }
    deriving stock (Eq, Show)


-- | The dry run's plan: the remote head's merge when @HEAD@ lacks its
-- tip, then the base's when neither @HEAD@ nor the remote head holds the
-- base's tip; a push unless @HEAD@ is behind the remote head and the
-- remote head holds the base's tip (a fast-forward alone). From @topic@
-- into @main@, @HEAD@ holding neither tip and the remote head not holding
-- the base's, it is the merges @topic@ then @main@, and a push.
dryRunPlan :: DryRunFacts -> DryRunPlan
dryRunPlan facts =
    DryRunPlan
        { merges = [facts.headBranch | isJust facts.remoteHead] <> [facts.base | not facts.baseInHead, not baseInRemote]
        , pushes = not $ maybe False (\remote -> remote.headBehind && remote.baseInRemote) facts.remoteHead
        }
  where
    baseInRemote = maybe False (.baseInRemote) facts.remoteHead


-- | The files among the hunks that some entry's @files@ pattern matches,
-- each once, in the hunks' order: the files whose text at the base's tip
-- a show reads. A path git quoted (a quote, a backslash or a control in
-- its name, 'quotedByGit') is passed over, since no read names the file
-- by its quoted form. From an entry over @\\.hs$@ and hunks in @a.hs@,
-- @b.md@ and @a.hs@ it is @a.hs@.
definitionFiles :: [Definition] -> [Hunk] -> [FilePath]
definitionFiles entries hunks =
    nub [hunk.file | hunk <- hunks, not $ quotedByGit hunk.file, not $ null $ entriesFor entries hunk.file]


-- | What a show read, from which 'baseGained' builds what the base gained.
data GainedFacts = GainedFacts
    { localCommits :: [RangeCommit]
    -- ^ The worktree's commits the remote head lacks.
    , remoteCommits :: [RangeCommit]
    -- ^ The remote head's commits @HEAD@ lacks.
    , baseCommits :: [RangeCommit]
    -- ^ The base's commits @HEAD@ lacks.
    , baseFiles :: [FilePath]
    -- ^ The files the base changed since the merge base.
    , branchFiles :: [FilePath]
    -- ^ The files the branch changed: in @HEAD@ since its merge base with
    -- the base's tip, or in the remote head since the remote head's own
    -- merge base with the base's tip, so a base file an update merge on
    -- the remote head brought in is not the branch's.
    , rulePaths :: Maybe [RulePath]
    -- ^ The profile's @rule-paths@, if it has the key.
    , definitions :: Maybe [Definition]
    -- ^ The profile's @definitions@, if it has the key.
    , hunks :: [Hunk]
    -- ^ The hunks of the diff from the merge base to the base's tip.
    , texts :: Map FilePath Text
    -- ^ The text at the base's tip of each file 'definitionFiles' names.
    }


-- | What the base gained: the commits as read; each file the base
-- changed, marked both sides when the branch changed it too; the rule
-- files among them; and the definitions, each line found once (an added
-- one kept as added), by path then line. A definition is a line the base
-- added, in a file an entry's @files@ matches, that the entry's
-- @pattern@ matches; or, for each hunk of such a file, the nearest line
-- of the base's tip at or above the hunk's first line that a pattern
-- matches. A definition the base removed is not listed: a hunk that only
-- removes lines marks the nearest definition above it as its body
-- changed. From a hunk of @a.hs@ at line 5 adding @  y = 2@, and the tip's
-- line 3 @f ::@ under a pattern @::@, the one definition is line 3, its
-- body changed.
baseGained :: GainedFacts -> BaseGained
baseGained facts =
    BaseGained
        { localCommits = facts.localCommits
        , remoteCommits = facts.remoteCommits
        , baseCommits = facts.baseCommits
        , files = [GainedFile {path, sides = sidesOf path} | path <- facts.baseFiles]
        , ruleFiles = maybe RulePathsUnset (RuleFilesNamed . (`ruleFilesAmong` facts.baseFiles)) facts.rulePaths
        , definitions = maybe DefinitionsUnset (DefinitionsFound . definitionLines) facts.definitions
        }
  where
    branchSet = Set.fromList facts.branchFiles
    sidesOf path = if Set.member path branchSet then BothSides else BaseAlone
    definitionLines entries =
        sortOn (\found -> (found.path, found.lineNumber)) $ firstPerLine $ concatMap (inHunk entries) facts.hunks
    inHunk entries hunk = case entriesFor entries hunk.file of
        [] -> []
        matching -> added matching hunk <> maybe [] pure (above matching hunk)
    added matching hunk =
        [ DefinitionLine {path = hunk.file, lineNumber = line.lineNumber, text = line.text, change = DefinitionAdded}
        | line <- hunk.added
        , matchesAny matching line.text
        ]
    above matching hunk = do
        text <- Map.lookup hunk.file facts.texts
        (lineNumber, line) <-
            listToMaybe $
                reverse
                    [ numbered
                    | numbered@(number, line) <- zip [1 ..] $ T.lines text
                    , number <= hunk.newStart
                    , matchesAny matching line
                    ]
        pure DefinitionLine {path = hunk.file, lineNumber, text = line, change = DefinitionBodyChanged}
    -- The first line found at each place, an added one before the body's.
    firstPerLine = go Set.empty
      where
        go _ [] = []
        go seen (found : rest)
            | Set.member (found.path, found.lineNumber) seen = go seen rest
            | otherwise = found : go (Set.insert (found.path, found.lineNumber) seen) rest
    matchesAny matching line = any (\entry -> patternMatches entry.linePattern line) matching


-- | The entries whose @files@ pattern matches the path.
entriesFor :: [Definition] -> FilePath -> [Definition]
entriesFor entries path = filter (\entry -> patternMatches entry.filePattern $ T.pack path) entries
