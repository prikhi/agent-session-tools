{- | The @census@ commands' stop builders: why @scripts@ could not walk
its root ('scriptsStops') and why @commands@ could not find or read a
session ('commandsStops'), each in the one stop-line form of
"AgentSessionTools.Render.Stop", whose 'renderStop' folds the @what@,
the @site@ and the @why@ as it folds any echoed text. For a wrapped
transcript error 'commandsStops' returns the stop of 'transcriptStop',
the transcript commands' builder; for profile rows named like a generic
row it returns one stop per such row ('tableProblemStops'). No stop
carries a next command: the fix is outside the tool.
-}
module AgentSessionTools.Render.Stop.Census
    ( scriptsStops
    , commandsStops
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Census.Failure
    ( CommandsError (..)
    , RootSource (..)
    , RootUnreadableData (..)
    , ScriptsError (..)
    , TableProblem (..)
    , describeScriptsError
    , describeTableProblem
    )
import AgentSessionTools.Files (FileFailure (..))
import AgentSessionTools.Profile (ProcedureName (..), ProjectsDir)
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Render.Stop.Transcript (transcriptStop)


-- | @census scripts@ could not walk its root, for the command's text
-- (the @command@ of the stop) and the profile's file. For a @DIR@ not
-- found, the site is @DIR@ and the why says it is not a directory. For
-- a path the disk refused, the what names the root's source (the
-- profile's @[census] notes-root@, or @DIR@) and says whether the root
-- itself or a path under it was refused, the site is that path and the
-- why is the disk's own line. For profile rows named like a generic
-- row, one stop per row, as 'tableProblemStops' builds them.
-- @census scripts /n@ with @/n@ missing prints
-- @agent-session-tools: census scripts: no directory at DIR (/n);
-- nothing is there, or it is not a directory (a symbolic link is not
-- followed); give a directory's path.@
scriptsStops :: Text -> FilePath -> ScriptsError -> NonEmpty Stop
scriptsStops command profileFile failure = case failure of
    DirNotFound dir -> pure $ stop "no directory at DIR" $ T.pack dir
    RootUnreadable unreadable ->
        pure $
            stop
                ( (if unreadable.failure.path == unreadable.root then "" else "a path under ")
                    <> sourceWords unreadable.source
                    <> " could not be read"
                )
                (T.pack unreadable.failure.path)
    ScriptsTableProblem problem -> tableProblemStops command profileFile problem
  where
    stop what site = Stop {command, what, site, why = describeScriptsError failure, next = Nothing}
    sourceWords = \case
        RootFromProfile -> "the profile's [census] notes-root"
        RootFromDir -> "DIR"


-- | @census commands@ could not find or read a session, for the
-- command's text and the profile's file: the same stop the transcript
-- commands print, built from the wrapped transcript error and the
-- profile's projects dir; or, for profile rows named like a generic
-- row, one stop per row, as 'tableProblemStops' builds them. @census
-- commands s@ with @s@ not found under @/p@ prints
-- @agent-session-tools: census commands: no session s (/p); no s.jsonl
-- in any directory beneath it; check the id, or give the jsonl's
-- path.@
commandsStops :: Text -> FilePath -> ProjectsDir -> CommandsError -> NonEmpty Stop
commandsStops command profileFile projectsDir = \case
    TranscriptsUnread transcriptError -> pure $ transcriptStop command projectsDir transcriptError
    CommandsTableProblem problem -> tableProblemStops command profileFile problem


-- | One stop per profile row named like a generic row: the what names
-- the row, the site is the profile's file (the file to edit) and the
-- why says the names are taken. From @ProcedureNamesTaken@ over
-- @git-push@ under @/p/example.toml@ the one stop reads @the
-- [census.procedures] row git-push is named like a generic row or
-- notes-root@ at @/p/example.toml@.
tableProblemStops :: Text -> FilePath -> TableProblem -> NonEmpty Stop
tableProblemStops command profileFile problem = case problem of
    ProcedureNamesTaken names -> stopFor <$> names
  where
    stopFor name =
        Stop
            { command
            , what = "the [census.procedures] row " <> name.unProcedureName <> " is named like " <> likeWhat
            , site = T.pack profileFile
            , why = describeTableProblem problem
            , next = Nothing
            }
    likeWhat = "a generic row or notes-root"
