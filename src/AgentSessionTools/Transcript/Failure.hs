{- | Why a @transcript@ command stops: the session not found, or a file
of it that could not be read or is not a transcript ('TranscriptError',
with the file and the problem: 'TranscriptUnreadableData',
'TranscriptProblem', 'LineUndecodableData'), with its exit function and
the why of its stop line beside it. No next command: the tool owns no
transcript, so it names none to remove.
-}
module AgentSessionTools.Transcript.Failure
    ( TranscriptError (..)
    , TranscriptUnreadableData (..)
    , TranscriptProblem (..)
    , LineUndecodableData (..)
    , transcriptErrorExit
    , describeTranscriptError
    ) where

import Data.Text (Text)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileProblem, describeFileProblem)
import AgentSessionTools.Text (showText)
import AgentSessionTools.Transcript.Types (SessionId (..), SessionRef (..))


-- | Why a transcript command failed.
data TranscriptError
    = -- | No session as named: an id with no @\<id\>.jsonl@ under any
      -- project dir, or a path with nothing at it.
      TranscriptNotFound SessionRef
    | -- | A file of the session could not be read, or is not a
      -- transcript.
      TranscriptUnreadable TranscriptUnreadableData
    deriving stock (Eq, Show)


-- | The file and what was wrong.
data TranscriptUnreadableData = TranscriptUnreadableData
    { file :: FilePath
    -- ^ The session's jsonl, a subagent's jsonl or meta file, or the
    -- projects dir.
    , problem :: TranscriptProblem
    -- ^ Why.
    }
    deriving stock (Eq, Show)


-- | What was wrong with a file of the session.
data TranscriptProblem
    = -- | The disk refused the read or the listing.
      FileUnreadable FileProblem
    | -- | A line of the file is not a JSON record.
      LineUndecodable LineUndecodableData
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
-- not there); a file the tool could not read, or could not decode, is a
-- read it could not make.
transcriptErrorExit :: TranscriptError -> Exit
transcriptErrorExit = \case
    TranscriptNotFound _ -> UsageError
    TranscriptUnreadable _ -> Unreachable


-- | Why, and the next step; the caller names the file or the directory.
-- From a session id @x@ not found it is @no x.jsonl under any project
-- dir there; check the id, or give the jsonl's path@; from line 3 not
-- decoding, @line 3 does not decode: \<the decoder's message\>@.
describeTranscriptError :: TranscriptError -> Text
describeTranscriptError = \case
    TranscriptNotFound (ById session) ->
        "no " <> session.unSessionId <> ".jsonl under any project dir there; check the id, or give the jsonl's path"
    TranscriptNotFound (ByPath _) -> "it does not exist; check the path"
    TranscriptUnreadable unreadable -> case unreadable.problem of
        FileUnreadable problem -> describeFileProblem problem
        LineUndecodable undecodable ->
            "line " <> showText undecodable.line <> " does not decode: " <> undecodable.why
