{- | What @pr open@, @pr ready@ and @pr body@ check and plan before any write:
the body file read as UTF-8 ('decodeBody'), the body as it is sent
('normalizeBody'), the text checks ('checkText': the private terms in a
title or a body; for a body, the size and the wrap), and each writing
command's plan over the facts it read ('openPlan', with the scratch
files the branch adds among its refusals; 'readyPlan',
'bodyPlan'). The open and body plans return every refusal of a run at
once. Pure; the shared reads are in
"AgentSessionTools.Pull.Internal.Read".
-}
module AgentSessionTools.Pull.Internal.Prechecks
    ( -- * The text
      DecodedBody (..)
    , decodeBody
    , normalizeBody
    , checkText

      -- * The plans
    , OpenFacts (..)
    , BranchAdds (..)
    , BranchFacts (..)
    , OpenFromHead (..)
    , openPlan
    , readyPlan
    , BodyFacts (..)
    , BodyPlan (..)
    , bodyPlan
    ) where

import Control.Monad (guard)
import Data.ByteString (ByteString)
import Data.List (dropWhileEnd)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Maybe (maybeToList)
import Data.Text (Text)

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Git (RemoteStanding (..))
import AgentSessionTools.GitHub.Pull (NewPull (..), PullRequest (..), PullSummary (..), Title (unTitle))
import AgentSessionTools.GitHub.Types (Branch, NodeId, PullNumber, Readiness (..), Sha)
import AgentSessionTools.Private (Term, everyHit)
import AgentSessionTools.Pull.Internal.Wrap (continuationLines)
import AgentSessionTools.Pull.State (SavedBody (..))
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , PullAlreadyOpenData (..)
    , ReadyRefusal (..)
    , SavedBodyStanding (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , bodyLimit
    )
import AgentSessionTools.ScratchFiles (ScratchPattern, scratchFilesAmong)
import AgentSessionTools.Text (textLines)


-- | A body file's bytes once decoded: the text, or where the bytes stop
-- being UTF-8.
data DecodedBody
    = -- | The file as text.
      Decoded Text
    | -- | The file is not UTF-8: the offset in bytes where the valid
      -- prefix ends.
      NotUtf8At Int
    deriving stock (Eq, Show)


-- | A body file's bytes as text: UTF-8, strictly, through text's
-- 'TE.decodeUtf8''; an invalid sequence, or a multi-byte sequence the
-- file ends in the middle of, is 'NotUtf8At' the offset in bytes where
-- the valid prefix ends ('TE.validateUtf8Chunk': the length of the
-- longest prefix that is valid UTF-8), never replaced. From @"a\\xffb"@
-- it is @NotUtf8At 1@; from @"caf\\xc3\\xa9"@, @Decoded "caf\\x00e9"@.
decodeBody :: ByteString -> DecodedBody
decodeBody bytes = case TE.decodeUtf8' bytes of
    Right text -> Decoded text
    Left _ -> NotUtf8At $ fst $ TE.validateUtf8Chunk bytes


-- | The body as it is sent and compared: its lines under the tree's one
-- line-end rule ('textLines': a @\\r\\n@ and a lone @\\r@ each a line
-- end) joined by @\\n@, the spaces and tabs ending each line dropped,
-- and the blank lines at both ends gone. Applying it twice changes
-- nothing. From @"\\r\\nA line. \\r\\n\\nB\\t\\n\\n"@ it is
-- @"A line.\\n\\nB"@.
normalizeBody :: Text -> Text
normalizeBody =
    T.intercalate "\n"
        . dropWhileEnd T.null
        . dropWhile T.null
        . map (T.dropWhileEnd (`elem` [' ', '\t']))
        . textLines


-- | Every way the text may not be posted ('TextRefusedData', each with
-- the location given), in order: each private term hit (line by line,
-- through 'everyHit' over the terms given, which already hold the
-- attribution terms; nothing is added here); for a body, its size as
-- sent (the normalized text against 'bodyLimit', in characters); for a
-- body, its wrapped paragraphs. The hits and the wrap are found on the
-- text as given, so a line number names the file's line. From a
-- one-line title holding no term, none.
checkText :: [Term] -> TextLocation -> Text -> [TextRefusedData]
checkText terms location text = map refused $ hits <> size <> wrap
  where
    refused refusal = TextRefusedData {location, refusal}
    hits = map PrivateTermFound $ everyHit terms text
    size = [BodyTooLong sentLength | location == InBody, sentLength > bodyLimit]
    sentLength = T.length $ normalizeBody text
    wrap = maybeToList $ do
        guard $ location == InBody
        WrappedParagraph <$> nonEmpty (continuationLines text)


-- | What @pr open@ decides from.
data OpenFacts = OpenFacts
    { title :: Title
    -- ^ The title, parsed at the command line.
    , decoded :: DecodedBody
    -- ^ The body file decoded.
    , base :: Branch
    -- ^ The base branch: @--base@, or the profile's @default-base@
    -- ('AgentSessionTools.Pull.Open.openBase').
    , readiness :: Readiness
    -- ^ Draft or ready, as asked.
    , headSha :: Sha
    -- ^ The commit @HEAD@ is at.
    , branch :: Maybe BranchFacts
    -- ^ The current branch and what was read about it; 'Nothing' when
    -- @HEAD@ is detached.
    , branchAdds :: BranchAdds
    -- ^ What the branch adds against its merge base with
    -- @origin/\<base\>@, or that there is no such merge base.
    }
    deriving stock (Eq, Show)


-- | What the branch adds against the base, as far as the scratch check
-- needs it.
data BranchAdds
    = -- | The files @HEAD@ adds against its merge base with
      -- @origin/\<base\>@, in git's order; empty when there is no scratch
      -- pattern, since then nothing is read.
      AddedSince [FilePath]
    | -- | There are scratch patterns, and @HEAD@ has no merge base with
      -- @origin/\<base\>@, the open's base ('OpenFacts' holds it).
      NoMergeBaseFound
    deriving stock (Eq, Show)


-- | What was read about the current branch.
data BranchFacts = BranchFacts
    { name :: Branch
    -- ^ The branch.
    , standing :: RemoteStanding
    -- ^ Where it stands on the remote, against @HEAD@.
    , openFrom :: [OpenFromHead]
    -- ^ The open pull requests from it into the base, as the listing by
    -- head and base answers; GitHub holds one open pull request per head
    -- and base, and each listed is refused, so nothing asserts it.
    }
    deriving stock (Eq, Show)


-- | A pull request open from the branch already, with what the state
-- dir holds of it.
data OpenFromHead = OpenFromHead
    { pull :: PullRequest
    -- ^ The open pull request, as the listing shows it.
    , savedBody :: Maybe SavedBody
    -- ^ Its body as saved in @pulls/\<pr\>.json@ under the state dir;
    -- 'Nothing' for no file.
    }
    deriving stock (Eq, Show)


-- | The pull request to open ('NewPull'), or every 'OpenRefusal' at
-- once, in this order: the title's text refusals; the body's (a file
-- that is not UTF-8 is the body's only refusal); a detached @HEAD@ is a
-- refusal on its own; on a branch, the branch not pushed at @HEAD@ and
-- a pull request already open from it are each one; last, when scratch
-- patterns are given, the one 'NoMergeBase' refusal naming the open's
-- base if @HEAD@ has no merge base with @origin/\<base\>@, else one
-- refusal per added file whose own name a scratch pattern matches
-- ('scratchFilesAmong' over the patterns given, in the files' order). With no scratch pattern nothing
-- the branch adds refuses, whatever the facts hold. From a one-line
-- title, a UTF-8 body of one paragraph, a branch pushed at @HEAD@,
-- nothing open from it and no scratch file added, the pull request from
-- that branch into the base with the body normalized.
openPlan :: [Term] -> [ScratchPattern] -> OpenFacts -> Either (NonEmpty OpenRefusal) NewPull
openPlan terms scratch facts = do
    (body, branch) <- textAndBranchChecked `alsoChecking` addsChecked
    Right
        NewPull {head = branch, base = facts.base, title = facts.title, body, readiness = facts.readiness}
  where
    textAndBranchChecked = snd <$> both titleChecked (both bodyChecked branchChecked)
    addsChecked
        | null scratch = Right ()
        | otherwise = case facts.branchAdds of
            AddedSince files -> refusing $ map ScratchFileAdded $ scratchFilesAmong scratch files
            NoMergeBaseFound -> Left $ NoMergeBase facts.base :| []
    titleChecked = refusing $ map OpenTextRefused $ checkText terms InTitle facts.title.unTitle
    bodyChecked = case facts.decoded of
        NotUtf8At offset -> Left $ OpenTextRefused (notUtf8 offset) :| []
        Decoded text ->
            normalizeBody text <$ refusing (map OpenTextRefused $ checkText terms InBody text)
    branchChecked = case facts.branch of
        Nothing -> Left $ HeadDetached facts.headSha :| []
        Just onBranch -> onBranch.name <$ refusing (notPushed onBranch <> alreadyOpen onBranch)
    notPushed onBranch = case onBranch.standing of
        NotPushed -> [BranchNotPushed $ notPushedData onBranch Nothing]
        PushedElsewhere remoteSha -> [BranchNotPushed $ notPushedData onBranch $ Just remoteSha]
        PushedAtCommit -> []
    notPushedData onBranch remoteHead =
        BranchNotPushedData {branch = onBranch.name, localHead = facts.headSha, remoteHead}
    alreadyOpen onBranch = map (PullAlreadyOpen . alreadyOpenData) onBranch.openFrom
    alreadyOpenData open =
        PullAlreadyOpenData
            { number = open.pull.number
            , savedBodyStanding = maybe NoBodySaved (const BodySaved) open.savedBody
            }


-- | The draft's node id, or the 'ReadyRefusal', in this order: the
-- number is not among the logged-in user's open pull requests; it is,
-- and is not a draft. From a listing holding draft 7, the number 7 is
-- its node id.
readyPlan :: PullNumber -> [PullSummary] -> Either ReadyRefusal NodeId
readyPlan number listed = case filter ((== number) . (.number)) listed of
    [] -> Left NotOurs
    found : _
        | found.readiness == Ready -> Left NotADraft
        | otherwise -> Right found.nodeId


-- | What @pr body N FILE@ decides from.
data BodyFacts = BodyFacts
    { decoded :: DecodedBody
    -- ^ The body file decoded.
    , saved :: Maybe SavedBody
    -- ^ The body last read, from the state file; 'Nothing' for no file.
    , current :: PullRequest
    -- ^ The pull request as GitHub holds it now.
    }
    deriving stock (Eq, Show)


-- | What @pr body N FILE@ does once nothing refuses.
data BodyPlan
    = -- | The file's body, normalized, is GitHub's already: nothing to
      -- post.
      KeepBody
    | -- | Post this body, the file's normalized.
      PostBody Text
    deriving stock (Eq, Show)


-- | The replace to make ('BodyPlan'), or every 'BodyRefusal' at once,
-- in this order: the file's text refusals (a file that is not UTF-8 is
-- its only refusal), a body empty once normalized; with no body read,
-- that alone; with one read, GitHub's body not the one last read (the
-- saved body compared with GitHub's verbatim). With nothing refused,
-- the file's body normalized equal to GitHub's normalized is
-- 'KeepBody'; else 'PostBody' with the normalized text. From a saved
-- body equal to GitHub's and a file holding another paragraph,
-- 'PostBody' of that paragraph.
bodyPlan :: [Term] -> BodyFacts -> Either (NonEmpty BodyRefusal) BodyPlan
bodyPlan terms facts = do
    (normalized, ()) <- both textChecked stateChecked
    Right $ if normalizeBody facts.current.body == normalized then KeepBody else PostBody normalized
  where
    textChecked = case facts.decoded of
        NotUtf8At offset -> Left $ BodyTextRefused (notUtf8 offset) :| []
        Decoded text ->
            let normalized = normalizeBody text
                refusals = map BodyTextRefused (checkText terms InBody text) <> [BodyEmpty | T.null normalized]
             in normalized <$ refusing refusals
    stateChecked = case facts.saved of
        Nothing -> Left $ BodyNeverRead :| []
        Just savedBody
            | savedBody.body /= facts.current.body -> Left $ BodyMovedSinceRead :| []
            | otherwise -> Right ()


-- | The body's refusal for a file that is not UTF-8, at the offset.
notUtf8 :: Int -> TextRefusedData
notUtf8 offset = TextRefusedData {location = InBody, refusal = NotUtf8 offset}


-- | @Right ()@ when the list is empty, else @Left@ of every refusal in
-- it.
refusing :: [refusal] -> Either (NonEmpty refusal) ()
refusing = maybe (Right ()) Left . nonEmpty


-- | Both checks, their refusals joined when either refuses, so every
-- refusal of a run is returned at once; the pair when neither does.
-- From @Left (a :| [])@ and @Left (b :| [])@ it is @Left (a :| [b])@;
-- from @Right 1@ and @Right 2@, @Right (1, 2)@.
both
    :: Either (NonEmpty refusal) a
    -> Either (NonEmpty refusal) b
    -> Either (NonEmpty refusal) (a, b)
both (Left leftRefusals) (Left rightRefusals) = Left $ leftRefusals <> rightRefusals
both (Left leftRefusals) (Right _) = Left leftRefusals
both (Right _) (Left rightRefusals) = Left rightRefusals
both (Right leftValue) (Right rightValue) = Right (leftValue, rightValue)


-- | Both checks run and their refusals accumulate, the first's before
-- the second's ('both'); when neither refuses, the first's value. From
-- @Right 1@ and @Right ()@ it is @Right 1@; from @Left (a :| [])@ and
-- @Left (b :| [])@, @Left (a :| [b])@.
alsoChecking :: Either (NonEmpty refusal) a -> Either (NonEmpty refusal) () -> Either (NonEmpty refusal) a
alsoChecking checked more = fst <$> both checked more
