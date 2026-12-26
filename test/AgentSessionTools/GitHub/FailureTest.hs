{- | The one line of every GitHub failure, by enumeration through its
describer: every 'ApiFailure' constructor and every 'PagingProblem'
constructor, each line ASCII and naming its cause; the exit every
'ApiFailure' constructor stands for, by enumeration through
'apiFailureExit'; and whether each may pass on its own, by enumeration
through 'transientFailure'.
-}
module AgentSessionTools.GitHub.FailureTest
    ( tests
    ) where

import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import AgentSessionTools.Assert (assertContains, assertPlainAscii)
import AgentSessionTools.Build (codedError, rejectedWrite)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , EntryCounts (..)
    , PageCounts (..)
    , PagingProblem (..)
    , RejectedCode (..)
    , RejectedError (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    , TransportProblem (..)
    , WriteFailureClass (..)
    , apiFailureExit
    , describeApiFailure
    , describePagingProblem
    , parseRejectedCode
    , rejectedCodeName
    , rejectedWords
    , transientFailure
    , writeFailureClass
    )
import AgentSessionTools.GitHub.Types (Seconds (..), apiPath)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Failure"
        [ testCase "every request failure's line is ASCII and names its cause" $
            mapM_
                (\(failure, fragment) -> describes fragment $ describeApiFailure failure)
                [ (NotFound $ apiPath ["repos", "x"], "/repos/x: not found")
                , (RateLimited $ Seconds 9, "after 9 s")
                , (Challenged, "refused the token")
                , (ServerError 502, "server error 502")
                , (NoReply ConnectionRefused, "nothing listens")
                , (Undecodable "field", "did not decode: field")
                , (UnexpectedStatus 302, "unexpected status 302")
                , (DownloadFailed 403, "download from GitHub's storage failed with status 403")
                , (PagingBroken EmptyPageWithNext, "paging broken: an empty page")
                , (GraphQLErrors ["m1", "m2"], "GraphQL errors: m1; m2")
                ,
                    ( Rejected rejected
                    , "GitHub refused the write (422): Validation Failed; m1; missing_field on head of PullRequest"
                    )
                , (Rejected noErrors, "GitHub refused the write (422): Validation Failed")
                , (Rejected rejected {reason = UnshapedBody "<html>"}, "GitHub refused the write (422): <html>")
                , -- The status is the rejection's own: a 409 says so.
                  (Rejected conflict, "GitHub refused the write (409): Conflict")
                ]
        , testCase "a rejection's why for a stop line is its own status, a 409 as 409, then what GitHub said" $ do
            rejectedWords conflict @?= "a 409: Conflict"
            rejectedWords rejected @?= "a 422: Validation Failed; m1; missing_field on head of PullRequest"
        , testCase "every paging problem's line is ASCII and names its cause" $
            mapM_
                (\(problem, fragment) -> describes fragment $ describePagingProblem problem)
                [ (CountMismatch EntryCounts {stated = 4, collected = 3}, "stated 4 entries, the pages held 3")
                , (PageCountMismatch PageCounts {named = 4, walked = 3}, "page 4 as the last, 3 pages")
                , (ForeignLink "https://elsewhere.test/x", "leaves the API: https://elsewhere.test/x")
                , (EmptyPageWithNext, "an empty page links to another")
                , (RepeatedLink "c1", "repeats a page: c1")
                , (NextPageWithoutCursor, "names no cursor")
                , (SearchIncomplete, "incomplete_results")
                ]
        , testCase "every request failure's exit, by enumeration: not found is the caller's, the rest unreachable" $
            mapM_
                (\(failure, exit) -> assertEqual (show failure) exit $ apiFailureExit failure)
                [ (NotFound $ apiPath ["repos", "x"], UsageError)
                , (RateLimited $ Seconds 9, Unreachable)
                , (Challenged, Unreachable)
                , (ServerError 502, Unreachable)
                , (NoReply ConnectionRefused, Unreachable)
                , (Undecodable "field", Unreachable)
                , (UnexpectedStatus 302, Unreachable)
                , (DownloadFailed 403, Unreachable)
                , (PagingBroken EmptyPageWithNext, Unreachable)
                , (GraphQLErrors ["m1", "m2"], Unreachable)
                , (Rejected rejected, Refused)
                ]
        , testCase "every write failure's class, by enumeration: refused, not taken, unanswered" $
            mapM_
                (\(failure, expected) -> assertEqual (show failure) expected $ writeFailureClass failure)
                [ (Rejected rejected, WriteRefused)
                , (Challenged, WriteRefused)
                , (GraphQLErrors ["m1"], WriteRefused)
                , (NotFound path, WriteNotTaken)
                , (RateLimited $ Seconds 9, WriteNotTaken)
                , (UnexpectedStatus 302, WriteNotTaken)
                , (ServerError 502, WriteUnanswered)
                , (NoReply ConnectionRefused, WriteUnanswered)
                , -- A 2xx whose body did not decode: GitHub took the write.
                  (Undecodable "field", WriteUnanswered)
                , (DownloadFailed 403, WriteUnanswered)
                , (PagingBroken EmptyPageWithNext, WriteUnanswered)
                ]
        , testCase "whether each failure may pass on its own, by enumeration: no reply, a 5xx, a limit, a cut search" $
            mapM_
                (\(failure, expected) -> assertEqual (show failure) expected $ transientFailure failure)
                [ (NoReply ConnectionRefused, True)
                , (NoReply ResponseTimedOut, True)
                , (ServerError 502, True)
                , (NotFound path, False)
                , (RateLimited $ Seconds 9, True)
                , (Challenged, False)
                , (Undecodable "field", False)
                , (UnexpectedStatus 302, False)
                , (DownloadFailed 403, False)
                , (PagingBroken SearchIncomplete, True)
                , (PagingBroken EmptyPageWithNext, False)
                , (PagingBroken $ CountMismatch EntryCounts {stated = 4, collected = 3}, False)
                , (PagingBroken $ PageCountMismatch PageCounts {named = 4, walked = 3}, False)
                , (PagingBroken $ ForeignLink "https://elsewhere.test/x", False)
                , (PagingBroken $ RepeatedLink "c1", False)
                , (PagingBroken NextPageWithoutCursor, False)
                , (GraphQLErrors ["m1"], False)
                , (Rejected rejected, False)
                ]
        , testCase "every rejection code round-trips through the page's spelling; an unlisted one is nothing" $ do
            [code | code <- [minBound .. maxBound], parseRejectedCode (rejectedCodeName code) /= Just code] @?= []
            map rejectedCodeName [minBound .. maxBound]
                @?= ["missing", "missing_field", "invalid", "already_exists", "unprocessable", "custom"]
            parseRejectedCode "exploded" @?= Nothing
        ]
  where
    -- A write GitHub rejected with two errors: one with its own message,
    -- one with a code, a field and a resource, composed into words by the
    -- describer alone.
    rejected =
        rejectedWrite
            path
            422
            "Validation Failed"
            [ (codedError CodeCustom) {message = Just "m1"}
            , (codedError CodeMissingField) {field = Just "head", resource = Just "PullRequest"}
            ]
    path = apiPath ["repos", "x"]
    noErrors = rejectedWrite path 422 "Validation Failed" []
    conflict = rejectedWrite path 409 "Conflict" []
    describes :: Text -> Text -> IO ()
    describes fragment line = do
        assertPlainAscii line
        assertContains fragment line
