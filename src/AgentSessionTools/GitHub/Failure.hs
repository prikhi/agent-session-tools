{- | Why a request to GitHub failed: the one failure sum every GitHub
call returns (the design document's Shared types block, its failures;
'ApiFailure'), the write GitHub refused that it may wrap
('RejectedWrite'), the problem below HTTP it may wrap
('TransportProblem'), the paging problem it may wrap ('PagingProblem'),
one line for each, and the exit a failure stands for ('apiFailureExit').
-}
module AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , RejectedWrite (..)
    , describeApiFailure
    , apiFailureExit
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
import AgentSessionTools.GitHub.Types (ApiPath, Seconds (..), renderApiPath)
import AgentSessionTools.Text (showText)


-- | Why a request to GitHub failed; every GitHub error wraps one of these.
data ApiFailure
    = -- | The path asked for.
      NotFound ApiPath
    | -- | The wait GitHub asked for.
      RateLimited Seconds
    | -- | A 401, or a 403 with no rate-limit headers: the token or the
      -- account.
      Challenged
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
    | -- | A write GitHub refused as it stood (a 409 or a 422 on a request
      -- that writes; a read's 409 or 422 is an 'UnexpectedStatus'): what
      -- GitHub said. Nothing was written.
      Rejected RejectedWrite
    deriving stock (Eq, Show)


-- | What GitHub said of a write it refused: the REST troubleshooting
-- page's 422 shape, a @message@ and an @errors@ array, each error with a
-- @code@ and, where GitHub gives them, a @message@, a @field@ and a
-- @resource@.
data RejectedWrite = RejectedWrite
    { path :: ApiPath
    -- ^ The path written to.
    , status :: Int
    -- ^ The status: 409 or 422.
    , message :: Text
    -- ^ GitHub's top-level @message@ (@Validation Failed@); for a body
    -- not of GitHub's shape, its first characters, folded as an echoed
    -- line is.
    , errors :: [Text]
    -- ^ One line per entry of @errors@: the entry's own @message@ where
    -- it has one, else its @code@ with its @field@ and @resource@.
    }
    deriving stock (Eq, Show)


-- | One line: what failed, and what to do where there is something to do.
describeApiFailure :: ApiFailure -> Text
describeApiFailure = \case
    NotFound path -> renderApiPath path <> ": not found"
    RateLimited wait -> "rate limited; try again after " <> showText wait.unSeconds <> " s"
    Challenged -> "GitHub refused the token or the account (401 or 403); run doctor"
    ServerError code -> "server error " <> showText code <> "; retry later"
    NoReply problem -> describeTransportProblem problem
    Undecodable why -> "the reply did not decode: " <> why
    UnexpectedStatus code -> "unexpected status " <> showText code
    DownloadFailed code -> "the download from GitHub's storage failed with status " <> showText code <> "; retry later"
    PagingBroken problem -> "paging broken: " <> describePagingProblem problem
    GraphQLErrors messages -> "GraphQL errors: " <> T.intercalate "; " messages
    Rejected rejected ->
        "GitHub refused the write ("
            <> showText rejected.status
            <> "): "
            <> T.intercalate "; " (rejected.message : rejected.errors)


-- | The exit a failure stands for. A path GitHub does not have is the
-- caller's to fix, since the call named it: 'UsageError'. A write
-- GitHub refused as it stood is 'Refused', as a pre-check's refusal is,
-- since nothing was written. Every other failure is a call the tool
-- could not make: 'Unreachable'; the stop line says what to do, where
-- there is something to do.
apiFailureExit :: ApiFailure -> Exit
apiFailureExit = \case
    NotFound _ -> UsageError
    RateLimited _ -> Unreachable
    Challenged -> Unreachable
    ServerError _ -> Unreachable
    NoReply _ -> Unreachable
    Undecodable _ -> Unreachable
    UnexpectedStatus _ -> Unreachable
    DownloadFailed _ -> Unreachable
    PagingBroken _ -> Unreachable
    GraphQLErrors _ -> Unreachable
    Rejected _ -> Refused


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
