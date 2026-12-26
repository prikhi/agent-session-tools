{- | What a @pr@ command line holds as it is read: one record per leaf
('OpenLine', 'ReadyLine', 'BodyLine', 'FilesLine', 'UpdateLine'), each a line so far
(the shared options aside), with a setter per flag or argument.
'bodySource' says where @body@ takes the body from once its line is
whole: the file, or GitHub's body under @--current@. The setters rebuild
each record whole, since the open, ready, body, files and update lines
share field names (@number@, @mode@, @numbers@ among them) and a record
update would be ambiguous.
-}
module AgentSessionTools.Cli.Internal.PullLine
    ( -- * The lines
      OpenLine (..)
    , ReadyLine (..)
    , BodyLine (..)
    , FilesLine (..)
    , UpdateLine (..)

      -- * The setters
    , withTitle
    , withOpenBody
    , withBase
    , withDraft
    , withOpenDryRun
    , readyNumbered
    , withReadyDryRun
    , bodyNumbered
    , withBodyFile
    , withCurrent
    , withBodyDryRun
    , filesNumbered
    , updateNumbered
    , withUpdateDryRun
    , bodySource
    ) where

import AgentSessionTools.GitHub.Pull (Title)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Readiness (..))
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Types (BodyFile (..), BodySource (..))


-- | An @open@ line so far.
data OpenLine = OpenLine
    { title :: Maybe Title
    -- ^ @--title T@, once read.
    , bodyFile :: Maybe FilePath
    -- ^ @--body FILE@, once read.
    , base :: Maybe Branch
    -- ^ @--base B@, once read.
    , readiness :: Readiness
    -- ^ Ready, or a draft once @--draft@ is read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | A @ready@ line so far.
data ReadyLine = ReadyLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | A @body@ line so far.
data BodyLine = BodyLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , file :: Maybe FilePath
    -- ^ @FILE@, once read.
    , current :: Bool
    -- ^ Whether @--current@ was read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | A @files@ line so far: @N@, once read.
newtype FilesLine = FilesLine {number :: Maybe PullNumber}


-- | An @update@ line so far.
data UpdateLine = UpdateLine
    { numbers :: [PullNumber]
    -- ^ The numbers read, in order.
    , mode :: WriteMode
    -- ^ Whether to merge and push, or report under @--dry-run@.
    }


-- | An open line with @--title@ read.
withTitle :: Title -> OpenLine -> OpenLine
withTitle title line =
    OpenLine
        { title = Just title
        , bodyFile = line.bodyFile
        , base = line.base
        , readiness = line.readiness
        , mode = line.mode
        }


-- | An open line with @--body@ read.
withOpenBody :: FilePath -> OpenLine -> OpenLine
withOpenBody bodyFile line =
    OpenLine
        { title = line.title
        , bodyFile = Just bodyFile
        , base = line.base
        , readiness = line.readiness
        , mode = line.mode
        }


-- | An open line with @--base@ read.
withBase :: Branch -> OpenLine -> OpenLine
withBase base line =
    OpenLine
        { title = line.title
        , bodyFile = line.bodyFile
        , base = Just base
        , readiness = line.readiness
        , mode = line.mode
        }


-- | An open line with @--draft@ read.
withDraft :: Bool -> OpenLine -> OpenLine
withDraft on line =
    OpenLine
        { title = line.title
        , bodyFile = line.bodyFile
        , base = line.base
        , readiness = if on then Draft else Ready
        , mode = line.mode
        }


-- | An open line with @--dry-run@ read.
withOpenDryRun :: Bool -> OpenLine -> OpenLine
withOpenDryRun on line =
    OpenLine
        { title = line.title
        , bodyFile = line.bodyFile
        , base = line.base
        , readiness = line.readiness
        , mode = if on then DryRun else Post
        }


-- | A ready line with @N@ read.
readyNumbered :: PullNumber -> ReadyLine -> ReadyLine
readyNumbered number line = ReadyLine {number = Just number, mode = line.mode}


-- | A ready line with @--dry-run@ read.
withReadyDryRun :: Bool -> ReadyLine -> ReadyLine
withReadyDryRun on line = ReadyLine {number = line.number, mode = if on then DryRun else Post}


-- | A body line with @N@ read.
bodyNumbered :: PullNumber -> BodyLine -> BodyLine
bodyNumbered number line =
    BodyLine {number = Just number, file = line.file, current = line.current, mode = line.mode}


-- | A body line with @FILE@ read.
withBodyFile :: FilePath -> BodyLine -> BodyLine
withBodyFile file line = BodyLine {number = line.number, file = Just file, current = line.current, mode = line.mode}


-- | A body line with @--current@ read.
withCurrent :: Bool -> BodyLine -> BodyLine
withCurrent on line = BodyLine {number = line.number, file = line.file, current = on, mode = line.mode}


-- | A body line with @--dry-run@ read.
withBodyDryRun :: Bool -> BodyLine -> BodyLine
withBodyDryRun on line =
    BodyLine {number = line.number, file = line.file, current = line.current, mode = if on then DryRun else Post}


-- | A files line with @N@ read.
filesNumbered :: PullNumber -> FilesLine -> FilesLine
filesNumbered number _ = FilesLine {number = Just number}


-- | An update line with one more @N@ read.
updateNumbered :: PullNumber -> UpdateLine -> UpdateLine
updateNumbered number line = UpdateLine {numbers = line.numbers <> [number], mode = line.mode}


-- | An update line with @--dry-run@ set or cleared.
withUpdateDryRun :: Bool -> UpdateLine -> UpdateLine
withUpdateDryRun on line = UpdateLine {numbers = line.numbers, mode = if on then DryRun else Post}


-- | Where @body@ takes the body from, by its line: the file, or GitHub's
-- body under @--current@; a line that says both or neither is refused
-- naming the fault, as is @--current@ with @--dry-run@, since
-- @--current@ posts nothing and there is nothing to run dry.
bodySource :: BodyLine -> Either String BodySource
bodySource line = case (line.file, line.current, line.mode) of
    (Just path, False, mode) -> Right $ FromFile BodyFile {path, mode}
    (Nothing, True, Post) -> Right CurrentBody
    (Nothing, True, DryRun) -> Left "--current posts nothing: drop --dry-run"
    (Just _, True, _) -> Left "give FILE or --current, not both"
    (Nothing, False, _) -> Left "give FILE, the file holding the new body, or --current"
