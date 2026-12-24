{- | @agent-session-tools pr body@: a pull request's body replaced from
a file only after the pre-checks and read back after
('replacePullBody'), or read from GitHub and saved ('currentBody').
The facts are read in order (the file; the body saved in the state
file; the pull request as GitHub holds it) and the replace decided by
'AgentSessionTools.Pull.Internal.Prechecks.bodyPlan'. The state file
is written after the read-back: a read-back that differs leaves it as
it was (the body an earlier run saved), so the next replace refuses the
pull request's body as moved. The types are "AgentSessionTools.Pull.Types".
-}
module AgentSessionTools.Pull.Body
    ( BodyInput (..)
    , replacePullBody
    , CurrentInput (..)
    , currentBody
    ) where

import Control.Monad.Trans.Except (runExceptT)
import Data.List.NonEmpty (NonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, replaceBody)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls)
import AgentSessionTools.GitHub.Pull (PullRequest (..))
import AgentSessionTools.GitHub.Types (PullNumber, Repository)
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks (BodyFacts (..), BodyPlan (..), bodyPlan)
import AgentSessionTools.Pull.Internal.Read
    ( orFail
    , readBackAgainst
    , readBodyFile
    , readPull
    , readSavedBody
    , saveBody
    , writtenPull
    )
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..))
import AgentSessionTools.Pull.State (pullStateFile)
import AgentSessionTools.Pull.Types (BodyRefusal, PullBodyCurrentReport (..), PullBodyReport (..))
import AgentSessionTools.State (StateDir)


-- | What @body N FILE@ reads, checks and posts.
data BodyInput = BodyInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , bodyFile :: FilePath
    -- ^ The file holding the new body.
    , terms :: [Term]
    -- ^ Every private term: every profile's, and the ones built into the
    -- tool ('AgentSessionTools.Private.heldTerms').
    , stateDir :: StateDir
    -- ^ The state dir, whose @pulls/\<pr\>.json@ holds the body last
    -- read and is where the read-back's body is saved.
    }
    deriving stock (Eq, Show)


-- | Replace the body. The outcomes: every 'BodyRefusal' at once,
-- nothing written (the inner @Left@); 'BodyUnchanged' with nothing sent
-- when the file's body is already GitHub's; 'BodyReplaced' after the
-- post, the read-back (its open state, head, base, title and readiness
-- read before the write, and the body planned) and the save (the inner
-- @Right@); 'ReplaceNotSent' with the request under @--dry-run@; a
-- 'PullError' when a read, the write, the read-back or the state file
-- failed (the outer @Left@).
replacePullBody
    :: (Pulls :> es, PullWrites :> es, Files :> es, Log :> es)
    => BodyInput -> Eff es (Either PullError (Either (NonEmpty BodyRefusal) PullBodyReport))
replacePullBody input = runExceptT $ do
    decoded <- readBodyFile input.bodyFile
    saved <- readSavedBody stateFile
    current <- readPull input.repository input.number
    case bodyPlan input.terms BodyFacts {decoded, saved, current} of
        Left refusals -> pure $ Left refusals
        Right KeepBody -> pure $ Right $ BodyUnchanged input.number
        Right (PostBody body) ->
            orFail PullWriteFailed (replaceBody input.repository input.number body) >>= \case
                NotSent request -> pure $ Right ReplaceNotSent {request}
                -- The reply's pull request is not used: the read-back is read instead.
                Posted _ -> do
                    pull <- readBackAgainst input.repository input.number (expected current body) Nothing
                    saveBody stateFile pull
                    pure $ Right $ BodyReplaced $ writtenPull pull
  where
    stateFile = pullStateFile input.stateDir input.number
    -- What the read-back must show: the pull request as read before
    -- the write (its open state among the fields), with the body
    -- replaced; the write's own reply is not compared (the Nothing above).
    expected current body =
        Expected
            { state = current.state
            , head = Just current.head
            , base = Just current.base
            , title = Just current.title
            , body = Just body
            , readiness = current.readiness
            }


-- | What @body N --current@ reads.
data CurrentInput = CurrentInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , stateDir :: StateDir
    -- ^ The state dir, whose @pulls/\<pr\>.json@ the body is saved to.
    }
    deriving stock (Eq, Show)


-- | Read the body GitHub holds and save it verbatim, so the next
-- @body N FILE@ can detect a body another writer changed since; the
-- report carries it exact. A 'PullError' when the read or the state
-- file failed.
currentBody
    :: (Pulls :> es, Files :> es, Log :> es)
    => CurrentInput -> Eff es (Either PullError PullBodyCurrentReport)
currentBody input = runExceptT $ do
    pull <- readPull input.repository input.number
    saveBody (pullStateFile input.stateDir input.number) pull
    pure PullBodyCurrentReport {number = input.number, body = pull.body}
