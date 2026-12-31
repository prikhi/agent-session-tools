{- | What @pr finish@ decides, but its refusals (those are
"AgentSessionTools.Pull.Internal.FinishRefusals"'s): the merge proof
('mergeProofOf'),
the branch proof ('branchProofOf'), the base's move ('baseMoveOf') and
which worktree holds the base when it moves ('baseHolderSourceOf'),
which proof keeps a pull request's local state ('keptBy'), each
worktree's step ('worktreeStepOf'), the scratch copies and the ignored
entries ('scratchCopiesOf'), which switch the main checkout takes
('switchOf'), whether an issue is written and with what body
('issueWriteOf'), what its read-back must hold ('readBackHolds'),
the local writes a pull request still calls for when the run reads its
facts again just before them ('localWritesOf'), the worktree's step and
the head's tip to prove again that the run's own writes left
('stepNowOf', 'tipToProveAgain'), whether the tool's
working directory went with a removed worktree ('cdAfter'), and the
issues a body names after @Part of@ with no @Ticks:@ line
('partOfIssuesWithoutTicks'). Pure; the reads that give the facts are
"AgentSessionTools.Pull.Finish"'s.
-}
module AgentSessionTools.Pull.Internal.Finish
    ( -- * The proofs and the base
      Ancestry (..)
    , ancestryOf
    , MergeFacts (..)
    , RemoteBaseRead (..)
    , CommitRead (..)
    , mergeProofOf
    , BranchFacts (..)
    , LocalBranchRead (..)
    , HeadRead (..)
    , CarriedRead (..)
    , branchProofOf
    , BaseFacts (..)
    , BaseRead (..)
    , LocalBaseRead (..)
    , BaseHolder (..)
    , baseMoveOf
    , BaseHolderSource (..)
    , baseHolderSourceOf
    , keptBy

      -- * The writes
    , worktreeStepOf
    , scratchCopiesOf
    , SwitchKind (..)
    , switchOf
    , issueWriteOf
    , readBackHolds
    , FreshFacts (..)
    , WriteNow (..)
    , LocalWrites (..)
    , localWritesOf
    , stepNowOf
    , tipToProveAgain
    , cdAfter
    , partOfIssuesWithoutTicks
    ) where

import Data.Foldable (find)
import Data.List (isPrefixOf)
import Data.Maybe (isNothing)
import Data.Text (Text)
import System.FilePath (addTrailingPathSeparator, (</>))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Files (isFileKind)
import AgentSessionTools.Git (RangeCommit, StatusLetter (..), StatusRow (..))
import AgentSessionTools.Git.Worktree (Worktree (..), WorktreeList (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Sha)
import AgentSessionTools.Pull.Finish.Types
    ( BaseDivergedData (..)
    , BaseFastForwardData (..)
    , BaseMove (..)
    , BranchAheadData (..)
    , BranchProof (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , MovedFact (..)
    , PartOfWithoutTicks (..)
    , PullFinishEntry (..)
    , PullFinishWrite (..)
    , ScratchCopy (..)
    , Tick (..)
    , TickState (..)
    , TipMovedData (..)
    , WorktreeMovedData (..)
    , WorktreeStep (..)
    , tickedLine
    )
import AgentSessionTools.Pull.Internal.FinishRefusals (HolderFacts (..), LinkedFacts (..), MainFacts (..))
import AgentSessionTools.Pull.Internal.Ticks (TickName (..), linesKeepingReturns, partOfIssues, tickNames, tickedBody)
import AgentSessionTools.ScratchFiles (ScratchFile (..), ScratchPattern, scratchFilesAmong)


-- | Whether one commit is an ancestor of another, as read.
data Ancestry
    = -- | It is the other or one of its ancestors.
      IsAncestor
    | -- | It is not.
      NotAncestor
    deriving stock (Eq, Show)


-- | The ancestry git answered: 'True' is 'IsAncestor'.
ancestryOf :: Bool -> Ancestry
ancestryOf = \case
    True -> IsAncestor
    False -> NotAncestor


-- | What the merge proof reads after the fetch.
data MergeFacts = MergeFacts
    { commit :: Sha
    -- ^ The commit GitHub put on the base.
    , base :: Branch
    -- ^ The base.
    , remote :: RemoteBaseRead
    -- ^ What was read of @origin/\<base\>@ and of the commit against it.
    }


-- | What was read of @origin/\<base\>@ for the merge proof.
data RemoteBaseRead
    = -- | @origin/\<base\>@ is not there.
      RemoteBaseMissing
    | -- | @origin/\<base\>@ at its tip, and what was read of the commit.
      RemoteBaseAt CommitRead


-- | What was read of the merge commit in this clone.
data CommitRead
    = -- | It is not here.
      CommitMissing
    | -- | It is here, read against @origin/\<base\>@.
      CommitPresent Ancestry


-- | The merge proof, the first that fits: no @origin/\<base\>@, the
-- commit not here, on the base, not on it.
mergeProofOf :: MergeFacts -> MergeProof
mergeProofOf facts = case facts.remote of
    RemoteBaseMissing -> MergeUnreadableHere $ NoRemoteBase facts.base
    RemoteBaseAt CommitMissing -> MergeUnreadableHere $ MergeCommitAbsent facts.commit
    RemoteBaseAt (CommitPresent IsAncestor) -> MergeOnBase facts.commit
    RemoteBaseAt (CommitPresent NotAncestor) -> MergeNotOnBase facts.commit


-- | What the branch proof reads after the fetch.
data BranchFacts = BranchFacts
    { headSha :: Sha
    -- ^ The pull request's head commit.
    , local :: LocalBranchRead
    -- ^ What was read of the local branch named like the head.
    }


-- | What was read of the local branch named like the head.
data LocalBranchRead
    = -- | No local branch has the head's name.
      LocalBranchMissing
    | -- | The local branch at its tip, and what was read of the head commit.
      LocalBranchAt Sha HeadRead


-- | What was read of the pull request's head commit in this clone.
data HeadRead
    = -- | It is not here.
      HeadCommitMissing
    | -- | It is here, the local tip read against it.
      HeadCommitPresent CarriedRead


-- | The local tip against the head commit.
data CarriedRead
    = -- | The tip is the head commit or an ancestor of it.
      TipCarried
    | -- | The tip holds commits the head lacks: every one, newest first.
      TipAhead [RangeCommit]


-- | The branch proof, the first that fits: no local branch, the head
-- commit not here, carried, ahead.
branchProofOf :: BranchFacts -> BranchProof
branchProofOf facts = case facts.local of
    LocalBranchMissing -> NoLocalBranch
    LocalBranchAt _ HeadCommitMissing -> BranchUnreadable facts.headSha
    LocalBranchAt tip (HeadCommitPresent TipCarried) -> BranchCarried tip
    LocalBranchAt tip (HeadCommitPresent (TipAhead commits)) -> BranchAhead BranchAheadData {tip, commits}


-- | What the base's move reads after the fetch.
data BaseFacts = BaseFacts
    { base :: BaseRead
    -- ^ What was read of @origin/\<base\>@ and of the local base.
    , holder :: Maybe BaseHolder
    -- ^ The worktree that has the base checked out when it moves.
    }


-- | What was read of @origin/\<base\>@ for the base's move.
data BaseRead
    = -- | @origin/\<base\>@ is not there.
      BaseRemoteMissing
    | -- | @origin/\<base\>@ at its tip, and what was read of the local base.
      BaseRemoteAt Sha LocalBaseRead


-- | What was read of the local base.
data LocalBaseRead
    = -- | There is none.
      LocalBaseMissing
    | -- | It is at its tip, and the tip read against @origin/\<base\>@'s
      -- (an ancestor when the two are one commit).
      LocalBaseAt Sha Ancestry


-- | The worktree that has the base checked out.
data BaseHolder = BaseHolder
    { path :: FilePath
    -- ^ Its root.
    , changed :: Bool
    -- ^ Whether it has a tracked change.
    }


-- | The base's move, the first that fits: no @origin/\<base\>@, no local
-- base, at the remote tip already (whatever its worktree holds, since no
-- move is due), its worktree with a tracked change, a fast-forward,
-- diverged (it has commits @origin/\<base\>@ lacks).
baseMoveOf :: BaseFacts -> BaseMove
baseMoveOf facts = case facts.base of
    BaseRemoteMissing -> BaseNotOnRemote
    BaseRemoteAt _ LocalBaseMissing -> NoLocalBase
    BaseRemoteAt remote (LocalBaseAt local ancestry)
        | local == remote -> BaseUnchanged local
        | Just held <- facts.holder, held.changed -> BaseHeldByChange held.path
        | ancestry == IsAncestor ->
            BaseFastForward BaseFastForwardData {from = local, to = remote, holder = (.path) <$> facts.holder}
        | otherwise -> BaseDiverged BaseDivergedData {local, remote}


-- | Where the worktree that holds the base when it moves is found.
data BaseHolderSource
    = -- | The main checkout at the path, once its switch is made.
      MainAfterSwitch FilePath
    | -- | Whichever worktree has the base checked out now, if any.
      HolderAsListed
    deriving stock (Eq, Show)


-- | Where the base's holder is found: the main checkout when the plan
-- switches it to the base (it holds the head and no proof keeps it); else
-- the worktrees as listed, the main checkout among them only when it has
-- the base checked out already, so a kept head in the main checkout
-- leaves the base to a ref move. From the main checkout @\/w@ switched
-- and no proof keeping it, it is @\/w@ after the switch.
baseHolderSourceOf :: WorktreeStep -> Maybe KeptBy -> BaseHolderSource
baseHolderSourceOf step kept = case (step, kept) of
    (SwitchMain path, Nothing) -> MainAfterSwitch path
    (SwitchMain _, Just _) -> HolderAsListed
    (RemoveLinked _, _) -> HolderAsListed
    (NoWorktree, _) -> HolderAsListed


-- | Which proof keeps a pull request's local state: the merge proof
-- unless the commit is on the base; else the branch proof when the
-- branch is ahead or unreadable; else none.
keptBy :: MergeProof -> BranchProof -> Maybe KeptBy
keptBy merge branch = case merge of
    MergeOnBase _ -> case branch of
        NoLocalBranch -> Nothing
        BranchCarried _ -> Nothing
        BranchAhead _ -> Just KeptByBranchProof
        BranchUnreadable _ -> Just KeptByBranchProof
    MergeNotOnBase _ -> Just KeptByMergeProof
    MergeUnreadableHere _ -> Just KeptByMergeProof


-- | The step for the worktree that holds the head: a linked one removed,
-- the main checkout switched, or none. From a linked worktree at @\/wt@
-- it is its removal.
worktreeStepOf :: HolderFacts -> WorktreeStep
worktreeStepOf = \case
    HeldByLinked facts -> RemoveLinked facts.path
    HeldByMain facts -> SwitchMain facts.path
    HeldByNone -> NoWorktree


-- | A linked worktree's scratch copies, under the copies' dir, and the
-- ignored entries its removal takes uncopied: every untracked file (the
-- pre-checks refused each one no pattern names), and every ignored entry
-- a pattern names whose kind is a plain or an executable file, are
-- copied; the other ignored entries go with the worktree. The main
-- checkout and no worktree copy nothing, since neither is removed. From
-- the untracked @msg.txt@ and the ignored @build\/@ of @\/wt@ under
-- @\/c@ it is @\/wt\/msg.txt@ to @\/c\/msg.txt@, with @build\/@ uncopied.
scratchCopiesOf :: [ScratchPattern] -> FilePath -> HolderFacts -> ([ScratchCopy], [FilePath])
scratchCopiesOf patterns copiesDir = \case
    HeldByLinked facts ->
        let ignoredScratch =
                [ named.path
                | named <- scratchFilesAmong patterns [row.path | row <- facts.rows, row.index == Ignored]
                , maybe False isFileKind (Map.lookup named.path facts.kinds)
                ]
            copied =
                [row.path | row <- facts.rows, row.index == Untracked]
                    <> ignoredScratch
         in ( [ScratchCopy {path = facts.path </> path, copy = copiesDir </> path} | path <- copied]
            , [row.path | row <- facts.rows, row.index == Ignored, row.path `notElem` ignoredScratch]
            )
    HeldByMain _ -> ([], [])
    HeldByNone -> ([], [])


-- | Which switch the main checkout takes to the base.
data SwitchKind
    = -- | To the local base there.
      SwitchToLocalBase
    | -- | To a new local base made at @origin/\<base\>@.
      SwitchToNewBase
    deriving stock (Eq, Show, Bounded, Enum)


-- | The main checkout's switch: to a new base when there is no local
-- one, else to the local base.
switchOf :: BaseMove -> SwitchKind
switchOf = \case
    NoLocalBase -> SwitchToNewBase
    BaseFastForward _ -> SwitchToLocalBase
    BaseUnchanged _ -> SwitchToLocalBase
    BaseDiverged _ -> SwitchToLocalBase
    BaseHeldByChange _ -> SwitchToLocalBase
    BaseNotOnRemote -> SwitchToLocalBase


-- | The body an issue is written with: 'Nothing' when every tick is
-- present already, so nothing is sent; else the body read with every
-- tick applied ('tickedBody'). From one tick of a box not ticked it is
-- the body with that box ticked.
issueWriteOf :: [Tick] -> Text -> Maybe Text
issueWriteOf ticks body
    | all ((== BoxTickedByThisPull) . (.state)) ticks = Nothing
    | otherwise = Just $ tickedBody ticks body


-- | Whether a body read back holds every tick: each tick's ticked line
-- ('tickedLine') at its line number. From a body whose fourth line is
-- the ticked line of a tick on line 4 it is 'True'.
readBackHolds :: [Tick] -> Text -> Bool
readBackHolds ticks body = all holds ticks
  where
    backLines = linesKeepingReturns body
    holds tick = take 1 (drop (tick.lineNumber - 1) backLines) == [tickedLine tick]


-- | What the run reads again just before a pull request's local writes,
-- after every earlier pull request's writes, beside the base, which it
-- reads again too and decides as at the plan ('baseMoveOf').
data FreshFacts = FreshFacts
    { worktrees :: WorktreeList
    -- ^ The main checkout and the linked worktrees, as listed now.
    , headTip :: Maybe Sha
    -- ^ The local branch named like the head, at its tip now, if any.
    , made :: [PullFinishWrite]
    -- ^ The writes the run has made so far, newest first.
    }


-- | Whether a planned write is still to make.
data WriteNow
    = -- | Still to make, or no write of its kind is planned.
      WriteDue
    | -- | Made already, by an earlier pull request of the run: skipped.
      WriteMadeAlready
    deriving stock (Eq, Show, Bounded, Enum)


-- | The local writes a pull request still calls for, beside its base's
-- move.
data LocalWrites = LocalWrites
    { worktreeStep :: WriteNow
    -- ^ The linked worktree's removal or the main checkout's switch.
    , deletion :: WriteNow
    -- ^ The local branch's deletion.
    }
    deriving stock (Eq, Show)


-- | The local writes a planned pull request still calls for, from what
-- the run reads again just before them, else the fact something other
-- than the run moved, the entry's step being the one 'stepNowOf' reads
-- and its branch proof the one read again on 'tipToProveAgain''s tip.
-- The worktree first, the first that fits: the
-- head still checked out where the plan found it, due; checked out
-- nowhere, with the linked worktree gone or the main checkout on the
-- base, made already; else moved. Then the deletion of a carried branch:
-- at the tip the plan read, due; gone, made already; at another tip,
-- moved. From the plan's removal of @\/wt@ on @topic@ and a fresh read
-- with no @\/wt@ and no local @topic@, both are 'WriteMadeAlready'.
localWritesOf :: PullFinishEntry -> FreshFacts -> Either MovedFact LocalWrites
localWritesOf entry fresh = do
    worktreeStep <- worktreeNow
    deletion <- deletionNow
    pure LocalWrites {worktreeStep, deletion}
  where
    headAt = (.path) <$> find ((== Just entry.head) . (.branch)) (fresh.worktrees.main : fresh.worktrees.linked)
    moved planned = Left $ MovedWorktree WorktreeMovedData {head = entry.head, planned, now = headAt}
    worktreeNow = case entry.worktree of
        RemoveLinked path
            | headAt == Just path -> Right WriteDue
            | isNothing headAt, path `notElem` map (.path) fresh.worktrees.linked -> Right WriteMadeAlready
            | otherwise -> moved $ Just path
        SwitchMain path
            | headAt == Just path -> Right WriteDue
            | isNothing headAt, fresh.worktrees.main.branch == Just entry.base -> Right WriteMadeAlready
            | otherwise -> moved $ Just path
        NoWorktree
            | isNothing headAt -> Right WriteDue
            | otherwise -> moved Nothing
    deletionNow = case (entry.branchProof, fresh.headTip) of
        (BranchCarried tip, Just now)
            | now == tip -> Right WriteDue
            | otherwise -> Left $ MovedBranch TipMovedData {branch = entry.head, planned = tip, now}
        (BranchCarried _, Nothing) -> Right WriteMadeAlready
        (NoLocalBranch, _) -> Right WriteDue
        (BranchAhead _, _) -> Right WriteDue
        (BranchUnreadable _, _) -> Right WriteDue


-- | The worktree's step as read now: the plan's, unless the run's own
-- switch of the main checkout moved the head, the first that fits. The
-- plan's switch of the main checkout, the head now in no worktree, the
-- main checkout not on this base and switched by the run: none, since an
-- earlier pull request's switch left the head where it is. The plan's
-- none, the head now in the main checkout, which the run switched to it:
-- the main checkout's switch. Else the plan's. From the plan's none for
-- @stack@, a log holding the main checkout switched to @stack@ and @\/w@
-- on @stack@ now, it is the switch of @\/w@.
stepNowOf :: PullFinishEntry -> FreshFacts -> WorktreeStep
stepNowOf entry fresh = case entry.worktree of
    SwitchMain _
        | isNothing headAt
        , fresh.worktrees.main.branch /= Just entry.base
        , not (null [() | MainSwitched _ <- fresh.made]) ->
            NoWorktree
    NoWorktree
        | headAt == Just fresh.worktrees.main.path
        , MainSwitched entry.head `elem` fresh.made ->
            SwitchMain fresh.worktrees.main.path
    planned -> planned
  where
    headAt = (.path) <$> find ((== Just entry.head) . (.branch)) (fresh.worktrees.main : fresh.worktrees.linked)


-- | The head branch's tip to prove again before a pull request's writes:
-- its tip now, when the plan read it carried at another tip and the run
-- itself moved it (an earlier pull request's base, fast-forwarded or its
-- ref moved); else 'Nothing'. From the plan's @stack@ carried at @b0@, a
-- log holding @stack@ moved and the tip now @d1@, it is @d1@.
tipToProveAgain :: PullFinishEntry -> FreshFacts -> Maybe Sha
tipToProveAgain entry fresh = case (entry.branchProof, fresh.headTip) of
    (BranchCarried planned, Just now)
        | now /= planned, BaseMoved entry.head `elem` fresh.made -> Just now
    _ -> Nothing


-- | The main checkout's root when the working directory (the first path)
-- is a removed worktree or under one; else 'Nothing'. From @\/wt\/sub@,
-- the main checkout @\/w@ and the removed @\/wt@ it is @\/w@; from
-- @\/wt2@ it is 'Nothing'.
cdAfter :: FilePath -> FilePath -> [FilePath] -> Maybe FilePath
cdAfter directory mainRoot removed
    | any inside removed = Just mainRoot
    | otherwise = Nothing
  where
    inside path = directory == path || addTrailingPathSeparator path `isPrefixOf` directory


-- | The issues the pull request's body names after @Part of@ that no
-- @Ticks:@ line of it names, each once. From a body with @Part of #11@
-- and no tick line it is #11.
partOfIssuesWithoutTicks :: PullNumber -> Text -> [PartOfWithoutTicks]
partOfIssuesWithoutTicks pull body =
    [PartOfWithoutTicks {pull, issue} | issue <- partOfIssues body, issue `notElem` map (.issue) (tickNames body)]
