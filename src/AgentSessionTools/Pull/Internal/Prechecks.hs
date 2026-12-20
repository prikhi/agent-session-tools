{- | What @pr open@, @pr ready@ and @pr body@ check before any write,
and what each plans when nothing refuses: the body file read as UTF-8
('decodeBody'), the body as it is sent ('normalizeBody'), the text
checks over a title or a body ('checkText': the private terms, the
size, the wrap), and the plan of each writing command over the facts
it read ('openPlan', 'readyPlan', 'bodyPlan'), every refusal of a run
returned at once. Pure; the commands under "AgentSessionTools.Pull"
read the facts and call these.
-}
module AgentSessionTools.Pull.Internal.Prechecks
    ( -- * The body
      decodeBody
    , normalizeBody
    , checkText

      -- * The plans
    , OpenFacts (..)
    , BranchFacts (..)
    , openPlan
    , readyPlan
    , BodyFacts (..)
    , BodyPlan (..)
    , bodyPlan
    ) where

import Data.ByteString (ByteString)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Text (Text)

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Git (RemoteStanding (..))
import AgentSessionTools.GitHub.Pull (NewPull (..), PullRequest (..), PullSummary (..), Title (unTitle))
import AgentSessionTools.GitHub.Types (Branch, NodeId, PullNumber, Readiness (..), Sha)
import AgentSessionTools.Private (Term, everyHit)
import AgentSessionTools.Pull.Internal.Wrap (wrappedLines)
import AgentSessionTools.Pull.State (SavedBody (..))
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , ReadyRefusal (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , bodyLimit
    )


-- | A body file's bytes as text: UTF-8, strictly, through text's
-- 'TE.decodeUtf8''; an invalid sequence, or a multi-byte sequence the
-- file ends in the middle of, is refused with the offset in bytes where
-- the valid prefix ends ('TE.validateUtf8Chunk': the length of the
-- longest prefix that is valid UTF-8), never replaced. From @"a\\xffb"@
-- it is @Left 1@; from @"caf\\xc3\\xa9"@, @Right "caf\\x00e9"@.
decodeBody :: ByteString -> Either Int Text
decodeBody bytes = case TE.decodeUtf8' bytes of
    Right text -> Right text
    Left _ -> Left $ fst $ TE.validateUtf8Chunk bytes


-- | The body as it is sent and compared: a @\\r\\n@ and a lone @\\r@
-- each become @\\n@, the spaces and tabs ending each line are dropped,
-- and the blank lines at both ends go. Applying it twice changes
-- nothing. From @"\\r\\nA line. \\r\\n\\nB\\t\\n\\n"@ it is
-- @"A line.\\n\\nB"@.
normalizeBody :: Text -> Text
normalizeBody =
    T.intercalate "\n"
        . dropEndWhile T.null
        . dropWhile T.null
        . map (T.dropWhileEnd (`elem` [' ', '\t']))
        . T.splitOn "\n"
        . T.replace "\r" "\n"
        . T.replace "\r\n" "\n"
  where
    dropEndWhile blank = reverse . dropWhile blank . reverse


-- | Every way the text may not be posted, in order: each private term
-- hit (line by line, through 'everyHit', the attribution terms among
-- the terms given); for a body, its size as sent (the normalised text
-- against 'bodyLimit'); for a body, its wrapped paragraphs. The hits
-- and the wrap are found on the text as given, so a line number names
-- the file's line. From a one-line title holding no term, none.
checkText :: [Term] -> TextLocation -> Text -> [TextRefusedData]
checkText terms location text = map refused $ hits <> size <> wrap
  where
    refused refusal = TextRefusedData {location, refusal}
    hits = map PrivateTermFound $ everyHit terms text
    size = [BodyTooLong sent | location == InBody, sent > bodyLimit]
    sent = T.length $ normalizeBody text
    wrap = [WrappedParagraph numbers | location == InBody, Just numbers <- [nonEmpty $ wrappedLines text]]


-- | What @pr open@ decides from.
data OpenFacts = OpenFacts
    { title :: Title
    -- ^ The title, parsed at the command line.
    , file :: Either Int Text
    -- ^ The body file decoded, or the offset where it stops being UTF-8.
    , base :: Branch
    -- ^ The base branch, defaulted already.
    , readiness :: Readiness
    -- ^ Draft or ready, as asked.
    , headSha :: Sha
    -- ^ The commit @HEAD@ is at.
    , branch :: Maybe BranchFacts
    -- ^ The current branch and what was read about it; 'Nothing' when
    -- @HEAD@ is detached.
    }
    deriving stock (Eq, Show)


-- | What was read about the current branch.
data BranchFacts = BranchFacts
    { name :: Branch
    -- ^ The branch.
    , standing :: RemoteStanding
    -- ^ Where it stands on the remote, against @HEAD@.
    , openFrom :: [PullRequest]
    -- ^ The open pull requests from it into the base.
    }
    deriving stock (Eq, Show)


-- | The pull request to open, or every refusal at once, in this order:
-- the title's text refusals, the body's (a file that is not UTF-8 is
-- its one), then a detached @HEAD@, else the branch not pushed at
-- @HEAD@ and a pull request already open from it. From a one-line
-- title, a UTF-8 body of one paragraph, a branch pushed at @HEAD@ and
-- nothing open from it, the pull request from that branch into the
-- base with the body normalised.
openPlan :: [Term] -> OpenFacts -> Either (NonEmpty OpenRefusal) NewPull
openPlan terms facts = do
    ((), (body, branch)) <- both titleChecked $ both bodyChecked branchChecked
    Right NewPull {head = branch, base = facts.base, title = facts.title, body, readiness = facts.readiness}
  where
    titleChecked = refusing $ map TextRefused $ checkText terms InTitle facts.title.unTitle
    bodyChecked = case facts.file of
        Left offset -> Left $ TextRefused TextRefusedData {location = InBody, refusal = NotUtf8 offset} :| []
        Right text -> normalizeBody text <$ refusing (map TextRefused $ checkText terms InBody text)
    branchChecked = case facts.branch of
        Nothing -> Left $ NoCurrentBranch facts.headSha :| []
        Just held -> held.name <$ refusing (notPushed held <> alreadyOpen held)
    notPushed held = case held.standing of
        NotPushed -> [BranchNotPushed $ notPushedData held Nothing]
        PushedElsewhere remote -> [BranchNotPushed $ notPushedData held $ Just remote]
        PushedAtCommit -> []
    notPushedData held remoteHead = BranchNotPushedData {branch = held.name, localHead = facts.headSha, remoteHead}
    alreadyOpen held = take 1 [PullAlreadyOpen open.number | open <- held.openFrom]


-- | The draft's node id, or why not, in this order: the number is not
-- among the signed-in user's open pull requests; it is, and is not a
-- draft. From a listing holding draft 7, the number 7 is its node id.
readyPlan :: PullNumber -> [PullSummary] -> Either ReadyRefusal NodeId
readyPlan number listed = case filter ((== number) . (.number)) listed of
    [] -> Left NotOurs
    found : _
        | found.readiness == Ready -> Left NotADraft
        | otherwise -> Right found.nodeId


-- | What @pr body N FILE@ decides from.
data BodyFacts = BodyFacts
    { file :: Either Int Text
    -- ^ The body file decoded, or the offset where it stops being UTF-8.
    , saved :: Maybe SavedBody
    -- ^ The body last read, from the state file; 'Nothing' for no file.
    , current :: PullRequest
    -- ^ The pull request as GitHub holds it now.
    }
    deriving stock (Eq, Show)


-- | What @pr body N FILE@ does once nothing refuses.
data BodyPlan
    = -- | The file's body, normalised, is GitHub's already: nothing to
      -- post.
      KeepBody
    | -- | Post this body, the file's normalised.
      PostBody Text
    deriving stock (Eq, Show)


-- | The edit to make, or every refusal at once, in this order: the
-- file's text refusals (a file that is not UTF-8 is its one), then no
-- body ever read, else GitHub's body not the one last read. With
-- nothing refused, the file's body normalised equal to GitHub's
-- normalised is 'KeepBody'; else 'PostBody' with the normalised text.
-- From a saved body equal to GitHub's and a file holding another
-- paragraph, 'PostBody' of that paragraph.
bodyPlan :: [Term] -> BodyFacts -> Either (NonEmpty BodyRefusal) BodyPlan
bodyPlan terms facts = do
    (normalised, ()) <- both textChecked stateChecked
    Right $ if normalizeBody facts.current.body == normalised then KeepBody else PostBody normalised
  where
    textChecked = case facts.file of
        Left offset -> Left $ BodyTextRefused (NotUtf8 offset) :| []
        Right text ->
            normalizeBody text <$ refusing (map (BodyTextRefused . (.refusal)) $ checkText terms InBody text)
    stateChecked = case facts.saved of
        Nothing -> Left $ BodyNeverRead :| []
        Just held
            | held.body /= facts.current.body -> Left $ BodyMovedSinceRead :| []
            | otherwise -> Right ()


-- | Nothing when the list is empty, else every refusal in it.
refusing :: [refusal] -> Either (NonEmpty refusal) ()
refusing = maybe (Right ()) Left . nonEmpty


-- | Both checks, their refusals joined when either refuses, so every
-- refusal of a run is returned at once; the pair when neither does.
both :: Either (NonEmpty refusal) a -> Either (NonEmpty refusal) b -> Either (NonEmpty refusal) (a, b)
both (Left first') (Left second) = Left $ first' <> second
both (Left first') (Right _) = Left first'
both (Right _) (Left second) = Left second
both (Right first') (Right second) = Right (first', second)
