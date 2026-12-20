{- | @agent-session-tools pr body@: a pull request's body replaced from
a file only after the pre-checks and read back after ('replaceBody'),
or read from GitHub and saved ('currentBody'). The facts are read in
order (the file; the saved body; the pull request as GitHub holds it),
the edit decided by 'AgentSessionTools.Pull.Internal.Prechecks.bodyPlan'
with every refusal at once, a body GitHub holds already reported
unchanged with nothing sent, else the edit posted through 'PullWrites'
(which sends nothing under @--dry-run@ and answers the request), then
the pull request read back, compared with the plan and its body saved.
The state is written after the read-back: a read-back that differs
leaves the file as it was, holding the body read before the write,
which the next edit then refuses as moved. The types are
"AgentSessionTools.Pull.Types", the errors "AgentSessionTools.Pull.Failure".
-}
module AgentSessionTools.Pull.Body
    ( BodyInput (..)
    , replaceBody
    , CurrentInput (..)
    , currentBody
    ) where

import Control.Monad.Trans.Except (runExceptT)
import Data.List.NonEmpty (NonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, editBody)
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
    , written
    )
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..))
import AgentSessionTools.Pull.Types (BodyRefusal, PullBodyCurrentReport (..), PullBodyReport (..))


-- | What @body N FILE@ reads, checks and posts.
data BodyInput = BodyInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , bodyFile :: FilePath
    -- ^ The file holding the new body.
    , terms :: [Term]
    -- ^ Every private term, the profiles' and the held ones.
    , stateFile :: FilePath
    -- ^ The state file @pulls/\<pr\>.json@: the body last read, and
    -- where the read-back's body is saved.
    }
    deriving stock (Eq, Show)


-- | Replace the body: the file read, the saved body and the pull request
-- read; every refusal at once ('BodyRefusal'), nothing written; the
-- file's body already GitHub's, 'BodyUnchanged' with nothing sent; else
-- the edit posted, the read-back (compared on the state, the head, the
-- base, the title and the readiness read before the write, and the body
-- planned), the body saved verbatim and 'BodyEdited'; under @--dry-run@,
-- 'WouldEdit' with the request. A 'PullError' when a read, the write,
-- the read-back or the state file failed.
replaceBody
    :: (Pulls :> es, PullWrites :> es, Files :> es, Log :> es)
    => BodyInput -> Eff es (Either PullError (Either (NonEmpty BodyRefusal) PullBodyReport))
replaceBody input = runExceptT $ do
    file <- readBodyFile input.bodyFile
    saved <- readSavedBody input.stateFile
    current <- readPull input.repository input.number
    case bodyPlan input.terms BodyFacts {file, saved, current} of
        Left refusals -> pure $ Left refusals
        Right KeepBody -> pure $ Right $ BodyUnchanged input.number
        Right (PostBody body) ->
            orFail PullWrite (editBody input.repository input.number body) >>= \case
                NotSent request -> pure $ Right $ WouldEdit request
                Posted _ -> do
                    pull <- readBackAgainst input.repository input.number [] $ expected current body
                    saveBody input.stateFile pull
                    pure $ Right $ BodyEdited $ written pull
  where
    -- The plan: the pull request as read before the write, with the
    -- body replaced.
    expected current body =
        Expected
            { head = Just current.head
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
    , stateFile :: FilePath
    -- ^ The state file @pulls/\<pr\>.json@ the body is saved to.
    }
    deriving stock (Eq, Show)


-- | Read the body GitHub holds and save it verbatim, so the next
-- @body N FILE@ can tell a body that moved; the report carries it
-- exact. A 'PullError' when the read or the state file failed.
currentBody :: (Pulls :> es, Files :> es, Log :> es) => CurrentInput -> Eff es (Either PullError PullBodyCurrentReport)
currentBody input = runExceptT $ do
    pull <- readPull input.repository input.number
    saveBody input.stateFile pull
    pure PullBodyCurrentReport {number = input.number, body = pull.body}
