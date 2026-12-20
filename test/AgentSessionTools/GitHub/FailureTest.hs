{- | The one line of every GitHub failure, by enumeration through its
describer: every 'ApiFailure' constructor and every 'PagingProblem'
constructor, each line ASCII and naming its cause; and the exit every
'ApiFailure' constructor stands for, by enumeration through
'apiFailureExit'.
-}
module AgentSessionTools.GitHub.FailureTest
    ( tests
    ) where

import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase)

import AgentSessionTools.Assert (assertContains, assertPlainAscii)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , EntryCounts (..)
    , PageCounts (..)
    , PagingProblem (..)
    , RejectedWrite (..)
    , TransportProblem (..)
    , apiFailureExit
    , describeApiFailure
    , describePagingProblem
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
                , (Rejected rejected, "GitHub refused the write (422): Validation Failed; m1; m2")
                , (Rejected rejected {errors = []}, "GitHub refused the write (422): Validation Failed")
                ]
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
        ]
  where
    -- A write GitHub refused with two errors.
    rejected =
        RejectedWrite
            { path = apiPath ["repos", "x"]
            , status = 422
            , message = "Validation Failed"
            , errors = ["m1", "m2"]
            }
    describes :: Text -> Text -> IO ()
    describes fragment line = do
        assertPlainAscii line
        assertContains fragment line
