{- | The @transcript@ commands' stop builder: why @usage@ or @turns@
could not find or read a session, in the one stop-line form of
"AgentSessionTools.Render.Stop", whose 'renderStop' folds the @what@,
the @site@ and the @why@ as it folds any echoed text; the stop line
carries no next command, since there is nothing of the tool's to
remove and no step of its own to run again.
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
    , ProjectsPathUnreadData (..)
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
-- profile's projects dir; the why is the error's own line, and the
-- what and the site per error:
--
-- - a session id not found: @no session \<id\>@, the projects dir as
--   the site;
-- - a path not found: @no transcript at the path@, the path;
-- - the projects dir that could not be listed: @the profile's
--   [transcript] projects-dir could not be listed@, the dir;
-- - a path under it that could not be listed or read for its kind: @a
--   path under the profile's [transcript] projects-dir could not be
--   read@, that path;
-- - the subagents dir that could not be listed: @the subagents dir
--   could not be listed@, the dir;
-- - a file of the session: which file it is (@the session's jsonl@,
--   @a subagent's jsonl@, @a subagent's meta file@) and what was wrong
--   (@could not be read@, @holds no record@, @is not UTF-8@, @does not
--   decode@), the path.
--
-- From @transcript usage@ and the id @s@ not found under @/p@ the stop
-- is @no session s@ at @/p@, its why @no s.jsonl in any directory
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
        ProjectsPathUnread unread ->
            ("a path under the profile's [transcript] projects-dir could not be read", T.pack unread.path)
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
