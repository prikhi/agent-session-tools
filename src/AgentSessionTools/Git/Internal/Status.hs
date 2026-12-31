{- | The rows of @git status@, parsed: a row ('StatusRow') and its two
columns' letters ('StatusLetter'), read from git's letter and back
('statusLetter', 'statusLetterChar'), the rows of @git status
--porcelain=v1 -z@ ('parseStatusRows'), and beside the types which
index letters say a path is staged ('isStagedLetter'), which rows are
unmerged ('isUnmerged') and which are tracked changes ('isTrackedRow').
Pure.
-}
module AgentSessionTools.Git.Internal.Status
    ( StatusRow (..)
    , StatusLetter (..)
    , statusLetter
    , statusLetterChar
    , parseStatusRows
    , isStagedLetter
    , isUnmerged
    , isTrackedRow
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T


-- | One row of @git status@: the two status columns and the path. Its
-- JSON form is the gate record's, which keeps the rows of a dirty tree.
data StatusRow = StatusRow
    { index :: StatusLetter
    -- ^ The first column: the index against @HEAD@.
    , workTree :: StatusLetter
    -- ^ The second column: the work tree against the index.
    , path :: FilePath
    -- ^ The path, relative to the root; for a rename or a copy, the new
    -- one.
    , renamedFrom :: Maybe FilePath
    -- ^ The old path of a rename or a copy.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON StatusRow


instance FromJSON StatusRow


-- | Whether a row is a tracked change: neither untracked nor ignored.
-- From a @ M@ row it is 'True'; from a @??@ row, 'False'.
isTrackedRow :: StatusRow -> Bool
isTrackedRow row = row.index `notElem` [Untracked, Ignored]


-- | A status column's value; the letter is git's (@git-status(1)@, the
-- short format).
data StatusLetter
    = -- | A space.
      Unmodified
    | -- | @M@
      Modified
    | -- | @T@
      TypeChanged
    | -- | @A@
      Added
    | -- | @D@
      Deleted
    | -- | @R@
      Renamed
    | -- | @C@
      Copied
    | -- | @U@
      Unmerged
    | -- | @?@
      Untracked
    | -- | @!@
      Ignored
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON StatusLetter


instance FromJSON StatusLetter


-- | A status column from git's letter; a letter git does not document is
-- refused by name.
statusLetter :: Char -> Either Text StatusLetter
statusLetter = \case
    ' ' -> Right Unmodified
    'M' -> Right Modified
    'T' -> Right TypeChanged
    'A' -> Right Added
    'D' -> Right Deleted
    'R' -> Right Renamed
    'C' -> Right Copied
    'U' -> Right Unmerged
    '?' -> Right Untracked
    '!' -> Right Ignored
    other -> Left $ "not a status letter: " <> T.singleton other


-- | A status column as git's letter: 'statusLetter' read back, so
-- 'Modified' is @M@ and 'Unmodified' a space.
statusLetterChar :: StatusLetter -> Char
statusLetterChar = \case
    Unmodified -> ' '
    Modified -> 'M'
    TypeChanged -> 'T'
    Added -> 'A'
    Deleted -> 'D'
    Renamed -> 'R'
    Copied -> 'C'
    Unmerged -> 'U'
    Untracked -> '?'
    Ignored -> '!'


-- | The rows of @git status --porcelain=v1 -z@, which stands for the
-- design's @--short@: porcelain v1 is the short format frozen against the
-- user's configuration, and @-z@ keeps a path whole, unquoted
-- (@git-status(1)@). Each entry is the two letters, a space and the
-- path, ended by NUL; a rename or copy entry is followed by the old path
-- as its own NUL-ended field. From @ M a.txt\\0R  new.txt\\0old.txt\\0??
-- b\\0@ the rows are @a.txt@ modified in the work tree, @new.txt@ renamed
-- from @old.txt@, and @b@ untracked.
parseStatusRows :: Text -> Either Text [StatusRow]
parseStatusRows raw = go $ filter (not . T.null) $ T.splitOn "\0" raw
  where
    go [] = Right []
    go (entry : rest) = do
        (index, workTree, path) <- fields entry
        if index `elem` [Renamed, Copied] || workTree `elem` [Renamed, Copied]
            then case rest of
                old : rest' -> (StatusRow {index, workTree, path, renamedFrom = Just $ T.unpack old} :) <$> go rest'
                [] -> Left $ "a rename of " <> T.pack path <> " names no old path"
            else (StatusRow {index, workTree, path, renamedFrom = Nothing} :) <$> go rest
    fields entry = case T.unpack $ T.take 3 entry of
        [indexLetter, treeLetter, ' ']
            | T.length entry > 3 ->
                (,,T.unpack (T.drop 3 entry)) <$> statusLetter indexLetter <*> statusLetter treeLetter
        _ -> Left $ "not a status entry: " <> entry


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


-- | Whether a row is unmerged: a @U@ in either column, or @AA@ or @DD@
-- (@git-status(1)@, the short format's unmerged rows). From @UU a@ and
-- @AA a@ it is True; from @MM a@, False.
isUnmerged :: StatusRow -> Bool
isUnmerged row =
    row.index == Unmerged
        || row.workTree == Unmerged
        || (row.index, row.workTree) `elem` [(Added, Added), (Deleted, Deleted)]
