{- | The @transcript@ commands' stop builder: why @usage@ or @turns@
could not find or read a session, in the one stop-line form of
"AgentSessionTools.Render.Stop", with no next command, since the tool
owns no transcript and names none to remove or to run.
"AgentSessionTools.Render" re-exports it.
-}
module AgentSessionTools.Render.Stop.Transcript
    ( transcriptStop
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Profile.Types (ProjectsDir (..))
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Transcript.Failure
    ( TranscriptError (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    , describeTranscriptError
    )
import AgentSessionTools.Transcript.Types (SessionId (..), SessionRef (..))


-- | A transcript command could not find or read the session, for the
-- command (@transcript usage@ or @transcript turns@) under the profile's
-- projects dir: a session id not found names the id, the projects dir
-- as the site; a path not found names the path; a file that could not
-- be read or does not decode names the file, the why the error's own
-- line.
transcriptStop :: Text -> ProjectsDir -> TranscriptError -> Stop
transcriptStop command projectsDir failure =
    Stop {command, what, site, why = describeTranscriptError failure, next = Nothing}
  where
    (what, site) = case failure of
        TranscriptNotFound (ById session) -> ("no session " <> session.unSessionId, T.pack projectsDir.unProjectsDir)
        TranscriptNotFound (ByPath path) -> ("no transcript at the path", T.pack path)
        TranscriptUnreadable unreadable -> case unreadable.problem of
            FileUnreadable _ -> ("a transcript file could not be read", T.pack unreadable.file)
            LineUndecodable _ -> ("a transcript file does not decode", T.pack unreadable.file)
