{- | @agent-session-tools commit@: the named paths committed alone, after
the pre-checks, and read back. The facts are read in order: the message
file; the working directory's path under the checkout root; the status
rows, each untracked file listed; the tracked entries; whether a merge
or a cherry-pick is in progress; what is on disk at each named path; and
which named paths differ from @HEAD@. The plan is
'AgentSessionTools.Commit.Internal.Plan.commitPlan', every refusal at
once. Then the untracked named paths are staged, the named paths
committed with the message file, and the commit read back: its paths,
its message (checked for the terms again) and what stays staged. The
types are "AgentSessionTools.Commit.Types".
-}
module AgentSessionTools.Commit
    ( CommitInput (..)
    , commitPaths
    ) where

import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import Data.Bifunctor (first)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Maybe (catMaybes)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Commit.Internal.Plan
    ( CommitFacts (..)
    , CommitPlan (..)
    , PlannedCommit (..)
    , commitPlan
    , leftStaged
    , messagePath
    , placedPaths
    , readBackDifferences
    , stagedPaths
    , subjectOf
    )
import AgentSessionTools.Commit.Types
    ( CommitDeclinedData (..)
    , CommitDiffersData (..)
    , CommitError (..)
    , CommitRefusal
    , CommitReport (..)
    , CommittedData (..)
    , Decline (..)
    , DeclinedWrite (..)
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, pathKind, readBytes)
import AgentSessionTools.Git
    ( Git
    , GitWriteExit (..)
    , changedFromHead
    , commitOnly
    , directoryPrefix
    , headSha
    , messageOfCommit
    , partialCommitBlock
    , pathsOfCommit
    , stagePaths
    , statusRowsEachFile
    , trackedFiles
    )
import AgentSessionTools.Private (Term)
import AgentSessionTools.Text (decodeUtf8Text)


-- | What @commit@ reads, checks and writes.
data CommitInput = CommitInput
    { root :: FilePath
    -- ^ The checkout root, where git runs.
    , directory :: FilePath
    -- ^ The working directory, which the paths and the message file are
    -- relative to.
    , messageFile :: FilePath
    -- ^ The message file, as given.
    , paths :: NonEmpty FilePath
    -- ^ The paths, as given.
    , terms :: [Term]
    -- ^ Every private term: every profile's, and the ones built into the
    -- tool ('AgentSessionTools.Private.heldTerms').
    }
    deriving stock (Eq, Show)


-- | Commit the named paths. The outcomes: every 'CommitRefusal' at once,
-- nothing written (the inner @Left@); a 'CommitReport' (the inner
-- @Right@): 'NothingToCommit' with nothing written, 'NotCommitted' when
-- git declined a write, else 'Committed' or 'CommitDiffers' after the
-- read-back; a 'CommitError' when a read failed, git could not run, or
-- the read-back failed after the commit landed (the outer @Left@).
commitPaths
    :: (Git :> es, Files :> es)
    => CommitInput
    -> Eff es (Either CommitError (Either (NonEmpty CommitRefusal) CommitReport))
commitPaths input = runExceptT $ do
    message <- decodeUtf8Text <$> ExceptT (first MessageFileUnread <$> readBytes file)
    prefix <- orGitFailed $ directoryPrefix input.directory
    rows <- orGitFailed $ statusRowsEachFile input.root
    tracked <- orGitFailed $ trackedFiles input.root
    inProgress <- orGitFailed $ partialCommitBlock input.root
    let placed = placedPaths prefix input.paths
    onDisk <- Map.fromList . catMaybes <$> mapM kindOf placed
    fromHead <- maybe (pure $ Just []) (orGitFailed . changedFromHead input.root) $ nonEmpty placed
    let facts = CommitFacts {message, prefix, named = input.paths, rows, tracked, inProgress, onDisk, fromHead}
    case commitPlan input.terms facts of
        Left refusals -> pure $ Left refusals
        Right (NothingChanged unchanged) -> pure $ Right $ NothingToCommit unchanged
        Right (CommitThese planned) -> Right <$> stageThenCommit planned
  where
    file = messagePath input.directory input.messageFile
    orGitFailed = ExceptT . fmap (first CommitGitFailed)
    orUnreadBack = ExceptT . fmap (first CommitUnreadBack)
    -- What is on disk at a path from the root: its kind; nothing when
    -- nothing is there, or when a file stands where a directory of the
    -- path should be (the stat's not-a-directory); else the error of a
    -- kind the disk would not give.
    kindOf path =
        ExceptT $
            pathKind (input.root </> path) >>= \case
                Right kind -> pure $ Right $ Just (path, kind)
                Left failure
                    | failure.problem == Missing -> pure $ Right Nothing
                    | failure.problem == WrongKind -> pure $ Right Nothing
                    | otherwise -> pure $ Left $ PathUnread failure
    -- The stage of the untracked paths, when there are any, then the
    -- commit.
    stageThenCommit planned = case nonEmpty planned.toStage of
        Nothing -> commitThenReadBack planned
        Just untracked ->
            orGitFailed (stagePaths input.root untracked) >>= \case
                WriteDeclined declined -> pure $ NotCommitted Decline {write = StageDeclined, declined}
                WriteTaken -> commitThenReadBack planned
    commitThenReadBack planned =
        orGitFailed (commitOnly input.root file planned.paths) >>= \case
            WriteDeclined declined ->
                pure $
                    NotCommitted
                        Decline {write = CommitDeclined CommitDeclinedData {stagedByRun = planned.toStage}, declined}
            WriteTaken -> readBack planned
    readBack planned = do
        -- HEAD is read as this run's commit: a commit another session or
        -- person makes in between reads back as a difference.
        sha <- orUnreadBack $ headSha input.root
        holds <- orUnreadBack $ pathsOfCommit input.root sha
        stored <- orUnreadBack $ messageOfCommit input.root sha
        staged <- stagedPaths <$> orUnreadBack (statusRowsEachFile input.root)
        let landed =
                CommittedData
                    { sha
                    , subject = subjectOf stored
                    , paths = holds
                    , unchanged = planned.unchanged
                    , stillStaged = leftStaged planned.paths staged
                    }
        pure $ case nonEmpty $ readBackDifferences input.terms planned holds staged stored of
            Nothing -> Committed landed
            Just differences -> CommitDiffers CommitDiffersData {committed = landed, differences}
