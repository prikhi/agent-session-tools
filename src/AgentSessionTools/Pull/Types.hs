{- | The @pr@ types: what a write prints after its read-back
('WrittenPull'); the report of each command, a closed sum that the
verdict line (the text form's first line) and the exit both read, each
with its exit function beside it; why a text may not be posted
('TextRefusal', with where it sat) and why each writing command refuses
('OpenRefusal', 'ReadyRefusal', 'BodyRefusal'), each with its exit
function beside it: a refusal is found before any write, exit 3, where
a failure ("AgentSessionTools.Pull.Failure") is a read, a write or a
read-back that did not go through, and the stop line, the one stderr
line of either, is "AgentSessionTools.Render.Stop.Pull"'s; the field a
read-back compares ('ReadBackField'); the option sum the command line
builds for @pr body@ ('BodySource'); the constants.
-}
module AgentSessionTools.Pull.Types
    ( -- * The reports
      WrittenPull (..)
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
    , pullOpenRefusalExit
    , BranchNotPushedData (..)
    , PullAlreadyOpenData (..)
    , SavedBodyStanding (..)
    , ReadyRefusal (..)
    , pullReadyRefusalExit
    , BodyRefusal (..)
    , pullBodyRefusalExit

      -- * The read-back
    , ReadBackField (..)
    , readBackFieldName

      -- * Options and constants
    , BodySource (..)
    , BodyFile (..)
    , bodyLimit
    , currentBodyShown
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
import AgentSessionTools.ScratchFiles (ScratchFile)


-- | The pull request as GitHub showed it after a write, in the facts
-- every write's verdict prints.
data WrittenPull = WrittenPull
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


instance ToJSON WrittenPull


-- | What @pr open@ did.
data PullOpenReport
    = -- | The pull request opened and read back as planned.
      Opened WrittenPull
    | -- | Nothing sent: @--dry-run@.
      OpenNotSent
        { request :: WriteRequest
        -- ^ The request it would have sent.
        }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullOpenReport


-- | A report is done, whatever it holds: a write that did not land as
-- planned is an error, never a report.
pullOpenExit :: PullOpenReport -> Exit
pullOpenExit _ = Done


-- | What @pr ready@ did.
data PullReadyReport
    = -- | The draft marked ready and read back as ready.
      MarkedReady WrittenPull
    | -- | Nothing sent: @--dry-run@.
      ReadyNotSent
        { request :: WriteRequest
        -- ^ The request (a GraphQL mutation) it would have sent.
        }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullReadyReport


-- | A report is done, whatever it holds.
pullReadyExit :: PullReadyReport -> Exit
pullReadyExit _ = Done


-- | What @pr body N FILE@ did.
data PullBodyReport
    = -- | The body replaced and read back as planned.
      BodyReplaced WrittenPull
    | -- | The file's body is the pull request's body already: nothing
      -- sent, nothing read back.
      BodyUnchanged PullNumber
    | -- | Nothing sent: @--dry-run@.
      ReplaceNotSent
        { request :: WriteRequest
        -- ^ The request it would have sent.
        }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullBodyReport


-- | A report is done, whatever it holds: an unchanged body is no write.
pullBodyExit :: PullBodyReport -> Exit
pullBodyExit _ = Done


-- | What @pr body N --current@ read: the body as GitHub holds it, saved
-- in the state file so the next @pr body N FILE@ can tell whether
-- another writer changed it since ('BodyMovedSinceRead').
data PullBodyCurrentReport = PullBodyCurrentReport
    { number :: PullNumber
    -- ^ The pull request's number.
    , body :: Text
    -- ^ The body, exact.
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
    -- ^ Every file it changes, in GitHub's order, across every page of
    -- GitHub's listing, not the first alone.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFilesReport


-- | A report is done.
pullFilesExit :: PullFilesReport -> Exit
pullFilesExit _ = Done


-- | Why a text may not be posted; the pre-checks of @open@ and @body@
-- produce every refusal that holds, in this order. A title can only
-- hold a private term; the size, the wrap and the encoding are the
-- body's alone, since the title is parsed at the command line.
data TextRefusal
    = -- | A private term is in the text: the hit ('Hit': its @line@
      -- number, the line's @text@ and the @term@). The attribution
      -- trailer and the attribution line are terms too, built into the
      -- tool.
      PrivateTermFound Hit
    | -- | The body as sent (as 'AgentSessionTools.Pull.Internal.Prechecks.normalizeBody'
      -- leaves it) is longer than 'bodyLimit': its count of characters.
      BodyTooLong Int
    | -- | A paragraph is broken over several lines, which GitHub keeps as
      -- line breaks, so it would post as short ragged lines: the numbers
      -- of the lines that continue the line before them, counted from 1,
      -- of every such paragraph in the body.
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
      OpenTextRefused TextRefusedData
    | -- | @HEAD@ is detached: the commit it is at. A pull request opens
      -- from a branch.
      HeadDetached Sha
    | -- | The current branch is not on the remote at @HEAD@: the branch,
      -- and where each side stands.
      BranchNotPushed BranchNotPushedData
    | -- | A pull request is open from the branch into the base already:
      -- its number, and whether its body was read here.
      PullAlreadyOpen PullAlreadyOpenData
    | -- | The profile in use has scratch patterns, and @HEAD@ has no
      -- merge base with @origin/\<base\>@ here (the base never fetched,
      -- mistyped, the clone shallow, or no history shared with the
      -- base), so the files the branch adds
      -- cannot be told from the base's. Carries the base branch, from
      -- which the ref @origin/\<base\>@ is built.
      NoMergeBase Branch
    | -- | The branch adds a file against the base whose own name a
      -- scratch pattern of the profile in use matches: the file and the
      -- pattern. A scratch file is a session's own, never the branch's.
      ScratchFileAdded ScratchFile
    deriving stock (Eq, Show)


-- | Every refusal exits 'Refused'.
pullOpenRefusalExit :: NonEmpty OpenRefusal -> Exit
pullOpenRefusalExit _ = Refused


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


-- | The pull request already open from the branch, and whether its
-- body was read here, which decides the next command: @pr body N
-- FILE@ replaces a body read before, @pr body N --current@ reads one
-- never read.
data PullAlreadyOpenData = PullAlreadyOpenData
    { number :: PullNumber
    -- ^ The open pull request's number.
    , savedBodyStanding :: SavedBodyStanding
    -- ^ Whether @pulls/\<pr\>.json@ under the state dir holds its body.
    }
    deriving stock (Eq, Show)


-- | Whether a pull request's body was read here: whether the state file
-- @pulls/\<pr\>.json@ under the state dir exists for it.
data SavedBodyStanding
    = -- | The state file holds a body read before.
      BodySaved
    | -- | No state file: no body of it was read here.
      NoBodySaved
    deriving stock (Eq, Show, Bounded, Enum)


-- | Why @pr ready@ refused before any write; the sum carries no number,
-- since the stop line takes it from the command line.
data ReadyRefusal
    = -- | Not among the logged-in user's open pull requests: not the
      -- user's, not open, or no such pull request (the one request
      -- @ready@ makes, the search for the logged-in user's open pull
      -- requests, cannot tell these apart).
      NotOurs
    | -- | The user's and open, but not a draft.
      NotADraft
    deriving stock (Eq, Show, Bounded, Enum)


-- | Every refusal exits 'Refused'.
pullReadyRefusalExit :: ReadyRefusal -> Exit
pullReadyRefusalExit _ = Refused


-- | Why @pr body N FILE@ refused before any write; every refusal of a
-- run is returned at once, in this order.
data BodyRefusal
    = -- | The file's body may not be posted (the location is always the
      -- body, the one text @body@ checks; the pair stays so one text-stop
      -- builder renders @open@'s refusal and @body@'s alike).
      BodyTextRefused TextRefusedData
    | -- | The file's body is empty once normalized: a replace that
      -- empties a body is a truncated or mis-redirected file far more
      -- often than a wish.
      BodyEmpty
    | -- | The body GitHub holds is not the one last read: another writer
      -- changed it since.
      BodyMovedSinceRead
    | -- | No body of the pull request was read yet: nothing to compare
      -- GitHub's with.
      BodyNeverRead
    deriving stock (Eq, Show)


-- | Every refusal exits 'Refused'.
pullBodyRefusalExit :: NonEmpty BodyRefusal -> Exit
pullBodyRefusalExit _ = Refused


-- | The field a read-back compares, in the order the comparison lists
-- them.
data ReadBackField
    = -- | The open state (open, closed or merged), as the write planned
      -- it.
      ReadBackState
    | -- | The head branch and its commit.
      ReadBackHead
    | -- | The base branch.
      ReadBackBase
    | -- | The title.
      ReadBackTitle
    | -- | The body, both sides as 'AgentSessionTools.Pull.Internal.Prechecks.normalizeBody'
      -- leaves them.
      ReadBackBody
    | -- | Draft or ready.
      ReadBackReadiness
    deriving stock (Eq, Show, Bounded, Enum)


-- | A field's name as the stop line prints it: @open state@, @head@,
-- @base@, @title@, @body@, @readiness@.
readBackFieldName :: ReadBackField -> Text
readBackFieldName = \case
    ReadBackState -> "open state"
    ReadBackHead -> "head"
    ReadBackBase -> "base"
    ReadBackTitle -> "title"
    ReadBackBody -> "body"
    ReadBackReadiness -> "readiness"


-- | Where @pr body@ takes the body from.
data BodySource
    = -- | @FILE@: replace the pull request's body with the file's.
      FromFile BodyFile
    | -- | @--current@: read GitHub's body and save it; nothing posts, so
      -- there is no @--dry-run@.
      CurrentBody
    deriving stock (Eq, Show)


-- | The file a body is replaced from, and whether the replace posts.
data BodyFile = BodyFile
    { path :: FilePath
    -- ^ @FILE@.
    , mode :: WriteMode
    -- ^ Post the replace, or report its request under @--dry-run@; the
    -- mode rides here, on the file source, since @--current@ posts
    -- nothing and has none.
    }
    deriving stock (Eq, Show)


-- | The most characters a pull request body may have: 65,536, as
-- community captures of the API's refusal spell it; no documentation
-- page states it, and no live refusal has been provoked by this project
-- yet; the count is characters, since whether GitHub counts characters
-- or bytes is unsettled. The first live 422 whose error names the body
-- settles the unit (its stop line asks for the count sent beside
-- GitHub's message), and with it this haddock's no-page clause, the
-- size sentence under Writes in @docs/agents/cli.md@ and the Doubts
-- line of the entry "@TextRefusal@ is one scan with four constructors"
-- in @docs/agents/decisions.md@ retire.
bodyLimit :: Int
bodyLimit = 65536


-- | The most characters of a body the text form of @pr body N
-- --current@ shows, counted over the indented lines as printed, the
-- first line like any other: 20,000. The bound it serves is in bytes:
-- the harness keeps a command's output past about 30 KB in a file and
-- hands the agent a 2 KB preview in its place, so the verdict, the
-- block and the closing line stay under that together, the margin
-- covering a character of more than one byte; the whole body is in the
-- state file and under @--json@.
currentBodyShown :: Int
currentBodyShown = 20000
