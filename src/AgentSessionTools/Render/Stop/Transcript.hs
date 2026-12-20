{- | The @transcript@ commands' stop builder: why @usage@ or @turns@
could not find or read a session, in the one stop-line form of
"AgentSessionTools.Render.Stop", which folds the what and the site as
echoed lines; the stop line carries no next command, since no file of
the tool's is there to remove or to run again.
"AgentSessionTools.Render" re-exports it.
-}
module AgentSessionTools.Render.Stop.Transcript
    ( transcriptStop
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Profile (ProjectsDir (..))
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Transcript.Failure
    ( ProjectsDirUnlistableData (..)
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
-- projects dir as the site; a path not found names the path; a projects
-- dir that could not be listed names itself; a file that could not be
-- read or does not decode names which of the session's files it is,
-- the path as the site, the why the error's own line. From @transcript
-- usage@ and the id @s@ not found under @/p@ the stop is @no session
-- s@ at @/p@, its why @no s.jsonl in any directory beneath it; check
-- the id, or give the jsonl's path@.
transcriptStop :: Text -> ProjectsDir -> TranscriptError -> Stop
transcriptStop command projectsDir failure =
    Stop {command, what, site, why = describeTranscriptError failure, next = Nothing}
  where
    (what, site) = case failure of
        TranscriptNotFound (ById session) -> ("no session " <> session.unSessionId, T.pack projectsDir.unProjectsDir)
        TranscriptNotFound (ByPath path) -> ("no transcript at the path", T.pack path)
        ProjectsDirUnlistable unlistable ->
            ("the profile's projects-dir could not be listed", T.pack unlistable.dir.unProjectsDir)
        TranscriptUnreadable unreadable ->
            (fileWords unreadable.kind <> problemWords unreadable, T.pack unreadable.path)
    fileWords = \case
        SessionJsonl -> "the session's jsonl"
        SubagentJsonl -> "a subagent's jsonl"
        SubagentMeta -> "a subagent's meta file"
        SubagentsDir -> "the subagents dir"
    problemWords unreadable = case (unreadable.kind, unreadable.problem) of
        (SubagentsDir, FileUnreadable _) -> " could not be listed"
        (_, FileUnreadable _) -> " could not be read"
        (_, NoRecord) -> " holds no record"
        (_, LineNotUtf8 _) -> " is not UTF-8"
        (_, LineUndecodable _) -> " does not decode"
