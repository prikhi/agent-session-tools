{- | What @commit@ decides: the plan from the facts read before any
write ('commitPlan': every refusal at once, or the paths to commit, to
stage and to expect removed with them, or nothing to commit), where each
named path sits in the
checkout ('placePath', 'placedPaths') and how a path from the root is
typed from the working directory ('fromDirectory'), the message file's
absolute path ('messagePath'), the paths staged in the status rows
('stagedPaths', by 'AgentSessionTools.Git.isStagedLetter') and those of
them the commit does not hold ('leftStaged'), how a commit reads back otherwise
than planned ('readBackDifferences') and a message's subject
('subjectOf'). Pure.
-}
module AgentSessionTools.Commit.Internal.Plan
    ( CommitFacts (..)
    , CommitPlan (..)
    , PlannedCommit (..)
    , commitPlan
    , placePath
    , placedPaths
    , fromDirectory
    , messagePath
    , stagedPaths
    , leftStaged
    , readBackDifferences
    , subjectOf
    ) where

import Control.Monad (foldM)
import Data.Char (isSpace)
import Data.Either (rights)
import Data.List (isPrefixOf, isSuffixOf, nub)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (isJust, maybeToList)
import Data.Text (Text)
import System.FilePath (isAbsolute, joinPath, splitDirectories, (</>))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Commit.Types
    ( CommitDifference (..)
    , CommitRefusal (..)
    , NothingToCommitData (..)
    , RenameHalfData (..)
    , TermOnLine (..)
    )
import AgentSessionTools.Files (PathKind (..))
import AgentSessionTools.Git
    ( InProgress
    , StatusLetter (..)
    , StatusRow (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , isStagedLetter
    , isUnmerged
    )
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
    , tracked :: [TrackedFile]
    -- ^ Every entry git tracks, from the checkout root, with its kind.
    , inProgress :: Maybe InProgress
    -- ^ The operation in progress that blocks a commit of chosen paths.
    , onDisk :: Map FilePath PathKind
    -- ^ Each placed named path's kind on disk, from the root; a path not
    -- here is not on disk.
    , fromHead :: Maybe [FilePath]
    -- ^ The placed named paths whose work tree differs from @HEAD@, as
    -- 'AgentSessionTools.Git.changedFromHead' reads them; 'Nothing' when
    -- @HEAD@ is unborn.
    }
    deriving stock (Eq, Show)


-- | What @commit@ does once nothing refuses.
data CommitPlan
    = -- | Every named path is unchanged: write nothing. The paths, from the
      -- checkout root, and those of them staged.
      NothingChanged NothingToCommitData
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
    , displaced :: [FilePath]
    -- ^ The entries git holds that a changed named path with something on
    -- disk at it takes out of its index (a removal displaces nothing),
    -- never passed to git: the commit holds their removal.
    }
    deriving stock (Eq, Show)


-- | The plan, or every 'CommitRefusal' at once, in this order: the
-- message's (a message that is not UTF-8 is its only one; else empty,
-- then each private term hit, line by line, over the terms given, which
-- already hold the built-in ones); an operation in progress; then each
-- named path's one refusal, in the order given, a path named twice kept
-- once ('placePath', then the first of: a path given with a closing @/@
-- or @/.@, which names a directory, refused as typed; a removal staged
-- with something at its path; a directory that is no submodule;
-- unmerged; one half of a rename whose other half is not named, unless
-- the named path is the rename's new path and a named path on disk
-- displaces the old one; unknown). A named path that none of the
-- refusals fits and whose work tree equals @HEAD@ is unchanged. From a
-- message @Add a@ and the one path @a@ with the row @?? a@, the plan
-- stages and commits @a@; from the same with no row and @a@ tracked,
-- 'NothingChanged' of @a@; from @a.txt/@ typed in @sub/@,
-- 'PathGivenAsDirectory' of @a.txt/@.
commitPlan :: [Term] -> CommitFacts -> Either (NonEmpty CommitRefusal) CommitPlan
commitPlan terms facts = case (nonEmpty earlier, collect outcomes) of
    (Nothing, Right kept) -> Right $ planOf facts kept
    (Nothing, Left refused) -> Left refused
    (Just found, Right _) -> Left found
    (Just found, Left refused) -> Left $ found <> refused
  where
    earlier = messageRefusals <> map CommitBlocked (maybeToList facts.inProgress)
    messageRefusals = case facts.message of
        NotUtf8At offset -> [MessageNotUtf8 offset]
        Decoded text ->
            [MessageEmpty | T.all isSpace text]
                <> [MessageTermFound TermOnLine {line = hit.line, term = hit.term} | hit <- everyHit terms text]
    -- Each path placed under the root with whether it was given as a
    -- directory, beside its first spelling as typed, repeats dropped.
    placed =
        NE.nubBy (\one other -> placement one == placement other) $
            (\given -> (given, placePath facts.prefix given, givenAsDirectory given)) <$> facts.named
    placement (_, place, asDirectory) = (place, asDirectory)
    outcomes = outcomeOf <$> placed
    outcomeOf = \case
        (_, Left given, _) -> Left $ PathNotUnder given
        (given, Right _, True) -> Left $ PathGivenAsDirectory given
        (_, Right path, False) -> (path,) <$> changeOf placedRoots facts path
    placedRoots = rights [place | (_, place, _) <- NE.toList placed]


-- | Whether a path is given with a closing @/@ or @/.@, which names a
-- directory ('placePath' drops it, so the plan keeps it here). From
-- @a.txt/@ and @x/.@, yes; from @a.txt@, no.
givenAsDirectory :: FilePath -> Bool
givenAsDirectory given = "/" `isSuffixOf` given || "/." `isSuffixOf` given


-- | Every refusal among the outcomes, in order, else every kept value. From
-- @Right 1 :| [Left a, Right 2, Left b]@ it is @Left (a :| [b])@; from
-- @Right 1 :| [Right 2]@, @Right (1 :| [2])@.
collect :: NonEmpty (Either refusal kept) -> Either (NonEmpty refusal) (NonEmpty kept)
collect (outcome :| rest) = case (outcome, nonEmpty rest) of
    (Left refused, Nothing) -> Left $ refused :| []
    (Right kept, Nothing) -> Right $ kept :| []
    (Left refused, Just more) -> Left $ refused :| either NE.toList (const []) (collect more)
    (Right kept, Just more) -> (kept NE.<|) <$> collect more


-- | The writes, from the facts and every named path with its change:
-- nothing when none changed, else the changed ones committed, the
-- untracked among them staged first, and the entries they displace
-- ('displacedBy'); with none changed, the named paths still staged too.
-- From @a@ changed and @t@ unchanged, 'CommitThese' of @a@, nothing
-- staged, @t@ unchanged; from @t@ alone, 'NothingChanged' of @t@; from
-- @t@ alone with the row @MM t@, 'NothingChanged' of @t@, @t@ still
-- staged.
planOf :: CommitFacts -> NonEmpty (FilePath, PathChange) -> CommitPlan
planOf facts kept = case nonEmpty [path | (path, change) <- NE.toList kept, change /= Unchanged] of
    Nothing ->
        NothingChanged
            NothingToCommitData
                { unchanged = fst <$> kept
                , stillStaged = [path | (path, _) <- NE.toList kept, path `elem` stagedPaths facts.rows]
                }
    Just changed ->
        CommitThese
            PlannedCommit
                { paths = changed
                , toStage
                , unchanged = [path | (path, Unchanged) <- NE.toList kept]
                , displaced = displacedBy facts changed
                }
  where
    toStage = [path | (path, ChangedUntracked) <- NE.toList kept]


-- | The entries git holds that the changed named paths take out of its
-- index, which no named path names: a file or a link at a directory of
-- a changed path, and the entries under a changed path, whatever the
-- path's row says (untracked, added, a rename's new path, an
-- intent-to-add). Only a changed path with something on disk at it (a
-- file, a link, or a submodule, the one directory a named path can be)
-- displaces: git's stage of it removes the entries, and a commit by path
-- holds their removal; a removal stages nothing, so it displaces
-- nothing, though its path collides with an entry newly staged. An
-- entry git holds is an index entry, a staged deletion's path or a
-- staged rename's old path. From the changed @f/y@ on disk and @f@
-- tracked, @f@; from the changed file @d@ and @d/x@ and @dx@ tracked,
-- @d/x@; from the removed @d/x@ and @d@ staged, none.
displacedBy :: CommitFacts -> NonEmpty FilePath -> [FilePath]
displacedBy facts changed =
    nub
        [ entry
        | path <- NE.toList changed
        , Map.member path facts.onDisk
        , entry <- heldEntries facts
        , entry `notElem` NE.toList changed
        , collides path entry
        ]


-- | The entries git holds: each index entry, each staged deletion's
-- path and each staged rename's old path, which leaves the index with
-- the rename. From the tracked @a@, the row @D  b@ and the row @R  d@
-- from @c@, @a@, @b@ and @c@.
heldEntries :: CommitFacts -> [FilePath]
heldEntries facts =
    map (.path) facts.tracked
        <> [row.path | row <- facts.rows, row.index == Deleted]
        <> [source | row <- facts.rows, row.index == Renamed, Just source <- [row.renamedFrom]]


-- | Whether a new path and an entry git holds cannot both be in git's
-- index: the entry is at a directory of the path, or under the path.
-- From @f/y@ and @f@, yes; from @d@ and @d/x@, yes; from @fy@ and @f@,
-- no.
collides :: FilePath -> FilePath -> Bool
collides path entry = (entry <> "/") `isPrefixOf` path || (path <> "/") `isPrefixOf` entry


-- | What a named path holds to commit.
data PathChange
    = -- | A change git tracks (staged or not).
      ChangedTracked
    | -- | A file git does not track yet: staged first.
      ChangedUntracked
    | -- | Nothing: its work tree equals @HEAD@ (no row, or a row whose
      -- change was put back).
      Unchanged
    deriving stock (Eq, Show)


-- | A named path's change, or why it is refused, given every named path
-- from the root, the first clause that fits winning: its deletion staged
-- by a row that is not unmerged, with anything at its path (a file, a
-- link, a directory); a directory on disk that git does not track as a
-- submodule; unmerged; one half of a rename whose other half is not
-- named, unless the named path is the rename's new path, a file or a
-- link on disk, and a named path with something on disk collides with
-- the old path ('collides': the new path itself, for a file moved into
-- a directory at its old path or a directory's file moved to its name;
-- or another named path, for a new file under the old path); rows that
-- are all untracked, staged first; a row and a work tree that differs
-- from @HEAD@, changed. On an unborn @HEAD@, a path with a row is changed
-- when something is on disk at it: there is no @HEAD@ version to
-- remove, and a commit by path takes no content from the index. Then a
-- row or a tracked entry, unchanged; else unknown. From the row @??
-- new.txt@, @new.txt@ is 'ChangedUntracked'; from the row @MM a@ with
-- @a@'s work tree equal to @HEAD@, 'Unchanged'; from no row and an
-- untracked @x@, 'PathUnknown'; from the row @D  sub@ and a directory at
-- @sub@, 'RemovalStagedPathOccupied'; from the row @R  f/y@ from @f@ and
-- a file at @f/y@, @f/y@ alone is 'ChangedTracked'; from the row @R  d@
-- from @d/x@, @d/x@ alone is 'RenameHalf' naming @d@.
changeOf :: [FilePath] -> CommitFacts -> FilePath -> Either CommitRefusal PathChange
changeOf namedPaths facts path
    | any stagedDeletion ownRows && isJust kind = Left $ RemovalStagedPathOccupied path
    | kind == Just DirectoryPath && not submodule = Left $ PathIsDirectory path
    | any isUnmerged ownRows = Left $ PathUnmerged path
    | (other : _) <- unnamedHalves =
        Left $ RenameHalf RenameHalfData {named = path, otherFromDirectory = fromDirectory facts.prefix other}
    | not (null ownRows) && all untracked ownRows = Right ChangedUntracked
    | not (null ownRows) && maybe (isJust kind) (path `elem`) facts.fromHead = Right ChangedTracked
    | not (null ownRows) || any ((== path) . (.path)) facts.tracked = Right Unchanged
    | otherwise = Left $ PathUnknown path
  where
    kind = Map.lookup path facts.onDisk
    submodule = any (\entry -> entry.path == path && entry.kind == Submodule) facts.tracked
    ownRows = [row | row <- facts.rows, row.path == path || row.renamedFrom == Just path]
    stagedDeletion row = row.path == path && row.index == Deleted && not (isUnmerged row)
    untracked row = row.index == Untracked
    unnamedHalves =
        [ other
        | row <- ownRows
        , row.index == Renamed || row.workTree == Renamed
        , Just source <- [row.renamedFrom]
        , other <- [if row.path == path then source else row.path]
        , other `notElem` namedPaths
        , not $ row.path == path && fileOrLink && any (displaces other) namedPaths
        ]
    fileOrLink = kind `elem` map Just [PlainPath, ExecutablePath, LinkPath]
    displaces other named' = Map.member named' facts.onDisk && collides named' other


-- | A path as given, relative to the working directory, placed under the
-- checkout root by the working directory's prefix (git's spelling: empty
-- at the root, @sub/@ below it), its components resolved as git resolves
-- a pathspec's (@.@ dropped, @..@ taking the one before it, a closing
-- @/@ or @/.@ dropped here, the plan keeping it apart, by
-- @givenAsDirectory@); 'Left' of the path as given when it is absolute or
-- a @..@ climbs above the root.
-- The root itself is @.@. From the prefix @sub/@, @./a.txt@ is @Right
-- "sub/a.txt"@, @../a.txt@ is @Right "a.txt"@ and @x/../y@ is @Right
-- "sub/y"@; from the prefix @""@, @../a.txt@ and @/w/a.txt@ are 'Left'.
placePath :: FilePath -> FilePath -> Either FilePath FilePath
placePath prefix given
    | isAbsolute given = Left given
    | otherwise = maybe (Left given) (Right . joined) $ foldM step [] $ splitDirectories $ prefix </> given
  where
    step kept = \case
        "." -> Just kept
        ".." -> case kept of
            [] -> Nothing
            _ : up -> Just up
        part -> Just $ part : kept
    joined = \case
        [] -> "."
        parts -> joinPath $ reverse parts


-- | The named paths that 'placePath' places under the root, repeats
-- dropped, in the order given. From the prefix @sub/@ and @a@, @../b@,
-- @/w/c@ and @./a@ they are @sub/a@ and @b@.
placedPaths :: FilePath -> NonEmpty FilePath -> [FilePath]
placedPaths prefix named = rights $ NE.toList $ NE.nub $ placePath prefix <$> named


-- | A path from the checkout root as it is typed from the working
-- directory, by the directory's prefix. From @sub/deep/@, @sub/x@ is
-- @../x@ and @docs/a@ is @../../docs/a@; from @""@, a path is itself.
fromDirectory :: FilePath -> FilePath -> FilePath
fromDirectory prefix path = case apart (splitDirectories prefix) (splitDirectories path) of
    [] -> "."
    parts -> joinPath parts
  where
    -- Past the common start, a .. for each directory of the prefix left,
    -- then the path's own components.
    apart (here : heres) (there : theres)
        | here == there = apart heres theres
    apart heres theres = map (const "..") heres <> theres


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


-- | The paths staged after the commit that it does not hold: the staged
-- ones less the ones the commit holds, a named one of which
-- 'readBackDifferences' reports instead. From the commit holding @a@ and
-- @extra@ and the staged @a@, @b@ and @extra@, @b@.
leftStaged :: [FilePath] -> [FilePath] -> [FilePath]
leftStaged committed = filter (`notElem` committed)


-- | How the commit reads back otherwise than planned, in this order: each
-- planned path the commit does not hold, in the plan's order; each path
-- it holds that was neither planned nor displaced, in git's order; each
-- planned path staged
-- again after the commit, in the plan's order; each private term hit in
-- the message as committed, line by line. From the plan @a@, @b@, a
-- commit holding @b@, @c@, @b@ staged after it and a clean message,
-- @MissingPath "a"@, @NotNamedPath "c"@, then @StagedAfterCommit "b"@.
readBackDifferences :: [Term] -> PlannedCommit -> [FilePath] -> [FilePath] -> Text -> [CommitDifference]
readBackDifferences terms planned committed stagedAfter message =
    [MissingPath path | path <- named, path `notElem` committed]
        <> [NotNamedPath path | path <- committed, path `notElem` named, path `notElem` planned.displaced]
        <> [StagedAfterCommit path | path <- named, path `elem` stagedAfter]
        <> [TermInCommittedMessage TermOnLine {line = hit.line, term = hit.term} | hit <- everyHit terms message]
  where
    named = NE.toList planned.paths


-- | A message's subject: its first line. From @Add a\\n\\nWhy.@ it is
-- @Add a@.
subjectOf :: Text -> Text
subjectOf = T.takeWhile (/= '\n')
