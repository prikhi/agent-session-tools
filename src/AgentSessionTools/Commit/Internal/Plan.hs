{- | What @commit@ decides: the plan from the facts read before any
write ('commitPlan': every refusal at once, or the paths to commit and
to stage, or nothing to commit), where each named path sits in the
checkout ('placePath'), the message file's absolute path
('messagePath'), the paths still staged after the commit
('stagedPaths', by 'isStagedLetter'), how a commit reads back otherwise
than planned ('readBackDifferences') and a message's subject
('subjectOf'). Pure.
-}
module AgentSessionTools.Commit.Internal.Plan
    ( CommitFacts (..)
    , CommitPlan (..)
    , PlannedCommit (..)
    , commitPlan
    , placePath
    , messagePath
    , stagedPaths
    , isStagedLetter
    , readBackDifferences
    , subjectOf
    ) where

import Data.Char (isSpace)
import Data.Either (lefts, rights)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Maybe (maybeToList)
import Data.Text (Text)
import System.FilePath (isAbsolute, normalise, splitDirectories, (</>))

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Commit.Types
    ( CommitDifference (..)
    , CommitRefusal (..)
    , RenameHalfData (..)
    , TermOnLine (..)
    )
import AgentSessionTools.Git (InProgress, StatusLetter (..), StatusRow (..))
import AgentSessionTools.Private (Hit (..), Term, everyHit)
import AgentSessionTools.Text (DecodedText (..))


-- | What @commit@ decides from, read before any write.
data CommitFacts = CommitFacts
    { message :: DecodedText
    -- ^ The message file decoded.
    , prefix :: FilePath
    -- ^ The working directory's path under the checkout root, as git
    -- spells it (empty at the root, @sub/@ below it).
    , named :: NonEmpty FilePath
    -- ^ The paths as given, relative to the working directory.
    , rows :: [StatusRow]
    -- ^ The status rows, each untracked file a row and a staged rename
    -- one row.
    , tracked :: [FilePath]
    -- ^ Every path git tracks, from the checkout root.
    , inProgress :: Maybe InProgress
    -- ^ The operation in progress that blocks a commit of chosen paths.
    }
    deriving stock (Eq, Show)


-- | What @commit@ does once nothing refuses.
data CommitPlan
    = -- | Every named path is unchanged: write nothing. The paths, from the
      -- checkout root.
      NothingChanged (NonEmpty FilePath)
    | -- | Stage, then commit.
      CommitThese PlannedCommit
    deriving stock (Eq, Show)


-- | The writes to make.
data PlannedCommit = PlannedCommit
    { paths :: NonEmpty FilePath
    -- ^ The named paths that have a change, from the checkout root, in
    -- the order given.
    , toStage :: [FilePath]
    -- ^ Of them, the untracked ones, staged before the commit.
    , unchanged :: [FilePath]
    -- ^ The named paths with no change, which no write touches.
    }
    deriving stock (Eq, Show)


-- | The plan, or every 'CommitRefusal' at once, in this order: the
-- message's (a message that is not UTF-8 is its only one; else empty,
-- then each private term hit, line by line, over the terms given, which
-- already hold the built-in ones); an operation in progress; then each
-- named path's one refusal, in the order given, a path named twice kept
-- once ('placePath', then the first of: unmerged, a removal staged with
-- its file on disk, one half of a staged rename whose other half is not
-- named, unknown). A named path git tracks with no row is unchanged,
-- never refused. From a message @Add a@ and the one path @a@ with the
-- row @?? a@, the plan stages and commits @a@; from the same with no
-- row and @a@ tracked, 'NothingChanged' of @a@.
commitPlan :: [Term] -> CommitFacts -> Either (NonEmpty CommitRefusal) CommitPlan
commitPlan terms facts = case (nonEmpty refusals, sequence standings) of
    (Just found, _) -> Left found
    -- A path's refusal is among the refusals above, so this never fits;
    -- it keeps the match total.
    (Nothing, Left refusal) -> Left $ refusal :| []
    (Nothing, Right kept) -> Right $ planOf kept
  where
    refusals = messageRefusals <> map CommitBlocked (maybeToList facts.inProgress) <> lefts (NE.toList standings)
    messageRefusals = case facts.message of
        NotUtf8At offset -> [MessageNotUtf8 offset]
        Decoded text ->
            [MessageEmpty | T.all isSpace text]
                <> [MessageTermFound TermOnLine {line = hit.line, term = hit.term} | hit <- everyHit terms text]
    -- Each path as given, placed under the root, repeats dropped.
    placed = NE.nub $ placePath facts.prefix <$> facts.named
    rootPaths = rights $ NE.toList placed
    standings = either (Left . PathNotUnder) (\path -> (path,) <$> changeOf rootPaths facts path) <$> placed


-- | The writes, from every named path with its change: nothing when
-- none changed, else the changed ones committed, the untracked among
-- them staged first.
planOf :: NonEmpty (FilePath, PathChange) -> CommitPlan
planOf kept = case nonEmpty [path | (path, change) <- NE.toList kept, change /= Unchanged] of
    Nothing -> NothingChanged $ fst <$> kept
    Just changed ->
        CommitThese
            PlannedCommit
                { paths = changed
                , toStage = [path | (path, ChangedUntracked) <- NE.toList kept]
                , unchanged = [path | (path, Unchanged) <- NE.toList kept]
                }


-- | What a named path holds to commit.
data PathChange
    = -- | A change git tracks (staged or not).
      ChangedTracked
    | -- | A file git does not track yet: staged first.
      ChangedUntracked
    | -- | Nothing: git tracks it and it has no row.
      Unchanged
    deriving stock (Eq, Show)


-- | A named path's change, or why it is refused, given every named path
-- from the root, the first clause that fits winning: unmerged; its
-- deletion staged with an untracked file of its name on disk; one half
-- of a staged rename whose other half is not named; a row (staged first
-- when its one row is untracked); no row and tracked, unchanged; no row
-- and untracked, unknown.
changeOf :: [FilePath] -> CommitFacts -> FilePath -> Either CommitRefusal PathChange
changeOf namedPaths facts path
    | any unmerged ownRows = Left $ PathUnmerged path
    | any stagedDeletion ownRows && any untracked ownRows = Left $ RemovalStagedFileOnDisk path
    | (other : _) <- unnamedHalves = Left $ RenameHalf RenameHalfData {named = path, other}
    | not (null ownRows) = Right $ if all untracked ownRows then ChangedUntracked else ChangedTracked
    | path `elem` facts.tracked = Right Unchanged
    | otherwise = Left $ PathUnknown path
  where
    ownRows = [row | row <- facts.rows, row.path == path || row.renamedFrom == Just path]
    unmerged row =
        row.index == Unmerged
            || row.workTree == Unmerged
            || (row.index, row.workTree) `elem` [(Added, Added), (Deleted, Deleted)]
    stagedDeletion row = row.path == path && row.index == Deleted
    untracked row = row.index == Untracked
    unnamedHalves =
        [ other
        | row <- ownRows
        , row.index == Renamed
        , Just source <- [row.renamedFrom]
        , other <- [if row.path == path then source else row.path]
        , other `notElem` namedPaths
        ]


-- | A path as given, relative to the working directory, placed under the
-- checkout root by the working directory's prefix (git's spelling: empty
-- at the root, @sub/@ below it) and normalised; 'Left' of the path as
-- given when it is absolute or holds a @..@ component, since it may lie
-- outside the checkout. From the prefix @sub/@ the path @./a.txt@ is
-- @Right "sub/a.txt"@; from the prefix @""@, @a.txt@ is @Right
-- "a.txt"@; @../a.txt@ and @/w/a.txt@ are 'Left'.
placePath :: FilePath -> FilePath -> Either FilePath FilePath
placePath prefix given
    | isAbsolute given || ".." `elem` splitDirectories given = Left given
    | otherwise = Right $ normalise $ prefix </> given


-- | The message file's absolute path, from the working directory and
-- the path as given: git runs in the checkout root, so a relative path
-- would name another file there. From @/w/sub@ and @msg.txt@ it is
-- @/w/sub/msg.txt@; an absolute path stays as it is.
messagePath :: FilePath -> FilePath -> FilePath
messagePath directory given = directory </> given


-- | The paths staged in the rows: each row whose index column
-- 'isStagedLetter', its path and, for a rename or a copy, its old path.
-- From @M  b.txt@, @R  new.txt@ from @old.txt@ and @?? c.txt@ they are
-- @b.txt@, @new.txt@ and @old.txt@.
stagedPaths :: [StatusRow] -> [FilePath]
stagedPaths rows = concat [row.path : maybeToList row.renamedFrom | row <- rows, isStagedLetter row.index]


-- | Whether an index column says the path is staged: every letter but a
-- space, @?@ and @!@.
isStagedLetter :: StatusLetter -> Bool
isStagedLetter = \case
    Unmodified -> False
    Untracked -> False
    Ignored -> False
    Modified -> True
    TypeChanged -> True
    Added -> True
    Deleted -> True
    Renamed -> True
    Copied -> True
    Unmerged -> True


-- | How the commit reads back otherwise than planned, in this order: each
-- planned path the commit does not hold, in the plan's order; each path
-- it holds that was not planned, in git's order; each private term hit in
-- the message as committed, line by line. From the plan @a@, @b@ and a
-- commit holding @b@, @c@ with a clean message, @MissingPath "a"@ then
-- @NotNamedPath "c"@.
readBackDifferences :: [Term] -> NonEmpty FilePath -> [FilePath] -> Text -> [CommitDifference]
readBackDifferences terms planned committed message =
    [MissingPath path | path <- NE.toList planned, path `notElem` committed]
        <> [NotNamedPath path | path <- committed, path `notElem` NE.toList planned]
        <> [TermInCommittedMessage TermOnLine {line = hit.line, term = hit.term} | hit <- everyHit terms message]


-- | A message's subject: its first line. From @Add a\\n\\nWhy.@ it is
-- @Add a@.
subjectOf :: Text -> Text
subjectOf = T.takeWhile (/= '\n')
