{- | Judging a listing's pages, purely: where a REST listing goes after a
page (its @Link@ header), where a GraphQL connection goes after a page
(its @pageInfo@), and the count checks: the pages walked against the
@last@ page the first reply named, and the entries collected against the
total GitHub stated. "AgentSessionTools.GitHub.Internal.Http" fetches
the pages and follows these verdicts.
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
    ) where

import Data.Aeson (Value (..), withObject, (.:), (.:?))
import Data.Aeson.Types (Parser, parseEither)
import Data.Foldable (toList)
import Data.List (isPrefixOf)
import Data.Text (Text)
import Network.HTTP.Link (Link, LinkParam (Rel), href, linkParams, parseLinkHeaderBS)
import Network.HTTP.Types (ResponseHeaders)
import Text.Read (readMaybe)
import Text.URI (URI)

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Text.URI qualified as URI

import AgentSessionTools.GitHub.Failure (PagingProblem (..))


-- | Decode a page's body, a JSON array of entries; a page that is @null@
-- itself has no entries. The failure is aeson's message, naming the
-- field.
decodePage :: (Value -> Parser a) -> LBS.ByteString -> Either Text [a]
decodePage decode body =
    either (Left . T.pack) Right $ Aeson.eitherDecode body >>= parseEither entriesOf
  where
    entriesOf = \case
        Null -> pure []
        v -> Aeson.withArray "page" (traverse decode . toList) v


-- | Where a REST listing goes after a page.
data PageStep
    = LastPage
    | NextPage URI
    deriving stock (Eq, Show)


-- | Judge a page from its headers: the API root links may stay under, the
-- pages fetched so far (this one included), how many entries this page
-- held. The listing ends at a page with no @rel="next"@ link ("Using
-- pagination in the REST API"); a next link is followed only when the
-- page held something, and when it stays under the API root and goes to
-- a page not fetched yet.
pageStep :: URI -> [URI] -> Int -> ResponseHeaders -> Either PagingProblem PageStep
pageStep apiRoot fetched onPage headers = case linkTo "next" headers of
    Nothing -> Right LastPage
    Just next
        | onPage == 0 -> Left EmptyPageWithNext
        | not (withinApi next) -> Left $ ForeignLink $ URI.render next
        | next `elem` fetched -> Left $ RepeatedLink $ URI.render next
        | otherwise -> Right $ NextPage next
  where
    withinApi link =
        URI.uriScheme apiRoot == URI.uriScheme link
            && URI.uriAuthority apiRoot == URI.uriAuthority link
            && pieces apiRoot `isPrefixOf` pieces link
    pieces = maybe [] (toList . snd) . URI.uriPath


-- | The number of the @rel="last"@ page the headers name (its @page@
-- query parameter), if they name one: GitHub names it on every page but
-- the last.
lastPage :: ResponseHeaders -> Maybe Int
lastPage headers = do
    link <- linkTo "last" headers
    page <- lookup "page" [(URI.unRText k, URI.unRText v) | URI.QueryParam k v <- URI.uriQuery link]
    readMaybe $ T.unpack page


-- | The pages walked against the @last@ page the first reply named: a
-- listing that stopped early, or ran past, cannot be trusted.
pagesCheck :: Maybe Int -> Int -> Either PagingProblem ()
pagesCheck named walked = case named of
    Just expected | expected /= walked -> Left $ PageCountMismatch expected walked
    _ -> Right ()


-- | The @rel@'s target in the @Link@ header, if any.
linkTo :: Text -> ResponseHeaders -> Maybe URI
linkTo rel headers = do
    raw <- lookup "link" headers
    links <- parseLinkHeaderBS raw :: Maybe [Link Text]
    target <- href <$> safeHead (filter isRel links)
    URI.mkURI target
  where
    isRel link = (Rel, rel) `elem` linkParams link
    safeHead = \case
        x : _ -> Just x
        [] -> Nothing


-- | One page of a GraphQL connection: its nodes, where the next page
-- starts, and the connection's stated size.
data Connection a = Connection
    { nodes :: [a]
    , hasNextPage :: Bool
    -- ^ @pageInfo.hasNextPage@.
    , endCursor :: Maybe Text
    -- ^ @pageInfo.endCursor@, the cursor for the last node on the page.
    , totalCount :: Int
    }
    deriving stock (Eq, Show)


-- | A connection object with @nodes@, @pageInfo { hasNextPage endCursor }@
-- and @totalCount@ ("Using pagination in the GraphQL API"); a @null@
-- node is skipped.
decodeConnection :: (Value -> Parser a) -> Value -> Parser (Connection a)
decodeConnection decode = withObject "connection" $ \o -> do
    nodes <- o .: "nodes" >>= Aeson.withArray "nodes" (traverse decode . filter (/= Null) . toList)
    (hasNextPage, endCursor) <-
        o .: "pageInfo" >>= withObject "pageInfo" (\p -> (,) <$> p .: "hasNextPage" <*> p .:? "endCursor")
    totalCount <- o .: "totalCount"
    pure Connection {nodes, hasNextPage, endCursor, totalCount}


-- | Where a connection goes after a page: the cursors used so far, and the
-- page. A next page is asked for only when this page held something and
-- its cursor was not used yet; a next page with no cursor is a repeated
-- (empty) link.
cursorStep :: [Text] -> Connection a -> Either PagingProblem (Maybe Text)
cursorStep used page
    | not page.hasNextPage = Right Nothing
    | null page.nodes = Left EmptyPageWithNext
    | otherwise = case page.endCursor of
        Nothing -> Left $ RepeatedLink ""
        Just cursor
            | cursor `elem` used -> Left $ RepeatedLink cursor
            | otherwise -> Right $ Just cursor


-- | The entries collected against the total GitHub stated.
countCheck :: Int -> Int -> Either PagingProblem ()
countCheck expected received
    | expected /= received = Left $ CountMismatch expected received
    | otherwise = Right ()
