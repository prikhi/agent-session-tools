{- | One pull request's local writes in @pr finish@, after the ticks: the
read just before them, which lists the worktrees again and reads again
the head branch's tip and the base, after every earlier pull request's
writes of the run; the writes it still calls for ('localWritesOf': a
write an earlier pull request made reads as made and is skipped; what the
run's own writes changed is the state this pull request works from, a
tip its base move set proved again and a head its switch moved read
where it is now ('tipToProveAgain', 'stepNowOf'); a fact something other
than the run moved stops this pull request, none of its local writes
made), in
order (each scratch file copied aside and removed, the linked worktree
removed or the main checkout switched, the branch deleted when carried,
the base moved as read again, 'baseMoveOf'); and the run's write log,
every write made so far, which a failure after it names with the @cd@
line. The run that calls it is "AgentSessionTools.Pull.Finish".
-}
module AgentSessionTools.Pull.Finish.LocalWrites
    ( finishOne
    , Context (..)
    , Writing
    , baseReadBy
    , branchReadBy
    , holderBy
    , afterChecks
    , stopWith
    , wrote
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, throwE)
import Control.Monad.Trans.State.Strict (StateT, get, modify')
import Data.Foldable (find, for_, toList)
import Data.Maybe (isJust)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files, copyFile, pathExists, removeFileAnsweringFailure)
import AgentSessionTools.Git (Git, GitWriteExit (..), RangeCommit, StatusRow, isAncestor, isTrackedRow)
import AgentSessionTools.Git.Worktree
    ( GitWorktree
    , Revision (..)
    , Worktree (..)
    , WorktreeList (..)
    , aheadCommits
    , deleteBranch
    , fastForwardBranch
    , listWorktrees
    , moveBranchRef
    , removeWorktree
    , revisionCommit
    , statusWithIgnored
    , switchToBranch
    , switchToNewBranch
    )
import AgentSessionTools.GitHub.Types (Branch, Sha)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Finish.Types
    ( BaseFastForwardData (..)
    , BaseMove (..)
    , BranchProof (..)
    , KeptBy (..)
    , PullFinishEntry (..)
    , PullFinishError (..)
    , PullFinishFailure (..)
    , PullFinishInput (..)
    , PullFinishOutcome (..)
    , PullFinishStep (..)
    , PullFinishWrite (..)
    , ScratchCopies (..)
    , ScratchCopy (..)
    , StepDeclinedData (..)
    , WorktreeStep (..)
    , removedIn
    )
import AgentSessionTools.Pull.Internal.Finish
    ( BaseFacts (..)
    , BaseHolder (..)
    , BaseHolderSource (..)
    , BaseRead (..)
    , BranchFacts (..)
    , CarriedRead (..)
    , FreshFacts (..)
    , HeadRead (..)
    , LocalBaseRead (..)
    , LocalBranchRead (..)
    , LocalWrites (..)
    , SwitchKind (..)
    , WriteNow (..)
    , ancestryOf
    , baseHolderSourceOf
    , baseMoveOf
    , branchProofOf
    , cdAfter
    , keptBy
    , localWritesOf
    , stepNowOf
    , switchOf
    , tipToProveAgain
    )


-- | One pull request's local writes under 'Post', its head commit given,
-- as the read just before them says: none for a failed merge proof; the
-- base's move alone, read again, for a failed branch proof, at the plan
-- or on a tip the run's own base move set ('tipToProveAgain'); else,
-- unless a fact something other than the run moved stops it
-- ('OutcomeMoved'), each scratch file copied and removed, the worktree
-- removed or the main checkout switched, as its step reads now
-- ('stepNowOf'), the branch deleted when carried, each skipped when made
-- already, then the base moved as read again; a write git declines ends
-- the pull request there. Under 'DryRun' the plan as it is.
finishOne
    :: (Git :> es, GitWorktree :> es, Files :> es) => Context -> Sha -> PullFinishEntry -> Writing es PullFinishEntry
finishOne context headCommit entry = case (context.input.mode, entry.outcome) of
    (DryRun, _) -> pure entry
    (Post, OutcomeKept KeptByMergeProof) -> pure entry
    (Post, OutcomeKept KeptByBranchProof) -> do
        listed <- afterChecks context PullFinishWorktreeGitFailed $ listWorktrees mainRoot
        keptBaseMoved context listed entry
    (Post, OutcomePlanned) -> do
        listed <- afterChecks context PullFinishWorktreeGitFailed $ listWorktrees mainRoot
        headTip <- afterChecks context PullFinishWorktreeGitFailed $ revisionCommit mainRoot (LocalBranch entry.head)
        made <- get
        let fresh = FreshFacts {worktrees = listed, headTip, made}
        proved <- provedAgain context headCommit entry fresh
        let stepped = proved {worktree = stepNowOf proved fresh}
        case (proved.outcome, localWritesOf stepped fresh) of
            (OutcomeKept KeptByBranchProof, _) -> keptBaseMoved context listed proved
            (_, Left fact) -> pure entry {outcome = OutcomeMoved fact}
            (_, Right writes) -> do
                based <- withBaseNow context listed Nothing stepped
                writeLocal context writes $ case writes.worktreeStep of
                    WriteDue -> based
                    WriteMadeAlready -> based {copies = Nothing}
    (Post, OutcomeDone) -> pure entry
    (Post, OutcomeDeclined _) -> pure entry
    (Post, OutcomeKeptBaseDeclined _) -> pure entry
    (Post, OutcomeMoved _) -> pure entry
  where
    mainRoot = context.worktrees.main.path


-- | A pull request the branch proof keeps: its base's move alone, read
-- again from the worktrees as listed now, git declining it ending the
-- pull request.
keptBaseMoved
    :: (Git :> es, GitWorktree :> es) => Context -> WorktreeList -> PullFinishEntry -> Writing es PullFinishEntry
keptBaseMoved context listed entry = do
    now <- withBaseNow context listed (Just KeptByBranchProof) entry
    moved <- movedBase context now
    pure now {outcome = either (OutcomeKeptBaseDeclined . (.output)) (const now.outcome) moved}


-- | The entry with its branch proof read again on the tip
-- 'tipToProveAgain' gives, its outcome the one the two proofs then decide
-- ('keptBy': kept by the branch proof, else planned); else the entry as
-- planned.
provedAgain
    :: (Git :> es, GitWorktree :> es)
    => Context
    -> Sha
    -> PullFinishEntry
    -> FreshFacts
    -> Writing es PullFinishEntry
provedAgain context headCommit entry fresh = case tipToProveAgain entry fresh of
    Nothing -> pure entry
    Just tip -> do
        local <- branchReadBy revision ancestor ahead headCommit (Just tip)
        let branchProof = branchProofOf BranchFacts {headSha = headCommit, local}
        pure entry {branchProof, outcome = maybe OutcomePlanned OutcomeKept $ keptBy entry.mergeProof branchProof}
  where
    mainRoot = context.worktrees.main.path
    revision = afterChecks context PullFinishWorktreeGitFailed . revisionCommit mainRoot
    ancestor older newer = afterChecks context PullFinishGitFailed $ isAncestor mainRoot older newer
    ahead older newer = afterChecks context PullFinishWorktreeGitFailed $ aheadCommits mainRoot older newer


-- | A planned pull request's writes that are still due, in order, then
-- the base's move.
writeLocal
    :: (GitWorktree :> es, Files :> es) => Context -> LocalWrites -> PullFinishEntry -> Writing es PullFinishEntry
writeLocal context writes entry = do
    for_ (maybe [] (toList . (.files)) entry.copies) $ copiedAside context
    switchedOrRemoved <- case (writes.worktreeStep, entry.worktree) of
        (WriteMadeAlready, _) -> pure $ Right ()
        (WriteDue, RemoveLinked path) -> made StepRemoveWorktree (WorktreeRemoved path) $ removeWorktree mainRoot path
        (WriteDue, SwitchMain _) ->
            made StepSwitch (MainSwitched entry.base) $ case switchOf entry.baseMove of
                SwitchToNewBase -> switchToNewBranch mainRoot entry.base
                SwitchToLocalBase -> switchToBranch mainRoot entry.base
        (WriteDue, NoWorktree) -> pure $ Right ()
    answerSoFar <- case (switchedOrRemoved, entry.branchProof, writes.deletion) of
        (Right (), BranchCarried _, WriteDue) ->
            made StepDeleteBranch (BranchDeleted entry.head) $ deleteBranch mainRoot entry.head
        (other, _, _) -> pure other
    case answerSoFar of
        Left declined -> pure entry {outcome = OutcomeDeclined declined}
        Right () -> do
            moved <- movedBase context entry
            pure entry {outcome = either OutcomeDeclined (const OutcomeDone) moved}
  where
    mainRoot = context.worktrees.main.path
    made step write action = do
        answer <- afterChecks context PullFinishWorktreeGitFailed action
        case answer of
            WriteTaken -> wrote write >> pure (Right ())
            WriteDeclined output -> pure $ Left StepDeclinedData {step, output}


-- | The entry with its base's move read again, from the worktrees as
-- listed now: the base's tips, and the worktree that has it checked out
-- when it moves ('baseHolderSourceOf', the proof that keeps the pull
-- request given), decided as at the plan ('baseMoveOf').
withBaseNow
    :: (Git :> es, GitWorktree :> es)
    => Context
    -> WorktreeList
    -> Maybe KeptBy
    -> PullFinishEntry
    -> Writing es PullFinishEntry
withBaseNow context listed kept entry = do
    base <- baseReadBy revision ancestor entry.base
    holder <- holderBy status listed entry.base $ baseHolderSourceOf entry.worktree kept
    pure entry {baseMove = baseMoveOf BaseFacts {base, holder}}
  where
    mainRoot = context.worktrees.main.path
    revision = afterChecks context PullFinishWorktreeGitFailed . revisionCommit mainRoot
    ancestor older newer = afterChecks context PullFinishGitFailed $ isAncestor mainRoot older newer
    status = afterChecks context PullFinishWorktreeGitFailed . statusWithIgnored


-- | What was read of @origin/\<base\>@ and of the local base, by the
-- reads given (a revision's commit, and whether the first commit is an
-- ancestor of the second): no remote base; no local one; the local tip
-- against the remote's. From @origin/main@ at @d1@ and @main@ at @d1@ it
-- is @d1@ with the local base at @d1@, an ancestor, unread.
baseReadBy :: (Monad m) => (Revision -> m (Maybe Sha)) -> (Sha -> Sha -> m Bool) -> Branch -> m BaseRead
baseReadBy revision ancestor base = do
    remoteTip <- revision $ RemoteBranch base
    localTip <- revision $ LocalBranch base
    case (remoteTip, localTip) of
        (Nothing, _) -> pure BaseRemoteMissing
        (Just tip, Nothing) -> pure $ BaseRemoteAt tip LocalBaseMissing
        (Just tip, Just at)
            | at == tip -> pure $ BaseRemoteAt tip (LocalBaseAt at $ ancestryOf True)
            | otherwise -> BaseRemoteAt tip . LocalBaseAt at . ancestryOf <$> ancestor at tip


-- | What was read of the local branch named like the head, by the reads
-- given (a revision's commit, whether the first commit is an ancestor of
-- the second, and the commits the second holds that the first lacks),
-- from the pull request's head commit and the branch's tip: no local
-- branch; the head commit not here; carried; ahead, with every commit the
-- head lacks. From the head @c1@ and @topic@ at @c1@, with @c1@ here, it
-- is @topic@ at @c1@, carried.
branchReadBy
    :: (Monad m)
    => (Revision -> m (Maybe Sha))
    -> (Sha -> Sha -> m Bool)
    -> (Sha -> Sha -> m [RangeCommit])
    -> Sha
    -> Maybe Sha
    -> m LocalBranchRead
branchReadBy revision ancestor ahead headCommit = \case
    Nothing -> pure LocalBranchMissing
    Just tip -> do
        headHere <- isJust <$> revision (CommitById headCommit)
        LocalBranchAt tip <$> if headHere then HeadCommitPresent <$> carriedRead tip else pure HeadCommitMissing
  where
    carriedRead tip = do
        carried <- ancestor tip headCommit
        if carried then pure TipCarried else TipAhead <$> ahead headCommit tip


-- | The worktree that has the base checked out when it moves, by the
-- status read given: the main checkout once its switch is made; else the
-- one the worktrees list with the base checked out, with whether it has
-- a tracked change; else none.
holderBy
    :: (Monad m) => (FilePath -> m [StatusRow]) -> WorktreeList -> Branch -> BaseHolderSource -> m (Maybe BaseHolder)
holderBy status listed base = \case
    MainAfterSwitch path -> pure $ Just BaseHolder {path, changed = False}
    HolderAsListed -> case find ((== Just base) . (.branch)) (listed.main : listed.linked) of
        Nothing -> pure Nothing
        Just tree -> do
            rows <- status tree.path
            pure $ Just BaseHolder {path = tree.path, changed = any isTrackedRow rows}


-- | A scratch file copied to its copy, then removed, then read back
-- gone.
copiedAside :: (Files :> es) => Context -> ScratchCopy -> Writing es ()
copiedAside context scratch = do
    afterChecks context PullFinishFileFailed $ copyFile scratch.path scratch.copy
    wrote $ ScratchCopied scratch.copy
    afterChecks context PullFinishFileFailed $ removeFileAnsweringFailure scratch.path
    stayed <- lift $ lift $ pathExists scratch.path
    if stayed then stopWith context $ PullFinishFileStayed scratch.path else wrote $ ScratchRemoved scratch.path


-- | The base's fast-forward, when its move as read again has one: by
-- @git merge --ff-only@ in the worktree that has the base, else its ref
-- moved while it still points at the tip read; git declining it ends the
-- pull request.
movedBase :: (GitWorktree :> es) => Context -> PullFinishEntry -> Writing es (Either StepDeclinedData ())
movedBase context entry = case entry.baseMove of
    BaseFastForward move -> do
        answer <- afterChecks context PullFinishWorktreeGitFailed $ moveOf move entry.base
        case answer of
            WriteTaken -> wrote (BaseMoved entry.base) >> pure (Right ())
            WriteDeclined output -> pure $ Left StepDeclinedData {step = StepMoveBase, output}
    BaseUnchanged _ -> pure $ Right ()
    NoLocalBase -> pure $ Right ()
    BaseDiverged _ -> pure $ Right ()
    BaseHeldByChange _ -> pure $ Right ()
    BaseNotOnRemote -> pure $ Right ()
  where
    mainRoot = context.worktrees.main.path
    moveOf move base = case move.holder of
        Just tree -> fastForwardBranch tree base
        Nothing -> moveBranchRef mainRoot base move.to move.from


-- | What every step after the listing is given: the input and the
-- worktrees.
data Context = Context
    { input :: PullFinishInput
    -- ^ The run's input.
    , worktrees :: WorktreeList
    -- ^ The main checkout and the linked worktrees, as listed at the
    -- run's start.
    }


-- | The run after the pre-checks: the writes made so far, newest first,
-- over the run's error.
type Writing es = StateT [PullFinishWrite] (ExceptT PullFinishError (Eff es))


-- | A read or a write after the pre-checks, lifted into the run's error
-- with every write made so far and the @cd@ line they call for.
afterChecks
    :: (Monad m)
    => Context
    -> (failure -> PullFinishFailure)
    -> m (Either failure a)
    -> StateT [PullFinishWrite] (ExceptT PullFinishError m) a
afterChecks context wrap reading = do
    answered <- lift $ lift reading
    either (stopWith context . wrap) pure answered


-- | Stop the run with the failure, every write made so far and the
-- @cd@ line they call for.
stopWith :: (Monad m) => Context -> PullFinishFailure -> StateT [PullFinishWrite] (ExceptT PullFinishError m) a
stopWith context failure = do
    madeSoFar <- get
    lift $
        throwE
            PullFinishError
                { failure
                , writes = reverse madeSoFar
                , cd = cdAfter context.input.directory context.worktrees.main.path $ removedIn madeSoFar
                }


-- | One more write made.
wrote :: (Monad m) => PullFinishWrite -> StateT [PullFinishWrite] m ()
wrote write = modify' (write :)
