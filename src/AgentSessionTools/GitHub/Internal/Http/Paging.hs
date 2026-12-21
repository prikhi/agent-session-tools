{- | Judging a listing's pages, purely: where a REST listing goes after a
page (its @Link@ header), where a GraphQL connection goes after a page
(its @pageInfo@), the window judge a connection's pages pass through,
and the count checks: the pages walked against the @last@ page the first
reply named, and the entries collected against the total GitHub stated;
and the decoders of one page: a REST page's array ('decodePage') and a
connection's page ('Connection', 'decodeConnection').
-}
module AgentSessionTools.GitHub.Internal.Http.Paging
    ( -- * REST
      decodePage
    , PageStep (..)
    , pageStep
    , lastPage
    , pagesCheck

      -- * GraphQL
    , Connection (..)
    , decodeConnection
    , cursorStep
    , countCheck
    , WindowCut (..)
    ) where

import Data.Aeson (Key, Value (..), withObject, (.:), (.:?))
import Data.Aeson.Types (Parser, parseEither)
import Data.Foldable (toList)
import Data.List (find)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Network.HTTP.Link (Link, LinkParam (Rel), href, linkParams, parseLinkHeaderBS)
import Network.HTTP.Types (ResponseHeaders)
import Text.Read (readMaybe)
import Text.URI (URI)

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Text.URI qualified as URI

import AgentSessionTools.GitHub.Failure (EntryCounts (..), PageCounts (..), PagingProblem (..))


-- | Decode a page's body, a JSON array of entries; a page that is @null@
-- itself has no entries. The failure is aeson's message, naming the
-- field. From @[1,2]@ with a number decoder the entries are @[1, 2]@.
decodePage :: (Value -> Parser a) -> LBS.ByteString -> Either Text [a]
decodePage decode body =
    either (Left . T.pack) Right $ Aeson.eitherDecode body >>= parseEither entriesOf
  where
    entriesOf = \case
        Null -> pure []
        value -> Aeson.withArray "page" (traverse decode . toList) value


-- | Where a REST listing goes after a page.
data PageStep
    = -- | The listing ends here.
      LastPage
    | -- | The next page is at this link.
      NextPage URI
    deriving stock (Eq, Show)


-- | Judge a page from its headers: the base URL links may stay under, the
-- pages fetched so far (this one included), how many entries this page
-- held. The listing ends at a page with no @rel="next"@ link ("Using
-- pagination in the REST API"); a next link is followed only when the
-- page held something, and when it stays on the base URL's scheme and
-- host (a base URL has no path, so there is no path to stay under) and
-- goes to a page not fetched yet. From a page of 100 entries linking to
-- @https://api.github.test/items?page=2@ under that host the step is
-- 'NextPage' there.
pageStep :: URI -> [URI] -> Int -> ResponseHeaders -> Either PagingProblem PageStep
pageStep baseUrl fetched onPage headers = case linkTo "next" headers of
    Nothing -> Right LastPage
    Just next
        | onPage == 0 -> Left EmptyPageWithNext
        | not (sameHost next) -> Left $ ForeignLink $ URI.render next
        | next `elem` fetched -> Left $ RepeatedLink $ URI.render next
        | otherwise -> Right $ NextPage next
  where
    sameHost link =
        URI.uriScheme baseUrl == URI.uriScheme link
            && URI.uriAuthority baseUrl == URI.uriAuthority link


-- | The number of the @rel="last"@ page the headers name (its @page@
-- query parameter), if they name one: GitHub names it on every page but
-- the last.
lastPage :: ResponseHeaders -> Maybe Int
lastPage headers = do
    link <- linkTo "last" headers
    page <- lookup "page" $ mapMaybe parameter $ URI.uriQuery link
    readMaybe $ T.unpack page
  where
    parameter = \case
        URI.QueryParam key value -> Just (URI.unRText key, URI.unRText value)
        URI.QueryFlag _ -> Nothing


-- | The pages walked against the @last@ page the first reply named: a
-- listing that stopped early, or ran past, cannot be trusted.
pagesCheck :: Maybe Int -> Int -> Either PagingProblem ()
pagesCheck named walked = case named of
    Just expected | expected /= walked -> Left $ PageCountMismatch PageCounts {named = expected, walked}
    _ -> Right ()


-- | The @rel@'s target in the @Link@ header, if any.
linkTo :: Text -> ResponseHeaders -> Maybe URI
linkTo rel headers = do
    raw <- lookup "link" headers
    links <- parseLinkHeaderBS raw :: Maybe [Link Text]
    target <- href <$> find isRel links
    URI.mkURI target
  where
    isRel link = (Rel, rel) `elem` linkParams link


-- | One page of a GraphQL connection (GitHub's word for a paged list, not
-- a network connection): its nodes, where the next page starts, and the
-- connection's stated size.
data Connection a = Connection
    { nodes :: [a]
    -- ^ The page's entries.
    , hasNextPage :: Bool
    -- ^ @pageInfo.hasNextPage@.
    , endCursor :: Maybe Text
    -- ^ @pageInfo.endCursor@, the cursor for the last node on the page.
    , totalCount :: Int
    -- ^ The size GitHub stated, under the key the decoder was given.
    }
    deriving stock (Eq, Show)


-- | A connection object with @nodes@, @pageInfo { hasNextPage endCursor }@
-- and its count under the key given (@totalCount@ for most connections,
-- @filteredCount@ for the timeline; "Using pagination in the GraphQL
-- API"); a @null@ node is skipped. From @{nodes: [1, null, 2], pageInfo:
-- {hasNextPage: true, endCursor: "c1"}, totalCount: 9}@ with the key
-- @totalCount@ the page holds @[1, 2]@, continues at @c1@ and states 9.
decodeConnection :: Key -> (Value -> Parser a) -> Value -> Parser (Connection a)
decodeConnection countKey decode = withObject "connection" $ \object -> do
    nodes <- object .: "nodes" >>= Aeson.withArray "nodes" (traverse decode . filter (/= Null) . toList)
    (hasNextPage, endCursor) <-
        object .: "pageInfo"
            >>= withObject "pageInfo" (\info -> (,) <$> info .: "hasNextPage" <*> info .:? "endCursor")
    totalCount <- object .: countKey
    pure Connection {nodes, hasNextPage, endCursor, totalCount}


-- | Where a connection goes after a page: the cursors used so far, and the
-- page. A next page is asked for only when this page held something, it
-- names a cursor, and the cursor was not used yet.
cursorStep :: [Text] -> Connection a -> Either PagingProblem (Maybe Text)
cursorStep used page
    | not page.hasNextPage = Right Nothing
    | null page.nodes = Left EmptyPageWithNext
    | otherwise = case page.endCursor of
        Nothing -> Left NextPageWithoutCursor
        Just cursor
            | cursor `elem` used -> Left $ RepeatedLink cursor
            | otherwise -> Right $ Just cursor


-- | The entries collected against the total GitHub stated.
countCheck :: Int -> Int -> Either PagingProblem ()
countCheck stated collected
    | stated /= collected = Left $ CountMismatch EntryCounts {stated, collected}
    | otherwise = Right ()


-- | A page's nodes judged against a window: what a connection's reader
-- keeps of a page, and whether the listing goes on.
data WindowCut a
    = -- | Every node is within the window; the listing may go on.
      AllWithin [a]
    | -- | The nodes within the window; the page held an older one, so the
      -- listing ends here, read short.
      ReadShort [a]
    deriving stock (Eq, Show)
