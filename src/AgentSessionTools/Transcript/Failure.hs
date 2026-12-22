{- | Why a @transcript@ command stops: the session not found, the
profile's projects dir or the session's subagents dir not listed, a
path under the projects dir not read, or a file of the session that
could not be read or is not a transcript ('TranscriptError';
'ProjectsDirUnlistedData' and 'SubagentsDirUnlistedData': the dir and
the disk's problem; 'ProjectsPathUnreadData': the path and the
problem; 'TranscriptUnreadableData': the path, which of the session's
files it is ('TranscriptFileKind') and the problem
('TranscriptProblem', 'LineNotUtf8Data', 'LineUndecodableData')), with
its exit function and the why of its stop line beside it. The stop
line carries no next command: no file of the tool's is there to remove
or to run again.
-}
module AgentSessionTools.Transcript.Failure
    ( TranscriptError (..)
    , ProjectsDirUnlistedData (..)
    , ProjectsPathUnreadData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptUnreadableData (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , LineNotUtf8Data (..)
    , LineUndecodableData (..)
    , transcriptErrorExit
    , describeTranscriptError
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileProblem, describeFileProblem)
import AgentSessionTools.Profile.Types (ProjectsDir)
import AgentSessionTools.Text (showText)
import AgentSessionTools.Transcript.Types (SessionId (..), SessionRef (..), jsonlExtension)


-- | Why a transcript command failed.
data TranscriptError
    = -- | No session as named: an id with no @\<id\>.jsonl@ in any
      -- directory beneath the projects dir, or a path with nothing at it.
      TranscriptNotFound SessionRef
    | -- | The profile's projects dir could not be listed, so no id can be
      -- searched under it and no session listed.
      ProjectsDirUnlisted ProjectsDirUnlistedData
    | -- | A path under the projects dir could not be read: a project
      -- dir (a directory under the projects dir, one per session start
      -- directory) could not be listed, or an entry under the projects
      -- dir, or one under a project dir named like a jsonl, could not
      -- be read for its kind; so the sessions there cannot be listed.
      ProjectsPathUnread ProjectsPathUnreadData
    | -- | The session's subagents dir is there and could not be listed,
      -- so no subagent file can be read.
      SubagentsDirUnlisted SubagentsDirUnlistedData
    | -- | A file of the session could not be read, or is not a
      -- transcript.
      TranscriptUnreadable TranscriptUnreadableData
    deriving stock (Eq, Show)


-- | The projects dir and what was wrong.
data ProjectsDirUnlistedData = ProjectsDirUnlistedData
    { dir :: ProjectsDir
    -- ^ The profile's projects dir.
    , problem :: FileProblem
    -- ^ Why the disk refused the listing.
    }
    deriving stock (Eq, Show)


-- | The path under the projects dir and what was wrong.
data ProjectsPathUnreadData = ProjectsPathUnreadData
    { path :: FilePath
    -- ^ The project dir that could not be listed, or the entry, under
    -- the projects dir or under a project dir, whose kind could not be
    -- read.
    , problem :: FileProblem
    -- ^ Why the disk refused the listing or the kind read.
    }
    deriving stock (Eq, Show)


-- | The subagents dir and what was wrong.
data SubagentsDirUnlistedData = SubagentsDirUnlistedData
    { dir :: FilePath
    -- ^ The session's subagents dir, beside its jsonl.
    , problem :: FileProblem
    -- ^ Why the disk refused the listing.
    }
    deriving stock (Eq, Show)


-- | The file and what was wrong.
data TranscriptUnreadableData = TranscriptUnreadableData
    { path :: FilePath
    -- ^ The file that could not be read.
    , kind :: TranscriptFileKind
    -- ^ Which of the session's files it is.
    , problem :: TranscriptProblem
    -- ^ Why.
    }
    deriving stock (Eq, Show)


-- | Which of a session's files a path is.
data TranscriptFileKind
    = -- | The session's own jsonl.
      SessionJsonl
    | -- | A subagent's jsonl under the subagents dir.
      SubagentJsonl
    | -- | A subagent's meta file beside its jsonl.
      SubagentMeta
    deriving stock (Eq, Show, Bounded, Enum)


-- | What was wrong with a file of the session.
data TranscriptProblem
    = -- | The disk refused the read.
      FileUnreadable FileProblem
    | -- | The file holds no record at all: a transcript holds at least
      -- its first.
      NoRecord
    | -- | A line of the file is not UTF-8.
      LineNotUtf8 LineNotUtf8Data
    | -- | A line of the file is not a JSON record.
      LineUndecodable LineUndecodableData
    deriving stock (Eq, Show)


-- | The line that is not UTF-8.
data LineNotUtf8Data = LineNotUtf8Data
    { line :: Int
    -- ^ The line's number, from 1.
    , offset :: Int
    -- ^ The byte offset, from 0, where the line's valid UTF-8 ends.
    }
    deriving stock (Eq, Show)


-- | The line that does not decode.
data LineUndecodableData = LineUndecodableData
    { line :: Int
    -- ^ The line's number, from 1.
    , why :: Text
    -- ^ The decoder's message, echoed.
    }
    deriving stock (Eq, Show)


-- | A session not found is the call's to fix (a file the call names is
-- not there), exit 2; a dir the tool could not list, and a file it
-- could not read or could not decode, are a read it could not make,
-- exit 6.
transcriptErrorExit :: TranscriptError -> Exit
transcriptErrorExit = \case
    TranscriptNotFound _ -> UsageError
    ProjectsDirUnlisted _ -> Unreachable
    ProjectsPathUnread _ -> Unreachable
    SubagentsDirUnlisted _ -> Unreachable
    TranscriptUnreadable _ -> Unreachable


-- | Why, and the next step; the caller names the file or the directory.
-- From a session id @x@ not found it is @no x.jsonl in any directory
-- beneath it; check the id, or give the jsonl's path@; from line 3 not
-- decoding, @line 3 does not decode: \<the decoder's message\>@; from
-- line 2 not UTF-8 past its seventh byte, @line 2 is not UTF-8: its
-- bytes stop being UTF-8 at offset 7@ (the offset in bytes, from 0, as
-- the pull request body's refusal spells it); from a
-- projects dir that is not there, the disk's own line, @it does not
-- exist; check the path@ (the caller names the profile key whose value
-- the path is).
describeTranscriptError :: TranscriptError -> Text
describeTranscriptError = \case
    TranscriptNotFound (ById session) ->
        "no "
            <> session.unSessionId
            <> T.pack jsonlExtension
            <> " in any directory beneath it; check the id, or give the jsonl's path"
    TranscriptNotFound (ByPath _) -> "it does not exist; check the path"
    ProjectsDirUnlisted unlisted -> describeFileProblem unlisted.problem
    ProjectsPathUnread unread -> describeFileProblem unread.problem
    SubagentsDirUnlisted unlisted -> describeFileProblem unlisted.problem
    TranscriptUnreadable unreadable -> case unreadable.problem of
        FileUnreadable problem -> describeFileProblem problem
        NoRecord -> "it holds no record; a transcript holds at least its first line"
        LineNotUtf8 notUtf8 ->
            "line "
                <> showText notUtf8.line
                <> " is not UTF-8: its bytes stop being UTF-8 at offset "
                <> showText notUtf8.offset
        LineUndecodable undecodable ->
            "line " <> showText undecodable.line <> " does not decode: " <> undecodable.why
