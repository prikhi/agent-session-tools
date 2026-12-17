{- | The paging verdicts alone, without a server: where a REST listing
goes after a page, the last page named by the Link header and the check
against it, a connection decoded under either count key, its next cursor
and the count check.
-}
module AgentSessionTools.GitHub.Http.PagingTest
    ( tests
    ) where

import Data.Aeson (Key, Value, object, (.=))
import Data.Aeson.Types (Parser, parseEither, parseJSON)
import Data.List (isInfixOf)
import Data.Text (Text)
import Network.HTTP.Types (ResponseHeaders)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))
import Text.URI (URI)

import Data.Aeson qualified as Aeson
import Data.ByteString.Char8 qualified as BC
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Text.URI qualified as URI

import AgentSessionTools.GitHub.Failure (EntryCounts (..), PageCounts (..), PagingProblem (..))
import AgentSessionTools.GitHub.Internal.Http.Paging
    ( Connection (..)
    , PageStep (..)
    , countCheck
    , cursorStep
    , decodeConnection
    , decodePage
    , lastPage
    , pageStep
    , pagesCheck
    )


-- | The verdicts.
tests :: TestTree
tests =
    testGroup
        "Paging"
        [ testCase "no next link ends the listing; a next link on the base URL's host, on any path, to a new page is followed" $ do
            pageStep root [page 1] 100 [] @?= Right LastPage
            pageStep root [page 1] 100 (linkTo "next" $ page 2) @?= Right (NextPage $ page 2)
            pageStep root [page 1] 100 (linkTo "next" other) @?= Right (NextPage other)
        , testCase "a next link is refused after an empty page, off the host, or to a page already fetched" $ do
            pageStep root [page 1] 0 (linkTo "next" $ page 2) @?= Left EmptyPageWithNext
            pageStep root [page 1] 100 (linkTo "next" elsewhere) @?= Left (ForeignLink $ URI.render elsewhere)
            pageStep root [page 1, page 2] 100 (linkTo "next" $ page 1) @?= Left (RepeatedLink $ URI.render $ page 1)
        , testCase "the last page is the Link header's rel=last page parameter; none when the header names none" $ do
            lastPage (linkTo "last" $ page 7) @?= Just 7
            lastPage [("link", linkText "next" (page 2) <> ", " <> linkText "last" (page 7))] @?= Just 7
            lastPage (linkTo "next" $ page 2) @?= Nothing
            lastPage [] @?= Nothing
        , testCase "the pages walked are checked against the last page named; nothing named passes" $ do
            pagesCheck (Just 3) 3 @?= Right ()
            pagesCheck (Just 4) 3 @?= Left (PageCountMismatch PageCounts {named = 4, walked = 3})
            pagesCheck (Just 2) 3 @?= Left (PageCountMismatch PageCounts {named = 2, walked = 3})
            pagesCheck Nothing 1 @?= Right ()
        , testCase "a null page is an empty listing; an entry that does not decode names its type" $ do
            decodePage int "null" @?= Right []
            decodePage int "[1,2]" @?= Right [1, 2]
            either ("Int" `T.isInfixOf`) (const False) (decodePage int "[1,\"x\"]") @?= True
        , testCase "a connection decodes its nodes (null ones skipped), its page info and its total under the key given" $ do
            parseEither
                (decodeConnection "totalCount" int)
                (connectionValue "totalCount" [Just 1, Nothing, Just 2] True (Just "c1") 9)
                @?= Right Connection {nodes = [1, 2], hasNextPage = True, endCursor = Just "c1", totalCount = 9}
            parseEither (decodeConnection "filteredCount" int) (connectionValue "filteredCount" [Just 1] False Nothing 1)
                @?= Right Connection {nodes = [1], hasNextPage = False, endCursor = Nothing, totalCount = 1}
            either
                ("filteredCount" `isInfixOf`)
                (const False)
                (parseEither (decodeConnection "filteredCount" int) (connectionValue "totalCount" [] False Nothing 0))
                @?= True
        , testCase
            "a connection's next cursor: none at the end; the end cursor when more follows; refused after an empty page, without a cursor, or with one already used"
            $ do
                cursorStep [] (connection [1] False (Just "c1")) @?= Right Nothing
                cursorStep [] (connection [1] True (Just "c1")) @?= Right (Just "c1")
                cursorStep [] (connection [] True (Just "c1")) @?= Left EmptyPageWithNext
                cursorStep [] (connection [1] True Nothing) @?= Left NextPageWithoutCursor
                cursorStep ["c1"] (connection [1] True (Just "c1")) @?= Left (RepeatedLink "c1")
        , testCase "the entries collected are checked against the stated total" $ do
            countCheck 3 3 @?= Right ()
            countCheck 4 3 @?= Left (CountMismatch EntryCounts {stated = 4, collected = 3})
        ]
  where
    root = uri "https://api.github.test"
    page number = uri $ "https://api.github.test/items?per_page=100&page=" <> T.pack (show (number :: Int))
    other = uri "https://api.github.test/repositories/1/items?per_page=100&page=2"
    elsewhere = uri "https://elsewhere.test/items?page=2"
    connection nodes more cursor = Connection {nodes = nodes :: [Int], hasNextPage = more, endCursor = cursor, totalCount = 0}


uri :: Text -> URI
uri = either (error . show) id . URI.mkURI


-- | A Link header with one link.
linkTo :: BC.ByteString -> URI -> ResponseHeaders
linkTo rel target = [("link", linkText rel target)]


-- | One link of a Link header.
linkText :: BC.ByteString -> URI -> BC.ByteString
linkText rel target = "<" <> TE.encodeUtf8 (URI.render target) <> ">; rel=\"" <> rel <> "\""


-- | A connection object as GraphQL answers one, its count under the key.
connectionValue :: Key -> [Maybe Int] -> Bool -> Maybe Text -> Int -> Value
connectionValue countKey nodes more cursor total =
    object
        [ "nodes" .= map (maybe Aeson.Null Aeson.toJSON) nodes
        , "pageInfo" .= object ["hasNextPage" .= more, "endCursor" .= cursor]
        , countKey .= total
        ]


int :: Value -> Parser Int
int = parseJSON
