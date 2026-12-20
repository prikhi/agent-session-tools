{- | The reads the @pr@ commands share, each lifted into the command's
error ('orFail') and deciding nothing: the body file as text
('readBodyFile'), the saved body ('readSavedBody'), one pull request
('readPull'), the read-back after a write ('readBackAgainst': the pull
request read again and compared with the plan through
"AgentSessionTools.Pull.Internal.ReadBack", every differing field an
error), the body saved verbatim ('saveBody') and the facts a write
prints ('written'). In the commands' layer under the command's Internal
tree, as the checks' shared reads are.
-}
module AgentSessionTools.Pull.Internal.Read
    ( orFail
    , readBodyFile
    , readSavedBody
    , readPull
    , readBackAgainst
    , saveBody
    , written
    ) where

import Control.Monad.Trans.Except (ExceptT (..), throwE)
import Data.Bifunctor (first)
import Data.List (nub)
import Data.List.NonEmpty (nonEmpty)
import Data.Text (Text)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files, readBytes)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getPull)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullRequest (..))
import AgentSessionTools.GitHub.Types (PullNumber, Repository)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks (decodeBody)
import AgentSessionTools.Pull.Internal.ReadBack (Expected, differingFields)
import AgentSessionTools.Pull.State (SavedBody (..), pullStateCodec)
import AgentSessionTools.Pull.Types (ReadBackField, Written (..))
import AgentSessionTools.State (readState, writeState)


-- | A read lifted into the command's error, wrapped in the constructor
-- given.
orFail :: (Monad m) => (failure -> PullError) -> m (Either failure a) -> ExceptT PullError m a
orFail wrap reading = ExceptT $ first wrap <$> reading


-- | The body file as text, or the offset where it stops being UTF-8; a
-- file that could not be read is 'PullFileUnread'.
readBodyFile :: (Files :> es) => FilePath -> ExceptT PullError (Eff es) (Either Int Text)
readBodyFile path = decodeBody <$> orFail PullFileUnread (readBytes path)


-- | The body last read, from the state file; 'Nothing' when there is no
-- file; a file the tool cannot use is 'PullStateUnusable'.
readSavedBody :: (Files :> es) => FilePath -> ExceptT PullError (Eff es) (Maybe SavedBody)
readSavedBody path = orFail PullStateUnusable $ readState path pullStateCodec


-- | One pull request, as GitHub holds it; a read that fails is
-- 'PullRead'.
readPull :: (Pulls :> es) => Repository -> PullNumber -> ExceptT PullError (Eff es) PullRequest
readPull repository number = orFail PullRead $ getPull repository number


-- | The pull request read again after a write and compared with the
-- plan: the fields that differ, after any the caller knew to differ
-- before the read (the mutation's own answer, say), each once, are
-- 'ReadBackMismatch'; else the pull request as read.
readBackAgainst
    :: (Pulls :> es)
    => Repository -> PullNumber -> [ReadBackField] -> Expected -> ExceptT PullError (Eff es) PullRequest
readBackAgainst repository number known expected = do
    pull <- readPull repository number
    case nonEmpty $ nub $ differingFields expected pull <> known of
        Just fields -> throwE $ ReadBackMismatch fields
        Nothing -> pure pull


-- | Save the pull request's body, verbatim, as the state file; a file
-- the disk refuses is 'PullStateUnusable'.
saveBody :: (Files :> es, Log :> es) => FilePath -> PullRequest -> ExceptT PullError (Eff es) ()
saveBody path pull = orFail PullStateUnusable $ writeState path pullStateCodec SavedBody {body = pull.body}


-- | What a write prints, from the pull request as read back.
written :: PullRequest -> Written
written pull =
    Written
        { number = pull.number
        , readiness = pull.readiness
        , headSha = pull.head.sha
        , base = pull.base
        , url = pull.url
        }
