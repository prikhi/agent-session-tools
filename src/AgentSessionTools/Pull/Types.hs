{- | The @pr@ types: what a write prints after its read-back ('Written');
the report of each command, a closed sum the verdict line and the exit
both read ('PullOpenReport', 'PullReadyReport', 'PullBodyReport',
'PullBodyCurrentReport', 'PullFilesReport', each with its exit function
beside it); why a text may not be posted ('TextRefusal', where it sat:
'TextLocation', 'TextRefusedData') and why each writing command refuses
('OpenRefusal', 'ReadyRefusal', 'BodyRefusal'); the field a read-back
compares ('ReadBackField'); the option sum the command line builds for
@pr body@ ('BodySource'); and the body's size limit ('bodyLimit'). Why
a @pr@ command failed is "AgentSessionTools.Pull.Failure"; the state
file is "AgentSessionTools.Pull.State".
-}
module AgentSessionTools.Pull.Types
    ( -- * The reports
      Written (..)
    , PullOpenReport (..)
    , pullOpenExit
    , PullReadyReport (..)
    , pullReadyExit
    , PullBodyReport (..)
    , pullBodyExit
    , PullBodyCurrentReport (..)
    , pullBodyCurrentExit
    , PullFilesReport (..)
    , pullFilesExit

      -- * The refusals
    , TextRefusal (..)
    , TextLocation (..)
    , TextRefusedData (..)
    , OpenRefusal (..)
    , BranchNotPushedData (..)
    , ReadyRefusal (..)
    , BodyRefusal (..)
    , ReadBackField (..)

      -- * Options and constants
    , BodySource (..)
    , BodyFile (..)
    , bodyLimit
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Pull (PullFile)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Readiness, Sha, Url)
import AgentSessionTools.GitHub.Write (WriteMode, WriteRequest)
import AgentSessionTools.Private (Hit)


-- | What @open@, @ready@ and @body@ print after the read-back, from the
-- pull request as GitHub showed it then; the agent quotes the url and
-- the number.
data Written = Written
    { number :: PullNumber
    -- ^ The pull request's number.
    , readiness :: Readiness
    -- ^ Draft or ready, as read back.
    , headSha :: Sha
    -- ^ The head's commit, as read back.
    , base :: Branch
    -- ^ The branch it merges into, as read back.
    , url :: Url
    -- ^ Its page on the web.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Written


-- | What @pr open@ did.
data PullOpenReport
    = -- | The pull request opened and read back as planned.
      Opened Written
    | -- | Nothing sent, the request it would have sent: @--dry-run@.
      WouldOpen WriteRequest
    deriving stock (Eq, Show, Generic)


instance ToJSON PullOpenReport


-- | A report is done, whatever it holds: a write that did not land as
-- planned is an error, never a report.
pullOpenExit :: PullOpenReport -> Exit
pullOpenExit _ = Done


-- | What @pr ready@ did.
data PullReadyReport
    = -- | The draft marked ready and read back as ready.
      Readied Written
    | -- | Nothing sent, the mutation it would have sent: @--dry-run@.
      WouldReady WriteRequest
    deriving stock (Eq, Show, Generic)


instance ToJSON PullReadyReport


-- | A report is done, whatever it holds.
pullReadyExit :: PullReadyReport -> Exit
pullReadyExit _ = Done


-- | What @pr body N FILE@ did.
data PullBodyReport
    = -- | The body replaced and read back as planned.
      BodyEdited Written
    | -- | The file's body is the pull request's body already: nothing
      -- sent, nothing read back.
      BodyUnchanged PullNumber
    | -- | Nothing sent, the request it would have sent: @--dry-run@.
      WouldEdit WriteRequest
    deriving stock (Eq, Show, Generic)


instance ToJSON PullBodyReport


-- | A report is done, whatever it holds: an unchanged body is no write.
pullBodyExit :: PullBodyReport -> Exit
pullBodyExit _ = Done


-- | What @pr body N --current@ read: the body as GitHub holds it, saved
-- for the next edit's moved-body check.
data PullBodyCurrentReport = PullBodyCurrentReport
    { number :: PullNumber
    -- ^ The pull request's number.
    , body :: Text
    -- ^ The body, exact; the text form prints its lines and counts them.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullBodyCurrentReport


-- | A report is done.
pullBodyCurrentExit :: PullBodyCurrentReport -> Exit
pullBodyCurrentExit _ = Done


-- | What @pr files@ read.
data PullFilesReport = PullFilesReport
    { number :: PullNumber
    -- ^ The pull request's number.
    , files :: [PullFile]
    -- ^ Every file it changes, in GitHub's order, past any page cut.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFilesReport


-- | A report is done.
pullFilesExit :: PullFilesReport -> Exit
pullFilesExit _ = Done


-- | Why a text may not be posted; the pre-checks of @open@ and @body@
-- produce every refusal that holds, in this order.
data TextRefusal
    = -- | A private term is in the text: the hit, with its line number,
      -- the line and the term. The attribution trailer and the
      -- attribution line are terms too, held in code.
      PrivateTermFound Hit
    | -- | The body as sent is longer than 'bodyLimit': its count of
      -- characters.
      BodyTooLong Int
    | -- | A paragraph is wrapped: the numbers of the lines that continue
      -- the line before them, counted from 1.
      WrappedParagraph (NonEmpty Int)
    | -- | The file is not UTF-8: the offset in bytes of the first byte
      -- that is not.
      NotUtf8 Int
    deriving stock (Eq, Show)


-- | Which text a refusal is about.
data TextLocation
    = -- | The title, as @--title@ gave it.
      InTitle
    | -- | The body, as the file gave it.
      InBody
    deriving stock (Eq, Show, Bounded, Enum)


-- | A refused text and where it sat.
data TextRefusedData = TextRefusedData
    { location :: TextLocation
    -- ^ Which text.
    , refusal :: TextRefusal
    -- ^ Why.
    }
    deriving stock (Eq, Show)


-- | Why @pr open@ refused before any write; every refusal of a run is
-- returned at once, in this order.
data OpenRefusal
    = -- | The title or the body may not be posted.
      TextRefused TextRefusedData
    | -- | @HEAD@ is detached: the commit it is at. A pull request opens
      -- from a branch.
      NoCurrentBranch Sha
    | -- | The current branch is not on the remote at @HEAD@: the branch,
      -- and where each side stands.
      BranchNotPushed BranchNotPushedData
    | -- | A pull request is open from the branch into the base already:
      -- its number.
      PullAlreadyOpen PullNumber
    deriving stock (Eq, Show)


-- | The branch, the local head, and the remote's commit of the branch if
-- it has one.
data BranchNotPushedData = BranchNotPushedData
    { branch :: Branch
    -- ^ The current branch.
    , localHead :: Sha
    -- ^ The commit @HEAD@ is at.
    , remoteHead :: Maybe Sha
    -- ^ The commit @origin/<branch>@ is at, as the last push or fetch
    -- left it; 'Nothing' when the remote has no such branch, or it was
    -- never fetched.
    }
    deriving stock (Eq, Show)


-- | Why @pr ready@ refused before any write; the number is the one
-- given.
data ReadyRefusal
    = -- | Not among the signed-in user's open pull requests: not ours,
      -- or not open.
      NotOurs
    | -- | Ours and open, but not a draft.
      NotADraft
    deriving stock (Eq, Show, Bounded, Enum)


-- | Why @pr body N FILE@ refused before any write; every refusal of a
-- run is returned at once, in this order.
data BodyRefusal
    = -- | The file's body may not be posted.
      BodyTextRefused TextRefusal
    | -- | The body GitHub holds is not the one last read: another writer
      -- changed it since.
      BodyMovedSinceRead
    | -- | No body of the pull request was read yet: nothing to compare
      -- GitHub's with.
      BodyNeverRead
    deriving stock (Eq, Show)


-- | The field a read-back compares, in the order the comparison lists
-- them.
data ReadBackField
    = -- | The state, planned open.
      ReadBackState
    | -- | The head branch and its commit.
      ReadBackHead
    | -- | The base branch.
      ReadBackBase
    | -- | The title.
      ReadBackTitle
    | -- | The body, both sides normalised.
      ReadBackBody
    | -- | Draft or ready.
      ReadBackReadiness
    deriving stock (Eq, Show, Bounded, Enum)


-- | Where @pr body@ takes the body from.
data BodySource
    = -- | @FILE@: replace the pull request's body with the file's.
      FromFile BodyFile
    | -- | @--current@: read GitHub's body and save it; nothing posts, so
      -- there is no @--dry-run@.
      CurrentBody
    deriving stock (Eq, Show)


-- | The file a body is replaced from, and whether the edit posts.
data BodyFile = BodyFile
    { path :: FilePath
    -- ^ @FILE@.
    , mode :: WriteMode
    -- ^ Post the edit, or report its request under @--dry-run@.
    }
    deriving stock (Eq, Show)


-- | The most characters a pull request body may have: 65,536. No
-- documentation page states it; the API's own refusal names it (the
-- project's receipt: a body of 89,880 bytes refused), and whether it
-- counts characters or bytes is unsettled, so the pre-check counts
-- characters until a live refusal says bytes.
bodyLimit :: Int
bodyLimit = 65536
