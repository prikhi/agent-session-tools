{- | The one line of every GitHub failure, by enumeration through its
describer: every 'ApiFailure' constructor and every 'PagingProblem'
constructor, each line ASCII and naming its cause, and the line of a
refusal of the token for every 'ChallengeReply', with GitHub's words and
without, as its why for a stop line ('challengedWords') too; a message
that names nothing as no words ('saidOf'); the exit every 'ApiFailure'
constructor stands for, by enumeration through 'apiFailureExit'; and
whether each may pass on its own, by enumeration through
'transientFailure'.
-}
module AgentSessionTools.GitHub.FailureTest
    ( tests
    ) where

import Data.Maybe (isJust)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import AgentSessionTools.Assert (assertContains, assertPlainAscii)
import AgentSessionTools.Build (codedError, rejectedWrite)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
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
    , challengedWords
    , describeApiFailure
    , describePagingProblem
    , parseRejectedCode
    , rejectedCodeName
    , rejectedWords
    , saidOf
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
                , (forbidden, "refused the token")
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
        , testCase
            ( "a refusal of the token names its reply, a 401 as 401, a 403 as 403, a GraphQL error by its types,"
                <> " then GitHub's words marked off as GitHub's where it gave any, and no advice"
            )
            $ do
                let graphQLTypes = "(a GraphQL error typed FORBIDDEN or INSUFFICIENT_SCOPES)"
                    -- Each reply, GitHub's words or none, and the line's end after
                    -- the phrase every refusal of the token opens with.
                    lineEndings =
                        [ (Unauthorized, Just "Bad credentials", "(401); GitHub said: Bad credentials")
                        , (Unauthorized, Nothing, "(401)")
                        , (Forbidden, Just "Must have admin rights", "(403); GitHub said: Must have admin rights")
                        , (Forbidden, Nothing, "(403)")
                        ,
                            ( GraphQLForbidden
                            , Just "Resource not accessible"
                            , graphQLTypes <> "; GitHub said: Resource not accessible"
                            )
                        , (GraphQLForbidden, Nothing, graphQLTypes)
                        ]
                -- Each reply once with GitHub's words and once without, in the sum's order.
                assertEqual
                    "each ChallengeReply has a row with words and a row without; add both rows for a new reply"
                    [(how, worded) | how <- [minBound .. maxBound], worded <- [True, False]]
                    [(how, isJust said) | (how, said, _) <- lineEndings]
                mapM_
                    ( \(how, said, ending) -> do
                        let line = describeApiFailure $ Challenged Challenge {how, said}
                        assertPlainAscii line
                        assertEqual (show (how, said)) ("GitHub refused the token or the account " <> ending) line
                    )
                    lineEndings
        , testCase
            ( "a refusal's why for a stop line is its reply, a 401's meaning, then GitHub's words marked off as"
                <> " GitHub's where it gave any; no endpoint's reading of a 403"
            )
            $ do
                let graphQLTypes = "a GraphQL error typed FORBIDDEN or INSUFFICIENT_SCOPES"
                    -- Each reply, GitHub's words or none, and the why.
                    whys =
                        [
                            ( Unauthorized
                            , Just "Bad credentials"
                            , "a 401, the token was not accepted; GitHub said: Bad credentials"
                            )
                        , (Unauthorized, Nothing, "a 401, the token was not accepted")
                        , (Forbidden, Just "Must have admin rights", "a 403; GitHub said: Must have admin rights")
                        , (Forbidden, Nothing, "a 403")
                        , (GraphQLForbidden, Just "a; b", graphQLTypes <> "; GitHub said: a; b")
                        , (GraphQLForbidden, Nothing, graphQLTypes)
                        ]
                assertEqual
                    "each ChallengeReply has a row with words and a row without; add both rows for a new reply"
                    [(how, worded) | how <- [minBound .. maxBound], worded <- [True, False]]
                    [(how, isJust said) | (how, said, _) <- whys]
                mapM_
                    ( \(how, said, why) -> do
                        let words' = challengedWords Challenge {how, said}
                        assertPlainAscii words'
                        assertEqual (show (how, said)) why words'
                    )
                    whys
        , testCase "a message empty or of white space alone is no words; any other is kept as sent" $ do
            saidOf "" @?= Nothing
            saidOf "   " @?= Nothing
            saidOf " \t\n" @?= Nothing
            saidOf "Bad credentials" @?= Just "Bad credentials"
            saidOf "  Spaced " @?= Just "  Spaced "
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
                , (forbidden, Unreachable)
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
                , (forbidden, WriteRefused)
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
        , testCase "whether each failure may pass on its own, by enumeration: no reply, a 5xx, a cut listing" $
            mapM_
                (\(failure, expected) -> assertEqual (show failure) expected $ transientFailure failure)
                [ (NoReply ConnectionRefused, True)
                , (NoReply ResponseTimedOut, True)
                , (ServerError 502, True)
                , (NotFound path, False)
                , (RateLimited $ Seconds 9, False)
                , (forbidden, False)
                , (Undecodable "field", False)
                , (UnexpectedStatus 302, False)
                , (DownloadFailed 403, False)
                , (PagingBroken SearchIncomplete, True)
                , (PagingBroken EmptyPageWithNext, False)
                , (PagingBroken $ CountMismatch EntryCounts {stated = 4, collected = 3}, True)
                , (PagingBroken $ PageCountMismatch PageCounts {named = 4, walked = 3}, True)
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
    -- A 403 refusing the token, with GitHub's words.
    forbidden = Challenged Challenge {how = Forbidden, said = Just "Must have admin rights"}
    describes :: Text -> Text -> IO ()
    describes fragment line = do
        assertPlainAscii line
        assertContains fragment line
