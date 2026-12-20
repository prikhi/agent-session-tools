{- | GitHub's values and the tool's own scalars: a login, a sha, a branch,
a pull number, a node id, a URL, the states of a pull request and of a
review, the repository, the path a request names, and three of the
tool's own (a next command, seconds, a nonzero exit at 1 to 255); the
design document's Shared types block, as written. The block's check
types, its failures, its pull-request records and its writes are the
four modules beside this one ("AgentSessionTools.GitHub.Checks",
"AgentSessionTools.GitHub.Failure", "AgentSessionTools.GitHub.Pull",
"AgentSessionTools.GitHub.Write"). Every GitHub value is one listed
constructor; the decoders under "AgentSessionTools.GitHub.Internal.Wire"
fail on an unlisted string by name, naming the field and the value. A
value with rules is parsed here, its constructor hidden behind the parser
('Sha', 'NonZeroExit', 'Login', 'Branch', 'NodeId'); 'Repository' has its parser
and keeps its constructor for the tests; 'PullNumber' has its parser for
a number typed by hand and keeps its constructor for the decoders, which
take GitHub's number as given; the other wrappers state a convention,
not a check. An enum parser returns 'Nothing' for an unlisted spelling,
and the decoder adds the field's name. Every wrapper derives 'Ord', so
any of them can key a Map. The values a report carries (among them a
pull number, a login, a sha, a url, a path, a branch, a comment's site,
the review enums, the mergeable state, a thread's resolution and the
tool's own three) encode to JSON, a wrapper as its content and a sum
through aeson's generic encoding; the nonzero exit, the login and the
sha, which a state file holds, decode through their parsers, the url as
its content, and the mergeable state and the resolution through their
generic decoding.
-}
module AgentSessionTools.GitHub.Types
    ( -- * Ids and names
      PullNumber (..)
    , parsePullNumber
    , numberText
    , Sha (unSha)
    , parseSha
    , Login (unLogin)
    , parseLogin
    , ghostLogin
    , Branch (unBranch)
    , parseBranch
    , NodeId (unNodeId)
    , parseNodeId
    , Path (..)
    , Url (..)

      -- * The tool's own scalars
    , NextCommand (..)
    , Seconds (..)
    , NonZeroExit (unNonZeroExit)
    , parseNonZeroExit

      -- * The pull request
    , Readiness (..)
    , readinessName
    , MergeableState (..)
    , mergeableStateName
    , parseMergeableState

      -- * Comments and reviews
    , CommentSite (..)
    , LineRef (..)
    , ThreadResolution (..)
    , LineStanding (..)
    , ReviewState (..)
    , reviewStateName
    , parseReviewState

      -- * The repository
    , Repository (..)
    , RepositoryOwner (..)
    , RepositoryName (..)
    , parseRepository
    , renderRepository
    , repositorySegments

      -- * Paths on the API
    , ApiPath (surface, segments)
    , ApiSurface (..)
    , apiPath
    , graphqlPath
    , renderApiPath

      -- * Spellings
    , fromName
    ) where

import Data.Aeson (FromJSON (..), ToJSON (..))
import Data.Char (isHexDigit, isUpper)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T


-- TODO: AgentSessionTools.GitHub.* becomes its own package when a second
-- consumer imports it; this executable is the first.

-- | A pull request's number in its repository: 1 or more. A decoder
-- builds it from GitHub's number as sent; a number typed by hand goes
-- through 'parsePullNumber'.
newtype PullNumber = PullNumber {unPullNumber :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A pull number from an integer: 1 or more; 'Nothing' for zero or a
-- negative number, which name no pull request.
parsePullNumber :: Int -> Maybe PullNumber
parsePullNumber number
    | number >= 1 = Just $ PullNumber number
    | otherwise = Nothing


-- | The number as text, without a sign: @7@ from pull request 7.
numberText :: PullNumber -> Text
numberText number = T.pack $ show number.unPullNumber


-- | A full commit id: 40 lowercase hex digits, built by its parser.
newtype Sha = Sha {unSha :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A commit id from 40 lowercase hex digits; an abbreviation or an
-- uppercase digit is refused.
parseSha :: Text -> Either Text Sha
parseSha raw
    | T.length raw == 40 && T.all lowerHex raw = Right $ Sha raw
    | otherwise = Left $ "not a full commit id (40 lowercase hex digits): " <> raw
  where
    lowerHex c = isHexDigit c && not (isUpper c)


-- | A commit id through its parser; a file that holds an abbreviation or
-- an uppercase digit is refused, naming the text.
instance FromJSON Sha where
    parseJSON value = parseJSON value >>= either (fail . T.unpack) pure . parseSha


-- | A GitHub login, bots included (@example-bot[bot]@), built by its
-- parser.
newtype Login = Login {unLogin :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A login from its text: not empty, with no space; a bot keeps its
-- @[bot]@ suffix.
parseLogin :: Text -> Either Text Login
parseLogin raw
    | T.null raw || T.any (== ' ') raw = Left $ "not a login: " <> raw
    | otherwise = Right $ Login raw


-- | A login through its parser; a file that holds an empty text or one
-- with a space is refused, naming the text.
instance FromJSON Login where
    parseJSON value = parseJSON value >>= either (fail . T.unpack) pure . parseLogin


-- | The login GitHub shows for a deleted account: "I take the place of
-- user accounts that have been deleted" (@github.com/ghost@). The
-- decoders read a null actor (a comment's or review's author, a force
-- push's or a closing's actor) as it, and @watch@ names it for the actor
-- of a state change whose timeline item the window does not show; a
-- thread's resolver GitHub leaves null is 'Nothing' instead, since that
-- field is a user, null when no user resolved the thread. A literal the
-- parser accepts, so a refusal is a bug.
ghostLogin :: Login
ghostLogin = either (error . T.unpack) id $ parseLogin "ghost"


-- | A branch name without @refs/heads/@, built by its parser.
newtype Branch = Branch {unBranch :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A branch name from its text: not empty, with no space.
parseBranch :: Text -> Either Text Branch
parseBranch raw
    | T.null raw || T.any (== ' ') raw = Left $ "not a branch name: " <> raw
    | otherwise = Right $ Branch raw


-- | A GraphQL object id, as GitHub spells it: the REST object's
-- @node_id@, which a GraphQL mutation takes; built by its parser.
newtype NodeId = NodeId {unNodeId :: Text}
    deriving stock (Eq, Ord, Show)


-- | A node id from its text: not empty.
parseNodeId :: Text -> Either Text NodeId
parseNodeId raw
    | T.null raw = Left "not a node id: it is empty"
    | otherwise = Right $ NodeId raw


-- | A path inside the repository.
newtype Path = Path {unPath :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | An https URL as GitHub returned it.
newtype Url = Url {unUrl :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A command the agent can run as the tool prints it: whole, no
-- placeholder.
newtype NextCommand = NextCommand {unNextCommand :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A duration in whole seconds.
newtype Seconds = Seconds {unSeconds :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A process exit code other than zero, 1 to 255 as the shell shows it
-- (a child a signal ended as 128 plus the signal), from a child the tool
-- ran; built by its parser, which refuses zero and anything outside the
-- shell's range.
newtype NonZeroExit = NonZeroExit {unNonZeroExit :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A nonzero exit from an exit code: 1 to 255; 'Nothing' for zero, a
-- negative number or a number past 255.
parseNonZeroExit :: Int -> Maybe NonZeroExit
parseNonZeroExit code
    | code >= 1 && code <= 255 = Just $ NonZeroExit code
    | otherwise = Nothing


-- | A nonzero exit through its parser; a file that holds zero or a
-- number outside the shell's range is refused, naming the number.
instance FromJSON NonZeroExit where
    parseJSON value = do
        code <- parseJSON value
        maybe (fail $ "not a nonzero exit code (1 to 255): " <> show (code :: Int)) pure $ parseNonZeroExit code


-- | Whether a pull request is a draft.
data Readiness
    = -- | A draft: it cannot be merged until marked ready.
      Draft
    | -- | Ready for review.
      Ready
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON Readiness


-- | A readiness as the verdict lines print it: @draft@ or @ready@.
readinessName :: Readiness -> Text
readinessName = \case
    Draft -> "draft"
    Ready -> "ready"


-- | GitHub's mergeable state; the wire string is the vendor's value
-- (@MergeableState@, the GraphQL reference's enums page).
data MergeableState
    = -- | The pull request can be merged.
      Mergeable
    | -- | The pull request cannot be merged, for merge conflicts.
      Conflicting
    | -- | GitHub is still computing it.
      MergeableUnknown
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON MergeableState


instance FromJSON MergeableState


-- | A mergeable state as GraphQL spells it.
mergeableStateName :: MergeableState -> Text
mergeableStateName = \case
    Mergeable -> "MERGEABLE"
    Conflicting -> "CONFLICTING"
    MergeableUnknown -> "UNKNOWN"


-- | A mergeable state from GraphQL's spelling; 'Nothing' for a spelling
-- GitHub does not list, which the decoder reports by name.
parseMergeableState :: Text -> Maybe MergeableState
parseMergeableState = fromName mergeableStateName


-- | Where an inline comment sits.
data CommentSite = CommentSite
    { path :: Path
    -- ^ The file the comment is on.
    , line :: LineRef
    -- ^ The line, when the comment is on one.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CommentSite


-- | The line an inline comment refers to.
data LineRef
    = -- | A line of the new side of the diff.
      OnNewLine Int
    | -- | A line of the old side of the diff.
      OnOldLine Int
    | -- | The whole file.
      OnFile
    | -- | A line comment whose @line@ and @originalLine@ GitHub both left
      -- null.
      OnUnknownLine
    deriving stock (Eq, Show, Generic)


instance ToJSON LineRef


-- | Whether a review thread was marked resolved, and by whom: GitHub
-- names a resolver only on a resolved thread (@resolvedBy@ of
-- @PullRequestReviewThread@, a nullable @User@, the GraphQL reference's
-- pulls page), so the resolver rides the resolved constructor.
data ThreadResolution
    = -- | Marked resolved, by the login when GitHub names one; 'Nothing'
      -- when it names none, not 'ghostLogin': the field is a user, null
      -- when no user resolved the thread (the resolver's account is gone,
      -- or the resolver is not a user account).
      Resolved (Maybe Login)
    | -- | Not marked resolved.
      Unresolved
    deriving stock (Eq, Show, Generic)


instance ToJSON ThreadResolution


instance FromJSON ThreadResolution


-- | Whether a thread's line survived later pushes.
data LineStanding
    = -- | The line is where the thread left it: GitHub's @isOutdated@
      -- false.
      Current
    | -- | The line moved under a later push: GitHub's @isOutdated@ true.
      Outdated
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON LineStanding


-- | GitHub's review states; the wire string is the vendor's value
-- (@PullRequestReviewState@, the GraphQL reference's enums page).
data ReviewState
    = -- | A review that has not yet been submitted.
      ReviewPending
    | -- | An informational review.
      ReviewCommented
    | -- | A review allowing the pull request to merge.
      ReviewApproved
    | -- | A review blocking the pull request from merging.
      ReviewChangesRequested
    | -- | A review that has been dismissed.
      ReviewDismissed
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON ReviewState


-- | A review state as GraphQL spells it.
reviewStateName :: ReviewState -> Text
reviewStateName = \case
    ReviewPending -> "PENDING"
    ReviewCommented -> "COMMENTED"
    ReviewApproved -> "APPROVED"
    ReviewChangesRequested -> "CHANGES_REQUESTED"
    ReviewDismissed -> "DISMISSED"


-- | A review state from GraphQL's spelling; 'Nothing' for a spelling
-- GitHub does not list, which the decoder reports by name.
parseReviewState :: Text -> Maybe ReviewState
parseReviewState = fromName reviewStateName


-- | A repository on GitHub, such as @example-org/example-repo@.
data Repository = Repository
    { owner :: RepositoryOwner
    -- ^ The user or organisation that holds it.
    , name :: RepositoryName
    -- ^ Its name within the owner.
    }
    deriving stock (Eq, Ord, Show)


-- | The user or organisation that holds a repository (GitHub's path word
-- for it is @owner@).
newtype RepositoryOwner = RepositoryOwner {unRepositoryOwner :: Text}
    deriving stock (Eq, Ord, Show)


-- | A repository's name within its owner.
newtype RepositoryName = RepositoryName {unRepositoryName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A repository from @owner/name@; both parts must be non-empty and hold
-- no further slash. From @example-org/example-repo@ the owner is
-- @example-org@ and the name @example-repo@; @example-repo@ alone is
-- refused.
parseRepository :: Text -> Either Text Repository
parseRepository raw = case T.splitOn "/" raw of
    [owner, name]
        | not (T.null owner) && not (T.null name) ->
            Right Repository {owner = RepositoryOwner owner, name = RepositoryName name}
    _ -> Left $ "not owner/name: " <> raw


-- | @owner/name@.
renderRepository :: Repository -> Text
renderRepository repository = repository.owner.unRepositoryOwner <> "/" <> repository.name.unRepositoryName


-- | @repos/<owner>/<name>@ as API path segments, the prefix of every
-- repository endpoint: for @example-org/example-repo@ they are
-- @["repos", "example-org", "example-repo"]@.
repositorySegments :: Repository -> [Text]
repositorySegments repository =
    ["repos", repository.owner.unRepositoryOwner, repository.name.unRepositoryName]


-- | A path on the API: a surface and the segments under it. It holds no
-- host, query or credentials, so it is safe in logs and errors. Built by
-- 'apiPath' or 'graphqlPath'; the constructor is hidden because a GraphQL
-- path carries no segments.
data ApiPath = ApiPath
    { surface :: ApiSurface
    -- ^ Which API the path is on.
    , segments :: [Text]
    -- ^ The path's segments below the surface's root.
    }
    deriving stock (Eq, Show)


-- | As its rendered path ('renderApiPath'), the form a report shows an
-- agent: @"/repos/example-org/example-repo"@.
instance ToJSON ApiPath where
    toJSON = toJSON . renderApiPath


-- | Which API a path is on, both under the client's base URL.
data ApiSurface
    = -- | The REST API, at the client's base URL.
      Rest
    | -- | The GraphQL API, at @graphql@ under the client's base URL.
      GraphQL
    deriving stock (Eq, Show, Bounded, Enum)


-- | A path on the REST API from its segments, such as
-- @["repos", "example-org", "example-repo"]@.
apiPath :: [Text] -> ApiPath
apiPath segments = ApiPath {surface = Rest, segments}


-- | The GraphQL endpoint.
graphqlPath :: ApiPath
graphqlPath = ApiPath {surface = GraphQL, segments = []}


-- | @/repos/example-org/example-repo@ for a path on the REST API;
-- @/graphql@ for GraphQL.
renderApiPath :: ApiPath -> Text
renderApiPath path = prefix <> T.concat (map ("/" <>) path.segments)
  where
    prefix = case path.surface of
        Rest -> ""
        GraphQL -> "/graphql"


-- | The value whose spelling is the text, if any; an unknown spelling is
-- 'Nothing', so a decoder can fail by name. @fromName reviewStateName
-- "APPROVED"@ is @Just ReviewApproved@.
fromName :: (Bounded a, Enum a) => (a -> Text) -> Text -> Maybe a
fromName spell raw = lookup raw [(spell value, value) | value <- [minBound .. maxBound]]
