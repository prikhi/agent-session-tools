{- | The @transcript@ commands' stop builder: why @usage@ or @turns@
could not find or read a session, in the one stop-line form of
"AgentSessionTools.Render.Stop", which folds @what@ and @site@ as it
folds any echoed text; the stop line carries no next command, since
there is nothing of the tool's to remove and no step of its own to run
again. "AgentSessionTools.Render" re-exports it.
-}
module AgentSessionTools.Render.Stop.Transcript
    ( transcriptStop
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Profile (ProjectsDir (..))
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Transcript.Failure
    ( ProjectsDirUnlistedData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptError (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    , describeTranscriptError
    )
import AgentSessionTools.Transcript.Types (SessionId (..), SessionRef (..))


-- | A transcript command could not find or read the session, for the
-- command (@transcript usage@ or @transcript turns@) under the
-- profile's projects dir: a session id not found names the id, the
-- projects dir as the site; a path not found names the path; the
-- projects dir that could not be listed names the profile key whose
-- value it is, the dir as the site; the subagents dir that could not be
-- listed names itself; a file names which of the session's files it is
-- (the session's jsonl, a subagent's jsonl, a subagent's meta file) and
-- what was wrong (could not be read, holds no record, is not UTF-8,
-- does not decode), the path as the site; the why is the error's own
-- line. From @transcript usage@ and the id @s@ not found under @/p@ the
-- stop is @no session s@ at @/p@, its why @no s.jsonl in any directory
-- beneath it; check the id, or give the jsonl's path@.
transcriptStop :: Text -> ProjectsDir -> TranscriptError -> Stop
transcriptStop command projectsDir failure =
    Stop {command, what, site, why = describeTranscriptError failure, next = Nothing}
  where
    (what, site) = case failure of
        TranscriptNotFound (ById session) ->
            ("no session " <> session.unSessionId, T.pack projectsDir.unProjectsDir)
        TranscriptNotFound (ByPath path) -> ("no transcript at the path", T.pack path)
        ProjectsDirUnlisted unlisted ->
            ("the profile's [transcript] projects-dir could not be listed", T.pack unlisted.dir.unProjectsDir)
        SubagentsDirUnlisted unlisted -> ("the subagents dir could not be listed", T.pack unlisted.dir)
        TranscriptUnreadable unreadable ->
            (fileWords unreadable.kind <> problemWords unreadable.problem, T.pack unreadable.path)
    fileWords = \case
        SessionJsonl -> "the session's jsonl"
        SubagentJsonl -> "a subagent's jsonl"
        SubagentMeta -> "a subagent's meta file"
    problemWords = \case
        FileUnreadable _ -> " could not be read"
        NoRecord -> " holds no record"
        LineNotUtf8 _ -> " is not UTF-8"
        LineUndecodable _ -> " does not decode"
