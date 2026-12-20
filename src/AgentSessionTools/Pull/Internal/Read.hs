{- | The reads, and the one write, the @pr@ commands share, deciding nothing:
each lifted into the command's error ('orFail'); the body file as text
('readBodyFile'), the saved body ('readSavedBody'), one pull request
('readPull'), the read-back after a write ('readBackAgainst': the pull
request read again and compared with what the write expected through
"AgentSessionTools.Pull.Internal.ReadBack", every differing field an
error), the body saved verbatim ('saveBody', the one write) and the
facts a write prints ('writtenPull'). In the commands' layer under the
command's Internal tree, as "AgentSessionTools.Checks.Internal.Read" is
for the @checks@ group.
-}
module AgentSessionTools.Pull.Internal.Read
    ( orFail
    , readBodyFile
    , readSavedBody
    , readPull
    , readBackAgainst
    , saveBody
    , writtenPull
    ) where

import Control.Monad.Trans.Except (ExceptT (..), throwE)
import Data.Bifunctor (first)
import Data.List.NonEmpty (nonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Files (Files, readBytes)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getPull)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullRequest (..))
import AgentSessionTools.GitHub.Types (PullNumber, Readiness, Repository)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks (DecodedBody, decodeBody)
import AgentSessionTools.Pull.Internal.ReadBack (Expected, differingFields)
import AgentSessionTools.Pull.State (SavedBody (..), pullStateCodec)
import AgentSessionTools.Pull.Types (WrittenPull (..))
import AgentSessionTools.State (readState, writeState)


-- | A read lifted into the command's error, wrapped in the constructor
-- given.
orFail :: (Monad m) => (failure -> PullError) -> m (Either failure a) -> ExceptT PullError m a
orFail wrap reading = ExceptT $ first wrap <$> reading


-- | The body file decoded ('DecodedBody': the text, or where it stops
-- being UTF-8, a fact the plan refuses on, so it rides in the value); a
-- file that could not be read is 'PullFileUnread'.
readBodyFile :: (Files :> es) => FilePath -> ExceptT PullError (Eff es) DecodedBody
readBodyFile path = decodeBody <$> orFail PullFileUnread (readBytes path)


-- | The body last read, from the state file; 'Nothing' when there is no
-- file; a file the tool cannot use is 'PullStateUnusable'.
readSavedBody :: (Files :> es) => FilePath -> ExceptT PullError (Eff es) (Maybe SavedBody)
readSavedBody path = orFail PullStateUnusable $ readState path pullStateCodec


-- | One pull request, as GitHub holds it; a read that fails is
-- 'PullReadFailed'.
readPull :: (Pulls :> es) => Repository -> PullNumber -> ExceptT PullError (Eff es) PullRequest
readPull repository number = orFail PullReadFailed $ getPull repository number


-- | The pull request read again after a write and compared with what
-- the write expected and, for a write whose own reply reported a
-- readiness, with that: the fields that differ ('differingFields') are
-- 'ReadBackDiffered'; else the pull request as read.
readBackAgainst
    :: (Pulls :> es)
    => Repository -> PullNumber -> Expected -> Maybe Readiness -> ExceptT PullError (Eff es) PullRequest
readBackAgainst repository number expected answered = do
    pull <- readPull repository number
    case nonEmpty $ differingFields expected answered pull of
        Just fields -> throwE $ ReadBackDiffered fields
        Nothing -> pure pull


-- | Save the pull request's body, verbatim, as the state file
-- ('writeState' logs the path, hence 'Log'); a file the disk refuses
-- is 'PullStateUnusable'.
saveBody :: (Files :> es, Log :> es) => FilePath -> PullRequest -> ExceptT PullError (Eff es) ()
saveBody path pull = orFail PullStateUnusable $ writeState path pullStateCodec SavedBody {body = pull.body}


-- | The facts a write prints, from the pull request as read back: its
-- number, readiness, head commit, base and url. From pull request 7
-- read back ready at commit @a@ into @main@ at @https://github.test/o/r/pull/7@
-- it is @WrittenPull {number = 7, readiness = Ready, headSha = a, base
-- = main, url = https://github.test/o/r/pull/7}@.
writtenPull :: PullRequest -> WrittenPull
writtenPull pull =
    WrittenPull
        { number = pull.number
        , readiness = pull.readiness
        , headSha = pull.head.sha
        , base = pull.base
        , url = pull.url
        }
