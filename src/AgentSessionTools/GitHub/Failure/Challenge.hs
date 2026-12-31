{- | GitHub's refusal of the token or the account: how GitHub refused
('Challenge', its reply a 'ChallengeReply'), and GitHub's words, a
message that names nothing dropped ('saidOf'); the refusal as one line
('challengeLine'), as a stop line's why ('challengedWords'), and
GitHub's words marked off from the tool's own ('saidAfter').
-}
module AgentSessionTools.GitHub.Failure.Challenge
    ( Challenge (..)
    , ChallengeReply (..)
    , saidOf
    , challengeLine
    , challengedWords
    , saidAfter
    ) where

import Data.Text (Text)

import Data.Text qualified as T


-- | What GitHub answered when it refused the token or the account: how
-- it refused, and GitHub's own words where the body carried any.
data Challenge = Challenge
    { how :: ChallengeReply
    -- ^ How GitHub refused: the reply the refusal came in.
    , said :: Maybe Text
    -- ^ GitHub's words, kept as sent: the top-level @message@ of a 401's or
    -- 403's body, whatever the request, or the messages of the GraphQL
    -- errors typed @FORBIDDEN@ or @INSUFFICIENT_SCOPES@ that carry one,
    -- joined by @; @. It is 'Nothing' when the body is not a JSON object
    -- with a @message@ string, when no such GraphQL error carries a
    -- message, or when every message is empty or white space alone
    -- ('saidOf').
    }
    deriving stock (Eq, Show)


-- | How GitHub refused the token or the account: one constructor per
-- reply a refusal comes in, so a line never names a status the reply did
-- not carry.
data ChallengeReply
    = -- | A 401, to any request: GitHub did not accept the token.
      Unauthorized
    | -- | A 403, to any request, that is not a rate limit as @rateLimitOf@
      -- reads one (no @retry-after@, and no remaining budget of zero): the
      -- token or the account may not do this (the token's scope, a
      -- resource the account cannot reach, or an endpoint's own refusal).
      -- GitHub's secondary rate limit may come as such a 403 ("Rate limits
      -- for the REST API", "Exceeding the rate limit"); it reads as this
      -- refusal, and GitHub's words then name the limit.
      Forbidden
    | -- | An HTTP 200 whose GraphQL @errors@ hold at least one typed
      -- @FORBIDDEN@ or @INSUFFICIENT_SCOPES@, and none typed
      -- @RATE_LIMITED@.
      GraphQLForbidden
    deriving stock (Eq, Show, Bounded, Enum)


-- | One message of GitHub's as words: the message as sent, or 'Nothing'
-- when it is empty or white space alone, since such a message names
-- nothing. From @Bad credentials@ it is @Just "Bad credentials"@; from
-- @"   "@, 'Nothing'.
saidOf :: Text -> Maybe Text
saidOf message
    | T.null (T.strip message) = Nothing
    | otherwise = Just message


-- | A refusal of the token or the account as one line: the reply it came
-- in, then GitHub's words after @; GitHub said: @ where it gave any,
-- ending the line ('saidAfter'). From a 401 saying @Bad credentials@ it
-- is @GitHub refused the token or the account (401); GitHub said: Bad
-- credentials@; from a 403 with no words, @GitHub refused the token or
-- the account (403)@. No advice follows, since every stop that prints the
-- line names @doctor@ on its next line.
challengeLine :: Challenge -> Text
challengeLine challenge =
    "GitHub refused the token or the account ("
        <> challengeReplyWords challenge.how
        <> ")"
        <> saidAfter challenge.said


-- | A refusal of the token or the account as the why of a stop line whose
-- what says the refusal already: the reply it came in, what a 401 means,
-- then GitHub's words after @; GitHub said: @ where it gave any
-- ('saidAfter'). No endpoint's own reading of a 403 is in it; a stop that
-- has one composes its own why. From a 401 saying @Bad credentials@ it is
-- @a 401, the token was not accepted; GitHub said: Bad credentials@; from
-- a 403 with no words, @a 403@.
challengedWords :: Challenge -> Text
challengedWords challenge = replyWords <> saidAfter challenge.said
  where
    replyWords = case challenge.how of
        Unauthorized -> "a 401, the token was not accepted"
        Forbidden -> "a 403"
        GraphQLForbidden -> challengeReplyWords GraphQLForbidden


-- | GitHub's words marked off from the tool's own, to end a line:
-- @; GitHub said: @ then the words, or nothing where GitHub gave none.
-- From @Just "Bad credentials"@ it is @; GitHub said: Bad credentials@;
-- from 'Nothing', the empty text.
saidAfter :: Maybe Text -> Text
saidAfter = maybe "" ("; GitHub said: " <>)


-- | The reply a refusal came in, as a line names it: the status of a 401
-- or 403, whatever the request; a GraphQL refusal, which came in a 200,
-- by the two types it may carry, given together. From 'Forbidden' it is
-- @403@.
challengeReplyWords :: ChallengeReply -> Text
challengeReplyWords = \case
    Unauthorized -> "401"
    Forbidden -> "403"
    GraphQLForbidden -> "a GraphQL error typed FORBIDDEN or INSUFFICIENT_SCOPES"
