{- | Why a request to GitHub failed: the one failure sum every GitHub
call returns (the design document's Shared types block, its failures;
'ApiFailure'), the refusal of the token or the account that it may wrap
('Challenge': the reply the refusal came in, and GitHub's words), the
write GitHub rejected that it may wrap
('RejectedWrite': what GitHub said, as typed facts, its codes spelt and
parsed as the vendor lists them), the problem below HTTP it may wrap
('TransportProblem'), the paging problem it may wrap ('PagingProblem'),
one line for each and a rejection's words for a stop line
('rejectedWords'), the exit a failure stands for ('apiFailureExit'),
whether a failure may pass on its own ('transientFailure'), and the
class of a failed write ('WriteFailureClass', from
'writeFailureClass'): refused or not taken, so nothing was written, or
unanswered, so the write may have landed.
-}
module AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , RejectedWrite (..)
    , RejectedReason (..)
    , GitHubSaidData (..)
    , RejectedError (..)
    , RejectedCode (..)
    , rejectedCodeName
    , parseRejectedCode
    , describeApiFailure
    , rejectedWords
    , apiFailureExit
    , transientFailure
    , WriteFailureClass (..)
    , writeFailureClass
    , TransportProblem (..)
    , describeTransportProblem
    , PagingProblem (..)
    , EntryCounts (..)
    , PageCounts (..)
    , describePagingProblem
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Types (ApiPath, Seconds (..), fromName, renderApiPath)
import AgentSessionTools.Text (showText)


-- | Why a request to GitHub failed; every GitHub error wraps one of these.
data ApiFailure
    = -- | The path asked for.
      NotFound ApiPath
    | -- | The wait GitHub asked for.
      RateLimited Seconds
    | -- | GitHub refused the token or the account (a 401, a 403 with no
      -- rate-limit headers, or a GraphQL error typed @FORBIDDEN@ or
      -- @INSUFFICIENT_SCOPES@): the reply it came in, and GitHub's words.
      Challenged Challenge
    | -- | The status.
      ServerError Int
    | -- | The network gave no reply: why.
      NoReply TransportProblem
    | -- | The field or enum value that did not decode.
      Undecodable Text
    | -- | A status the tool does not handle: a redirect, a 405. No redirect
      -- is followed, so the token stays on the API host.
      UnexpectedStatus Int
    | -- | The storage host answered this status for a download (the one
      -- request that leaves the API host, a job's log), neither a 2xx nor
      -- the 404 that means nothing is stored there.
      DownloadFailed Int
    | -- | A paged listing that cannot be trusted to be complete.
      PagingBroken PagingProblem
    | -- | An HTTP 200 whose body carries @errors@ none of which is a
      -- classified one (not found, forbidden, rate limited): their messages.
      GraphQLErrors [Text]
    | -- | A write GitHub rejected as it stood (a 409 or a 422 on a request
      -- that writes; a read's 409 or 422 is an 'UnexpectedStatus'): what
      -- GitHub said. Nothing was written.
      Rejected RejectedWrite
    deriving stock (Eq, Show)


-- | What GitHub answered when it refused the token or the account: the
-- reply the refusal came in, and GitHub's own words where the body
-- carried any.
data Challenge = Challenge
    { reply :: ChallengeReply
    -- ^ The reply the refusal came in.
    , said :: Maybe Text
    -- ^ GitHub's words, kept as sent: a REST reply's top-level @message@,
    -- or the messages of the GraphQL errors typed @FORBIDDEN@ or
    -- @INSUFFICIENT_SCOPES@ that carry one, joined by @; @; 'Nothing' when
    -- a REST body is not a JSON object with a @message@ string, or when no
    -- such GraphQL error carries a @message@.
    }
    deriving stock (Eq, Show)


-- | The reply a refusal of the token or the account came in: one
-- constructor per way GitHub answers one, so a line never names a status
-- the reply did not carry.
data ChallengeReply
    = -- | A 401: GitHub did not accept the token.
      Unauthorized
    | -- | A 403 with no rate-limit headers: the token or the account may not
      -- do this (the token's scope, a resource the account cannot reach, or
      -- an endpoint's own refusal).
      Forbidden
    | -- | An HTTP 200 whose GraphQL @errors@ hold one typed @FORBIDDEN@ or
      -- @INSUFFICIENT_SCOPES@.
      GraphQLForbidden
    deriving stock (Eq, Show, Bounded, Enum)


-- | What GitHub said of a write it rejected: where, with which status,
-- and why, as GitHub's own facts or as the body it sent instead.
data RejectedWrite = RejectedWrite
    { path :: ApiPath
    -- ^ The path written to.
    , status :: Int
    -- ^ The status: 409 or 422.
    , reason :: RejectedReason
    -- ^ What the body said.
    }
    deriving stock (Eq, Show)


-- | What the rejecting reply's body held.
data RejectedReason
    = -- | The shape of the page "Troubleshooting the REST API" (the
      -- heading "Validation failed"): a @message@ and an @errors@ array.
      GitHubSaid GitHubSaidData
    | -- | A body not of that shape (not JSON, or JSON without a
      -- @message@): its first characters, echoed as sent and folded by
      -- 'AgentSessionTools.Text.plainText'.
      UnshapedBody Text
    deriving stock (Eq, Show)


-- | GitHub's message and its errors.
data GitHubSaidData = GitHubSaidData
    { message :: Text
    -- ^ The top-level @message@ (@Validation Failed@).
    , errors :: [RejectedError]
    -- ^ The @errors@ array, in GitHub's order; empty when absent.
    }
    deriving stock (Eq, Show)


-- | One entry of a rejection's @errors@: the page documents the @code@;
-- the entry's own @message@, @field@ and @resource@ are read where
-- GitHub gives them (captures by the community show all three).
data RejectedError = RejectedError
    { code :: RejectedCode
    -- ^ The error's code, one of the page's six.
    , message :: Maybe Text
    -- ^ The entry's own message, when it has one.
    , field :: Maybe Text
    -- ^ The field at fault, when GitHub names it.
    , resource :: Maybe Text
    -- ^ The resource the field belongs to, when GitHub names it.
    }
    deriving stock (Eq, Show)


-- | The code of a rejection's error: the vendor's six, as the page
-- "Troubleshooting the REST API" lists them under "Validation failed";
-- the wire string is the vendor's value, and an unlisted one fails the
-- decode by name, so the whole body is kept as sent ('UnshapedBody').
data RejectedCode
    = -- | @missing@: a resource does not exist.
      CodeMissing
    | -- | @missing_field@: a required parameter was not given.
      CodeMissingField
    | -- | @invalid@: a parameter's formatting is invalid.
      CodeInvalid
    | -- | @already_exists@: another resource has the same value as one
      -- of the parameters (a unique key, such as a label's name).
      CodeAlreadyExists
    | -- | @unprocessable@: the parameters given were invalid.
      CodeUnprocessable
    | -- | @custom@: the entry's own @message@ says why.
      CodeCustom
    deriving stock (Eq, Show, Bounded, Enum)


-- | A code as the page spells it: @missing_field@ for 'CodeMissingField'.
rejectedCodeName :: RejectedCode -> Text
rejectedCodeName = \case
    CodeMissing -> "missing"
    CodeMissingField -> "missing_field"
    CodeInvalid -> "invalid"
    CodeAlreadyExists -> "already_exists"
    CodeUnprocessable -> "unprocessable"
    CodeCustom -> "custom"


-- | A code from the page's spelling; 'Nothing' for one the page does
-- not list, which the decoder reports by name.
parseRejectedCode :: Text -> Maybe RejectedCode
parseRejectedCode = fromName rejectedCodeName


-- | One line: what failed, and what to do where there is something to do.
-- A refusal of the token or the account names the reply it came in, then
-- GitHub's words after a colon where it gave any ('challengeWords'). A
-- rejected write's line is GitHub's message, then each error's own
-- message where it has one, else its code with its field and resource
-- in words. From a 422 saying @Validation Failed@ with one error of code
-- @missing_field@ on the field @head@ of @PullRequest@ the line is
-- @GitHub refused the write (422): Validation Failed; missing_field on
-- head of PullRequest@.
describeApiFailure :: ApiFailure -> Text
describeApiFailure = \case
    NotFound path -> renderApiPath path <> ": not found"
    RateLimited wait -> "rate limited; try again after " <> showText wait.unSeconds <> " s"
    Challenged challenge -> challengeWords challenge
    ServerError code -> "server error " <> showText code <> "; retry later"
    NoReply problem -> describeTransportProblem problem
    Undecodable why -> "the reply did not decode: " <> why
    UnexpectedStatus code -> "unexpected status " <> showText code
    DownloadFailed code -> "the download from GitHub's storage failed with status " <> showText code <> "; retry later"
    PagingBroken problem -> "paging broken: " <> describePagingProblem problem
    GraphQLErrors messages -> "GraphQL errors: " <> T.intercalate "; " messages
    Rejected rejected -> "GitHub refused the write (" <> showText rejected.status <> "): " <> saidWords rejected.reason


-- | A refusal of the token or the account in words: the reply it came in,
-- GitHub's words after a colon where it gave any, then @run doctor@,
-- since doctor reads the token and the login. From a 401 saying @Bad
-- credentials@ it is @GitHub refused the token or the account (401): Bad
-- credentials; run doctor@; from a 403 with no words, @GitHub refused the
-- token or the account (403); run doctor@.
challengeWords :: Challenge -> Text
challengeWords challenge =
    "GitHub refused the token or the account ("
        <> challengeReplyWords challenge.reply
        <> ")"
        <> maybe "" (": " <>) challenge.said
        <> "; run doctor"


-- | The reply a refusal came in, as a line names it: the status of a REST
-- reply, and the error's types for a GraphQL one, whose status was a 200.
challengeReplyWords :: ChallengeReply -> Text
challengeReplyWords = \case
    Unauthorized -> "401"
    Forbidden -> "403"
    GraphQLForbidden -> "a GraphQL error typed FORBIDDEN or INSUFFICIENT_SCOPES"


-- | A rejected write's why for a stop line whose what says the refusal
-- already: GitHub's status, then what it said ('saidWords'). From a 422
-- saying @Validation Failed@ with one error of code @missing_field@ on
-- the field @head@ of @PullRequest@ it is @a 422: Validation Failed;
-- missing_field on head of PullRequest@.
rejectedWords :: RejectedWrite -> Text
rejectedWords rejected = "a " <> showText rejected.status <> ": " <> saidWords rejected.reason


-- | What GitHub said of a rejected write, in words: its message, then
-- each error's own message where it has one, else its code with its
-- field and resource; a body not of GitHub's shape as it came. From
-- @Validation Failed@ with one error of code @missing_field@ on the
-- field @head@ of @PullRequest@ it is @Validation Failed; missing_field
-- on head of PullRequest@.
saidWords :: RejectedReason -> Text
saidWords = \case
    GitHubSaid held -> T.intercalate "; " $ held.message : map errorWords held.errors
    UnshapedBody held -> held
  where
    errorWords :: RejectedError -> Text
    errorWords entry = case entry.message of
        Just own -> own
        Nothing ->
            T.unwords $
                [rejectedCodeName entry.code]
                    <> maybe [] (\name -> ["on", name]) entry.field
                    <> maybe [] (\kind -> ["of", kind]) entry.resource


-- | The exit a failure stands for. A path GitHub does not have is the
-- caller's to fix, since the call named it: 'UsageError'. A write
-- GitHub rejected as it stood is 'Refused', as a pre-check's refusal is,
-- since nothing was written. Every other failure is a call the tool
-- could not make: 'Unreachable'; the stop line says what to do, where
-- there is something to do.
apiFailureExit :: ApiFailure -> Exit
apiFailureExit = \case
    NotFound _ -> UsageError
    RateLimited _ -> Unreachable
    Challenged _ -> Unreachable
    ServerError _ -> Unreachable
    NoReply _ -> Unreachable
    Undecodable _ -> Unreachable
    UnexpectedStatus _ -> Unreachable
    DownloadFailed _ -> Unreachable
    PagingBroken _ -> Unreachable
    GraphQLErrors _ -> Unreachable
    Rejected _ -> Refused


-- | Whether a failure may pass on its own, so the same read a little
-- later may answer: the network gave no reply ('NoReply'), GitHub's
-- server failed ('ServerError', a 5xx), GitHub's search timed out
-- ('SearchIncomplete', which its reply marks), or a listing changed
-- while it was walked ('CountMismatch': its pages held another count of
-- entries than GitHub stated; 'PageCountMismatch': another count of
-- pages than its first reply named). Every other failure
-- says something a read again does not change: the path, the token, the
-- reply's shape, a link GitHub should not have sent, or a write GitHub
-- refused; and a rate limit ('RateLimited') is not to be read again
-- before its reset, which GitHub's page "Best practices for using the
-- REST API" asks of a client, warning that one that goes on may be
-- banned. From a 'ServerError' it is true; from a 'NotFound', false.
transientFailure :: ApiFailure -> Bool
transientFailure = \case
    NoReply _ -> True
    ServerError _ -> True
    RateLimited _ -> False
    PagingBroken problem -> case problem of
        SearchIncomplete -> True
        CountMismatch _ -> True
        PageCountMismatch _ -> True
        ForeignLink _ -> False
        EmptyPageWithNext -> False
        RepeatedLink _ -> False
        NextPageWithoutCursor -> False
    NotFound _ -> False
    Challenged _ -> False
    Undecodable _ -> False
    UnexpectedStatus _ -> False
    DownloadFailed _ -> False
    GraphQLErrors _ -> False
    Rejected _ -> False


-- | What GitHub did with a write that failed: the one reading a writing
-- command's exit and its stop line both follow, so the words and the
-- code never part.
data WriteFailureClass
    = -- | GitHub refused the write as it stood; nothing was written: a 401
      -- or 403, or a mutation's error typed @FORBIDDEN@ or
      -- @INSUFFICIENT_SCOPES@ ('Challenged'), a 409 or 422 ('Rejected'), or
      -- a mutation answered with other errors ('GraphQLErrors').
      WriteRefused
    | -- | GitHub answered before taking the write; nothing was written: the
      -- path not found, a rate limit, or a status the tool does not handle.
      WriteNotTaken
    | -- | GitHub gave no answer the tool could read, so the write may have
      -- landed: no reply, a 5xx, or a reply that did not decode (a 2xx the
      -- tool could not read); a download or paging problem cannot arise on
      -- a write and sorts here.
      WriteUnanswered
    deriving stock (Eq, Show, Bounded, Enum)


-- | The class of a write's failure. From a 'ServerError' it is
-- 'WriteUnanswered'; from a 'NotFound', 'WriteNotTaken'.
writeFailureClass :: ApiFailure -> WriteFailureClass
writeFailureClass = \case
    Rejected _ -> WriteRefused
    Challenged _ -> WriteRefused
    GraphQLErrors _ -> WriteRefused
    NotFound _ -> WriteNotTaken
    RateLimited _ -> WriteNotTaken
    UnexpectedStatus _ -> WriteNotTaken
    ServerError _ -> WriteUnanswered
    NoReply _ -> WriteUnanswered
    Undecodable _ -> WriteUnanswered
    DownloadFailed _ -> WriteUnanswered
    PagingBroken _ -> WriteUnanswered


-- | Why the network gave no reply.
data TransportProblem
    = -- | The host's name did not resolve.
      NameNotResolved
    | -- | Nothing listened at the port.
      ConnectionRefused
    | -- | No route led to the host.
      NoRoute
    | -- | Connecting took longer than the library allows.
      ConnectTimedOut
    | -- | The host took the request but sent no reply within the library's
      -- response timeout.
      ResponseTimedOut
    | -- | The host closed the connection before a whole reply arrived.
      ConnectionClosed
    | -- | The TLS handshake failed.
      TlsFailed
    | -- | The reason, in the tool's words or the system's.
      OtherTransport Text
    deriving stock (Eq, Show)


-- | One line: why, and what to do next.
describeTransportProblem :: TransportProblem -> Text
describeTransportProblem = \case
    NameNotResolved -> "the host's name does not resolve; check this machine's network, or retry later"
    ConnectionRefused -> "the connection was refused (nothing listens at that port); retry when GitHub is back up"
    NoRoute -> "there is no route to the host; check this machine's network, then retry"
    ConnectTimedOut -> "connecting timed out; check this machine's network, or retry later"
    ResponseTimedOut -> "the host took the request but did not answer in time; retry later"
    ConnectionClosed -> "the host closed the connection without answering; retry later"
    TlsFailed -> "the TLS handshake failed; check that the API root serves https, or retry later"
    OtherTransport reason -> "the connection failed (" <> reason <> "); retry later"


-- | Why a paged listing could not be trusted to be complete.
data PagingProblem
    = -- | The pages held a different number of entries than GitHub stated
      -- (a search's @total_count@, a GraphQL connection's @totalCount@).
      CountMismatch EntryCounts
    | -- | The pages walked differ in number from the @last@ page the first
      -- reply's @Link@ header named.
      PageCountMismatch PageCounts
    | -- | A next-page link that leaves the API root; it is not followed.
      ForeignLink Text
    | -- | A page with no entries that still links to a next one.
      EmptyPageWithNext
    | -- | A next link, or a GraphQL cursor, to a page already fetched.
      RepeatedLink Text
    | -- | A GraphQL page whose @hasNextPage@ is true and whose @endCursor@
      -- is null: there is no cursor to ask for the next page with.
      NextPageWithoutCursor
    | -- | A search answered @incomplete_results: true@: it timed out and
      -- some matches may be missing.
      SearchIncomplete
    deriving stock (Eq, Show)


-- | The entries GitHub stated against the entries the pages held.
data EntryCounts = EntryCounts
    { stated :: Int
    -- ^ What GitHub stated.
    , collected :: Int
    -- ^ What the pages held.
    }
    deriving stock (Eq, Show)


-- | The last page named against the pages walked.
data PageCounts = PageCounts
    { named :: Int
    -- ^ The @last@ page the first reply named.
    , walked :: Int
    -- ^ The pages walked.
    }
    deriving stock (Eq, Show)


-- | One line: what the paging did that cannot be trusted.
describePagingProblem :: PagingProblem -> Text
describePagingProblem = \case
    CountMismatch counts ->
        "GitHub stated " <> showText counts.stated <> " entries, the pages held " <> showText counts.collected
    PageCountMismatch counts ->
        "the first page named page "
            <> showText counts.named
            <> " as the last, "
            <> showText counts.walked
            <> " pages were walked"
    ForeignLink link -> "a next link leaves the API: " <> link
    EmptyPageWithNext -> "an empty page links to another"
    RepeatedLink link -> "a next link repeats a page: " <> link
    NextPageWithoutCursor -> "a page says more follows but names no cursor for it"
    SearchIncomplete -> "the search timed out (incomplete_results); try again"
