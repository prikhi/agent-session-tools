{- | What @mutate@ decides before and during a run, pure: whether a
mutant's file is one the tool may mutate, a regular or executable file
git tracks or an untracked path in the status rows ('inTree'), and what
its kind read on disk makes of it ('sourceStep': read, not in the tree,
or the run's failure); each mutant's pre-check verdict over its file as
read ('mutantRefusals': every refusal at once, else the mutants paired
with their sources, 'ReadyMutant'), joined with the read of the
processes running under the worktree into the run's refusals
('refusalsAtStart'); what the overlay (the checkout's changed files
copied into the worktree) does with one status row given what is on
disk at its path ('overlayStep'), and with a path it would remove given
what is at that path in the worktree ('removalStep'); and the
read-back's difference from what a restore wrote ('restoreReadBack').
-}
module AgentSessionTools.Mutate.Internal.Plan
    ( inTree
    , SourceStep (..)
    , sourceStep
    , Source (..)
    , SourceReading (..)
    , ReadyMutant (..)
    , mutantRefusals
    , refusalsAtStart
    , OverlayStep (..)
    , overlayStep
    , RemovalStep (..)
    , removalStep
    , restoreReadBack
    ) where

import Data.ByteString (ByteString)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Map.Strict (Map)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), FileProblem (..), PathKind (..), isFileKind)
import AgentSessionTools.Git (StatusLetter (..), StatusRow (..), TrackedFile (..), isFile)
import AgentSessionTools.Mutate.Failure
    ( MutantRefusal (..)
    , MutateRefusal (..)
    , RefusalReason (..)
    , RestoreReadBack (..)
    )
import AgentSessionTools.Mutate.Internal.Apply (occurrences)
import AgentSessionTools.Mutate.Types (Mutant (..), MutantName, OverlaySkipReason (..))
import AgentSessionTools.Ps (RunningProcess)


-- | Whether a mutant's file is in the tree: a regular or an executable
-- file git tracks, or a path a status row lists untracked. From a
-- tracked regular file @src/a.hs@, @True@; from a tracked link, a
-- submodule's path or a path in neither list, @False@.
inTree :: [TrackedFile] -> [StatusRow] -> FilePath -> Bool
inTree tracked rows file = any (\entry -> entry.path == file && isFile entry.kind) tracked || any untrackedAt rows
  where
    untrackedAt row = row.index == Untracked && row.path == file


-- | What the pre-checks do with a mutant's file from its kind read on
-- disk: read it as a regular file of that kind, or treat it as not in
-- the tree.
data SourceStep
    = -- | A regular file, plain or executable: read it.
      ReadSource PathKind
    | -- | Not a regular file on disk (another kind, nothing there, or a
      -- path under a file): not in the tree.
      SourceNotRegular
    deriving stock (Eq, Show)


-- | The pre-checks' step for a mutant's file, given what the kind read
-- found at its path in the checkout: a regular file (plain or
-- executable) is read; another kind, a path missing on disk or a path
-- under a file (the disk's wrong-kind answer) is not in the tree; a kind
-- read that failed otherwise is the run's failure. From a plain file,
-- @ReadSource PlainPath@; from a link, @SourceNotRegular@; from a
-- refused read, that failure.
sourceStep :: Either FileFailure PathKind -> Either FileFailure SourceStep
sourceStep = \case
    Right kind
        | isFileKind kind -> Right $ ReadSource kind
        | otherwise -> Right SourceNotRegular
    Left failure
        | failure.problem == Missing -> Right SourceNotRegular
        | failure.problem == WrongKind -> Right SourceNotRegular
        | otherwise -> Left failure


-- | A mutant's file as the pre-checks read it once: its bytes, its kind
-- on disk and its text.
data Source = Source
    { bytes :: ByteString
    -- ^ The file's bytes, which every restore writes back.
    , kind :: PathKind
    -- ^ Plain or executable, which every restore reads back.
    , text :: Text
    -- ^ The bytes as text.
    }
    deriving stock (Eq, Show)


-- | What reading a mutant's file found.
data SourceReading
    = -- | A regular file git tracks or lists untracked, read as text.
      SourceRead Source
    | -- | Not a regular file git tracks or lists untracked.
      SourceNotInTree
    | -- | Not UTF-8: the offset where the bytes stop being UTF-8.
      SourceNotText Int
    deriving stock (Eq, Show)


-- | A mutant that passed every pre-check, with its file's source, so
-- the run never looks the source up again.
data ReadyMutant = ReadyMutant
    { mutant :: Mutant
    -- ^ The mutant.
    , source :: Source
    -- ^ Its file as read.
    }
    deriving stock (Eq, Show)


-- | Every mutant's refusals, in the file's order and, per mutant, in the
-- pre-checks' order (its file not in the tree or not text, else its text
-- empty, absent or not unique; its replacement unchanged; its name
-- repeated), or, with none, each mutant paired with its source; a file
-- the readings lack reads as not in the tree. From one mutant @m@ over
-- @f@ whose source holds its text once, the answer is @Right@ with @m@
-- and that source; from @m@ whose text the source lacks, @Left@ with the
-- one refusal @TextAbsent@ at @f@.
mutantRefusals
    :: NonEmpty Mutant -> Map FilePath SourceReading -> Either (NonEmpty MutantRefusal) (NonEmpty ReadyMutant)
mutantRefusals mutants sources = joined $ fmap verdictOf mutants
  where
    -- Every Left joined, else every Right: a fold that keeps both sides whole.
    joined (first' :| rest) = foldl step (fmap (:| []) first') rest
    step held item = case (held, item) of
        (Left refused, Left more) -> Left $ refused <> more
        (Left refused, Right _) -> Left refused
        (Right _, Left more) -> Left more
        (Right readies, Right ready) -> Right $ readies <> (ready :| [])
    -- One lookup of the file's reading: a source read answers the ready mutant when nothing else refuses
    -- it, and any other reading opens the refusals with its file reason.
    verdictOf mutant = case Map.findWithDefault SourceNotInTree mutant.file sources of
        SourceRead source ->
            maybe (Right ReadyMutant {mutant, source}) (Left . fmap (refusalOf mutant)) $
                nonEmpty $
                    textReasons mutant source.text <> otherReasons mutant
        SourceNotInTree -> Left $ fmap (refusalOf mutant) $ FileNotInTree :| otherReasons mutant
        SourceNotText offset -> Left $ fmap (refusalOf mutant) $ FileNotText offset :| otherReasons mutant
    refusalOf mutant reason = MutantRefusal {mutant = mutant.name, file = mutant.file, reason}
    otherReasons mutant = [TextUnchanged | mutant.from == mutant.to] <> [NameRepeated | repeated mutant.name]
    textReasons mutant text
        | T.null mutant.from = [TextEmpty]
        | otherwise = case occurrences mutant.from text of
            0 -> [TextAbsent]
            1 -> []
            count -> [TextNotUnique count]
    repeated :: MutantName -> Bool
    repeated name = length (NE.filter ((== name) . (.name)) mutants) > 1


-- | Every refusal of a run at once, in order: each mutant's
-- ('mutantRefusals'), then the worktree in use when any process runs
-- under it; with none, the ready mutants. From a mutant whose text the
-- source lacks and one process under the worktree, two refusals, the
-- mutant's first.
refusalsAtStart
    :: NonEmpty Mutant
    -> Map FilePath SourceReading
    -> [RunningProcess]
    -> Either (NonEmpty MutateRefusal) (NonEmpty ReadyMutant)
refusalsAtStart mutants sources processes = case (mutantRefusals mutants sources, nonEmpty processes) of
    (Left refused, inUse) -> Left $ fmap MutantRefused refused `NE.appendList` maybe [] (pure . WorktreeInUse) inUse
    (Right _, Just busy) -> Left $ WorktreeInUse busy :| []
    (Right ready, Nothing) -> Right ready


-- | What the overlay does with one status row's path.
data OverlayStep
    = -- | The checkout's file copied over the worktree's, with its bytes
      -- and permissions.
      CopyOver
    | -- | The path removed from the worktree ('removalStep' decides how,
      -- from what is at the path there).
      RemoveFromWorktree
    | -- | The path left as the worktree's checkout of @HEAD@ has it, and
      -- listed as skipped with why.
      SkipPath OverlaySkipReason
    deriving stock (Eq, Show)


-- | The overlay's step for one status row, given what the kind read found
-- at its path in the checkout: an unmerged row (@U@ in either column) is
-- judged by the disk, whatever its other letter says, since git leaves a
-- version in the tree on a modify/delete conflict: a regular file (plain
-- or executable) is copied, nothing there is removed, another kind is
-- skipped as another kind; else a deleted path (its work tree deleted,
-- or its deletion staged with the work tree unmodified) is removed,
-- whatever is on disk in the checkout; else a regular file is copied,
-- any other kind is skipped as another kind, a path gone since the
-- status read is skipped as gone, and a kind read that failed otherwise
-- is the run's failure. A rename's old path is removed by the caller
-- before this step. From a row modified in the work tree whose path is
-- a plain file, @CopyOver@; from a row deleted in the work tree,
-- @RemoveFromWorktree@; from a row deleted by them (@UD@) whose path is
-- a plain file, @CopyOver@; from a modified link, @SkipPath
-- SkipAnotherKind@.
overlayStep :: StatusRow -> Either FileFailure PathKind -> Either FileFailure OverlayStep
overlayStep row kind
    | unmerged = case kind of
        Right held
            | isFileKind held -> Right CopyOver
            | otherwise -> Right $ SkipPath SkipAnotherKind
        Left failure
            | failure.problem == Missing -> Right RemoveFromWorktree
            | otherwise -> Left failure
    | deletes = Right RemoveFromWorktree
    | otherwise = case kind of
        Right held
            | isFileKind held -> Right CopyOver
            | otherwise -> Right $ SkipPath SkipAnotherKind
        Left failure
            | failure.problem == Missing -> Right $ SkipPath SkipGoneSinceStatusRead
            | otherwise -> Left failure
  where
    unmerged = row.index == Unmerged || row.workTree == Unmerged
    deletes = row.workTree == Deleted || (row.index == Deleted && row.workTree == Unmodified)


-- | What the overlay does with a path it would remove from the worktree.
data RemovalStep
    = -- | The path removed, and read back gone.
      RemovePath
    | -- | The path left as it is in the worktree, and listed as skipped
      -- with why.
      SkipRemoval OverlaySkipReason
    deriving stock (Eq, Show)


-- | The overlay's step for a path it would remove (a deleted path, a
-- rename's old path), given what the kind read found at that path in the
-- worktree: a regular file, a link or nothing there is removed (a path
-- already absent is removed too: the removal finds nothing, reads the
-- path back absent, and is neither a failure nor a skipped line, the
-- reset to @HEAD@ having left it absent, the end state the checkout's);
-- a directory (a staged submodule removal leaves one) is skipped as a
-- directory at a removed path; another kind is skipped as another kind;
-- a kind read that failed otherwise is the run's failure. From a plain
-- file, @RemovePath@; from nothing there, @RemovePath@; from a
-- directory, @SkipRemoval SkipDirectoryAtRemovedPath@.
removalStep :: Either FileFailure PathKind -> Either FileFailure RemovalStep
removalStep = \case
    Right LinkPath -> Right RemovePath
    Right PlainPath -> Right RemovePath
    Right ExecutablePath -> Right RemovePath
    Right DirectoryPath -> Right $ SkipRemoval SkipDirectoryAtRemovedPath
    Right OtherPath -> Right $ SkipRemoval SkipAnotherKind
    Left failure
        | failure.problem == Missing -> Right RemovePath
        | otherwise -> Left failure


-- | The read-back's difference from what the restore wrote, in order: a
-- read that failed, a kind read that failed, other bytes than the
-- source's, another kind than the source's; 'Nothing' when the file is
-- as restored. From the source's own bytes and kind, 'Nothing'; from
-- other bytes, @Just OtherBytes@.
restoreReadBack :: Source -> Either FileFailure ByteString -> Either FileFailure PathKind -> Maybe RestoreReadBack
restoreReadBack source back kind = case (back, kind) of
    (Left failure, _) -> Just $ Unread failure
    (_, Left failure) -> Just $ Unread failure
    (Right bytes, Right held)
        | bytes /= source.bytes -> Just OtherBytes
        | held /= source.kind -> Just OtherKind
        | otherwise -> Nothing
