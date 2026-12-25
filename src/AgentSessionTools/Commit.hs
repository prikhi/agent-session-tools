{- | @agent-session-tools commit@: the named paths committed alone, after
the pre-checks, and read back. The facts are read in order: the message
file; the working directory's path under the checkout root; the status
rows, each untracked file listed; the tracked paths; whether a merge or
a cherry-pick is in progress. The plan is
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
import Effectful (Eff, (:>))

import AgentSessionTools.Commit.Internal.Plan
    ( CommitFacts (..)
    , CommitPlan (..)
    , PlannedCommit (..)
    , commitPlan
    , messagePath
    , readBackDifferences
    , stagedPaths
    , subjectOf
    )
import AgentSessionTools.Commit.Types
    ( CommitDiffersData (..)
    , CommitError (..)
    , CommitRefusal
    , CommitReport (..)
    , CommittedData (..)
    , GitWrite (..)
    , NotCommittedData (..)
    )
import AgentSessionTools.Files (Files, readBytes)
import AgentSessionTools.Git
    ( Git
    , GitWriteExit (..)
    , TrackedFile (..)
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
    prefix <- before $ directoryPrefix input.directory
    rows <- before $ statusRowsEachFile input.root
    tracked <- map (.path) <$> before (trackedFiles input.root)
    inProgress <- before $ partialCommitBlock input.root
    case commitPlan input.terms CommitFacts {message, prefix, named = input.paths, rows, tracked, inProgress} of
        Left refusals -> pure $ Left refusals
        Right (NothingChanged unchanged) -> pure $ Right $ NothingToCommit unchanged
        Right (CommitThese planned) -> Right <$> staged planned
  where
    file = messagePath input.directory input.messageFile
    before = ExceptT . fmap (first CommitGitFailed)
    after = ExceptT . fmap (first CommitUnreadBack)
    -- The stage of the untracked paths, when there are any, then the
    -- commit.
    staged planned = case nonEmpty planned.toStage of
        Nothing -> committed planned
        Just untracked ->
            before (stagePaths input.root untracked) >>= \case
                WriteDeclined declined ->
                    pure $ NotCommitted NotCommittedData {write = StageWrite, declined, stagedByRun = []}
                WriteTaken -> committed planned
    committed planned =
        before (commitOnly input.root file planned.paths) >>= \case
            WriteDeclined declined ->
                pure $ NotCommitted NotCommittedData {write = CommitWrite, declined, stagedByRun = planned.toStage}
            WriteTaken -> readBack planned
    readBack planned = do
        sha <- after $ headSha input.root
        holds <- after $ pathsOfCommit input.root sha
        stored <- after $ messageOfCommit input.root sha
        rowsAfter <- after $ statusRowsEachFile input.root
        let landed =
                CommittedData
                    { sha
                    , subject = subjectOf stored
                    , paths = holds
                    , unchanged = planned.unchanged
                    , stillStaged = stagedPaths rowsAfter
                    }
        pure $ case nonEmpty $ readBackDifferences input.terms planned.paths holds stored of
            Nothing -> Committed landed
            Just differences -> CommitDiffers CommitDiffersData {committed = landed, differences}
