{- | What @transcript usage@ decides, pure: the tokens per model of a
file's assistant records, deduped by message id ('tokensByModel': one
message spans several records, and the last carries its final usage),
the merge of the main file's and the subagents' sums ('mergeSums'), the
price of a model's tokens at the profile's rows ('priceOf': exact in
'Rational', rounded half-even once to the microdollar) and the priced
rows a report carries ('pricedModels', sorted by model name).
-}
module AgentSessionTools.Transcript.Internal.Usage
    ( TokenSums (..)
    , tokensByModel
    , mergeSums
    , addTokens
    , priceOf
    , pricedModels
    ) where

import Data.Fixed (Fixed (..))
import Data.Map.Strict (Map)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Profile.Types (ModelName, ModelPrices (..), Price (unPrice))
import AgentSessionTools.Transcript.Internal.Wire (AssistantData (..), Record (..))
import AgentSessionTools.Transcript.Types (Cost (..), ModelUsage (..), Tokens (..))


-- | A file's tokens per model, and the records the sums left out.
data TokenSums = TokenSums
    { byModel :: Map ModelName Tokens
    -- ^ The tokens per model, one entry per model seen.
    , withoutUsage :: Int
    -- ^ The assistant records left out: a null or missing message id,
    -- model or usage.
    }
    deriving stock (Eq, Show)


-- | The tokens per model of a file's assistant records: the records with
-- an id, a model and a usage, deduped by id with the last record's
-- usage kept (the first records of a message carry the stream-start
-- usage, an output of a few tokens, and the last its final one, in the
-- subagent files of older harness versions; in a main file every
-- record of a message carries the same usage, so last and first agree),
-- then summed per model; the records lacking an id, a model or a usage
-- are counted, not summed. A record of another kind is neither. From
-- two records of id @m@ (output 4, then 348) and one of id @n@ (output
-- 10), all of model @x@, with one record of model null, the sums are
-- @x@ at output 358 and 1 left out.
tokensByModel :: [Record] -> TokenSums
tokensByModel records = TokenSums {byModel = Map.fromListWith addTokens $ Map.elems messages, withoutUsage}
  where
    (messages, withoutUsage) = foldl' step (Map.empty, 0) records
    step (held, leftOut) = \case
        AssistantRecord assistant -> case (assistant.messageId, assistant.model, assistant.usage) of
            (Just messageId, Just model, Just usage) -> (Map.insert messageId (model, usage) held, leftOut)
            _ -> (held, leftOut + 1)
        UserRecord _ -> (held, leftOut)
        AttachmentRecord _ -> (held, leftOut)
        QueueOperationRecord _ -> (held, leftOut)
        Other _ -> (held, leftOut)


-- | Several files' tokens per model as one: each model's counts summed
-- across the files. From a main file with @x@ at input 100 and a
-- subagent file with @x@ at input 10 and @y@ at input 1, the merge is
-- @x@ at input 110 and @y@ at input 1.
mergeSums :: [Map ModelName Tokens] -> Map ModelName Tokens
mergeSums = Map.unionsWith addTokens


-- | Two counts summed by kind.
addTokens :: Tokens -> Tokens -> Tokens
addTokens first' second =
    Tokens
        { input = first'.input + second.input
        , cacheWrite = first'.cacheWrite + second.cacheWrite
        , cacheRead = first'.cacheRead + second.cacheRead
        , output = first'.output + second.output
        }


-- | A model's tokens priced at the profile's row for it: each count
-- times its price over a million, summed exactly in 'Rational' (the
-- price as the profile's number, 'toRational' of its 'Double'), then
-- rounded half-even once to the microdollar; 'Nothing' when the profile
-- has no row for the model. From 1,234,567 input tokens at 3 USD per
-- million and nothing else, the cost is 3.703701 USD; from 1 token at
-- 0.5 USD per million, 0.000000 (half a microdollar, to even).
priceOf :: Map ModelName ModelPrices -> ModelName -> Tokens -> Maybe Cost
priceOf prices model tokens = costAt <$> Map.lookup model prices
  where
    costAt row = Cost $ MkFixed $ round $ usd row * microdollarsPerDollar
    usd row =
        sum
            [ part tokens.input row.input
            , part tokens.cacheWrite row.cacheWrite
            , part tokens.cacheRead row.cacheRead
            , part tokens.output row.output
            ]
    part count price = fromIntegral count * toRational price.unPrice / tokensPerPrice
    tokensPerPrice = 1000000 :: Rational
    microdollarsPerDollar = 1000000 :: Rational


-- | The sums as a report's rows, one per model in name order, each
-- priced through 'priceOf'. From sums of @y@ and @x@ at the same prices
-- the rows are @x@ then @y@.
pricedModels :: Map ModelName ModelPrices -> Map ModelName Tokens -> [ModelUsage]
pricedModels prices sums =
    [ModelUsage {model, tokens, cost = priceOf prices model tokens} | (model, tokens) <- Map.toAscList sums]
