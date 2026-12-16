{- | Why a request to GitHub failed: the one failure sum every GitHub
call answers with (the document's Shared types block, its failures), the
problem below HTTP it may wrap, the paging problem it may wrap, and one
line for each.
-}
module AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , describeApiFailure
    , TransportProblem (..)
    , describeTransportProblem
    , PagingProblem (..)
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (ApiPath, Seconds (..), renderApiPath)


-- | Why a request to GitHub failed; every GitHub error wraps one of these.
data ApiFailure
    = -- | the path asked for
      NotFound ApiPath
    | -- | the wait GitHub asked for
      RateLimited Seconds
    | -- | a 401, or a 403 with no rate-limit headers: the token or the account
      Challenged
    | -- | the status
      ServerError Int
    | NoReply TransportProblem
    | -- | the field or enum value that did not decode
      Undecodable Text
    | -- | A status the tool does not handle: a redirect, a 405. No redirect
      -- is followed, so the token stays on the API host.
      UnexpectedStatus Int
    | -- | A paged listing that cannot be trusted to be complete.
      PagingBroken PagingProblem
    | -- | An HTTP 200 whose body carries @errors@ none of which is a
      -- classified one (not found, forbidden, rate limited): their messages.
      GraphQLErrors [Text]
    deriving stock (Eq, Show)


-- | One line: what failed, and what to do where there is something to do.
describeApiFailure :: ApiFailure -> Text
describeApiFailure = \case
    NotFound path -> renderApiPath path <> ": not found"
    RateLimited wait -> "rate limited; try again after " <> tshow wait.unSeconds <> " s"
    Challenged -> "GitHub refused the token or the account (401 or 403); run doctor"
    ServerError code -> "server error " <> tshow code <> "; retry later"
    NoReply problem -> describeTransportProblem problem
    Undecodable why -> "the reply did not decode: " <> why
    UnexpectedStatus code -> "unexpected status " <> tshow code
    PagingBroken problem -> "paging broken: " <> describePaging problem
    GraphQLErrors messages -> "GraphQL errors: " <> T.intercalate "; " messages
  where
    describePaging = \case
        CountMismatch expected got ->
            "GitHub stated " <> tshow expected <> " entries, the pages held " <> tshow got
        PageCountMismatch expected got ->
            "the first page named page " <> tshow expected <> " as the last, " <> tshow got <> " pages were walked"
        ForeignLink link -> "a next link leaves the API: " <> link
        EmptyPageWithNext -> "an empty page links to another"
        RepeatedLink link -> "a next link repeats a page: " <> link
        SearchIncomplete -> "the search timed out (incomplete_results); try again"
    tshow :: Int -> Text
    tshow = T.pack . show


-- | Why the network gave no reply.
data TransportProblem
    = NameNotResolved
    | ConnectionRefused
    | NoRoute
    | ConnectTimedOut
    | ConnectionClosed
    | TlsFailed
    | -- | the system's short reason, echoed
      OtherTransport Text
    deriving stock (Eq, Show)


-- | One line: why, and what to do next.
describeTransportProblem :: TransportProblem -> Text
describeTransportProblem = \case
    NameNotResolved -> "the host's name does not resolve; check this machine's network, or retry later"
    ConnectionRefused -> "the connection was refused (nothing listens at that port); retry when GitHub is back up"
    NoRoute -> "there is no route to the host; check this machine's network, then retry"
    ConnectTimedOut -> "connecting timed out; check this machine's network, or retry later"
    ConnectionClosed -> "the host closed the connection without answering; retry later"
    TlsFailed -> "the TLS handshake failed; check that the API root serves https, or retry later"
    OtherTransport reason -> "the connection failed (" <> reason <> "); retry later"


-- | Why a paged listing could not be trusted to be complete.
data PagingProblem
    = -- | The pages held a different number of entries than GitHub stated
      -- (a search's @total_count@, a GraphQL connection's @totalCount@):
      -- expected, then received.
      CountMismatch Int Int
    | -- | The pages walked differ in number from the @last@ page the first
      -- reply's @Link@ header named: expected, then walked.
      PageCountMismatch Int Int
    | -- | A next-page link that leaves the API root; it is not followed.
      ForeignLink Text
    | -- | A page with no entries that still links to a next one.
      EmptyPageWithNext
    | -- | A next link, or a GraphQL cursor, to a page already fetched.
      RepeatedLink Text
    | -- | A search answered @incomplete_results: true@: it timed out and
      -- some matches may be missing.
      SearchIncomplete
    deriving stock (Eq, Show)
