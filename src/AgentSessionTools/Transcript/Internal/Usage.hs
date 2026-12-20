{- | What @transcript usage@ decides, pure: the tokens per model of a
file's assistant records with the count of the records left out
('tokensByModel': each message counted once by its id, the last
record's usage kept, and a record lacking its id, model or usage
counted, not summed), the merge of the main file's and the subagents'
sums ('mergeSums'), the price of a model's tokens at the profile's rows
('priceOf': exact in 'Rational', rounded half-even once to the
microdollar) and the priced rows a report carries ('pricedModels',
sorted by model name).
-}
module AgentSessionTools.Transcript.Internal.Usage
    ( TokenSums (..)
    , tokensByModel
    , mergeSums
    , addTokens
    , priceOf
    , pricedModels
    ) where

import Data.Fixed (Fixed (..), Micro, resolution)
import Data.Map.Strict (Map)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Profile.Types (ModelName, ModelPrices (..), Price (unPrice))
import AgentSessionTools.Transcript.Internal.Wire (AssistantData (..), MessageId, Record (..))
import AgentSessionTools.Transcript.Types (Cost (..), ModelUsage (..), Tokens (..))


-- | A file's tokens per model, the records the sums left out and the
-- one-hour cache tier's tokens.
data TokenSums = TokenSums
    { byModel :: Map ModelName Tokens
    -- ^ The tokens per model, one entry per model seen.
    , leftOut :: Int
    -- ^ The assistant records left out of the sums: no message id, no
    -- model or no usage.
    , cacheWriteOneHour :: Int
    -- ^ The one-hour cache tier's tokens of the messages summed.
    }
    deriving stock (Eq, Show)


-- | What one message's last record holds: its model, its usage and its
-- one-hour cache tier's tokens.
data KeptUsage = KeptUsage
    { model :: ModelName
    -- ^ The message's model.
    , usage :: Tokens
    -- ^ Its usage, the last record's.
    , cacheWriteOneHour :: Int
    -- ^ Its one-hour cache tier's tokens, the last record's.
    }


-- | The tokens per model of a file's assistant records, and the records
-- left out: the records with an id, a model and a usage, each message
-- counted once by its id with the last record's usage kept (the last
-- record of a message carries its final usage), then summed per model,
-- with the one-hour tier's tokens summed beside; a record lacking an
-- id, a model or a usage is counted, not summed; a record of another
-- kind is neither. From two records of id @m@ (output 4, then 348) and
-- one of id @n@ (output 10), all of model @x@, with one record of model
-- null, the sums are @x@ at output 358 and 1 left out.
tokensByModel :: [Record] -> TokenSums
tokensByModel records =
    TokenSums
        { byModel = Map.fromListWith addTokens [(kept.model, kept.usage) | kept <- Map.elems byId]
        , leftOut
        , cacheWriteOneHour = sum [kept.cacheWriteOneHour | kept <- Map.elems byId]
        }
  where
    (byId, leftOut) = foldl' step (Map.empty, 0) records
    -- insert replaces, so a message's last record in file order wins.
    step :: (Map MessageId KeptUsage, Int) -> Record -> (Map MessageId KeptUsage, Int)
    step (kept, count) = \case
        AssistantRecord assistant -> case (assistant.messageId, assistant.model, assistant.usage) of
            (Just messageId, Just model, Just usage) ->
                ( Map.insert messageId KeptUsage {model, usage, cacheWriteOneHour = assistant.cacheWriteOneHour} kept
                , count
                )
            _ -> (kept, count + 1)
        UserRecord _ -> (kept, count)
        AttachmentRecord _ -> (kept, count)
        QueueOperationRecord _ -> (kept, count)
        Other _ -> (kept, count)


-- | Several files' tokens per model as one: each model's counts summed
-- across the files. From a main file with @x@ at input 100 and a
-- subagent file with @x@ at input 10 and @y@ at input 1, the merge is
-- @x@ at input 110 and @y@ at input 1.
mergeSums :: [Map ModelName Tokens] -> Map ModelName Tokens
mergeSums = Map.unionsWith addTokens


-- | Two counts summed by kind.
addTokens :: Tokens -> Tokens -> Tokens
addTokens left right =
    Tokens
        { input = left.input + right.input
        , cacheWrite = left.cacheWrite + right.cacheWrite
        , cacheRead = left.cacheRead + right.cacheRead
        , output = left.output + right.output
        }


-- | A model's tokens priced at the profile's row for it: each count
-- times its price over a million, summed exactly in 'Rational' (the
-- price as the profile's number, 'toRational' of its 'Double'), then
-- rounded half-even once to the microdollar, the unit 'Micro' holds; a
-- model with no tokens at all costs 0 whether the profile has a row for
-- it or not (the @\<synthetic\>@ model's records carry zeros); else
-- 'Nothing' when the profile has no row for the model. From 1,234,567
-- input tokens at 3 USD per million and nothing else, the cost is
-- 3.703701 USD; from 1 token at 0.5 USD per million, 0.000000 (half a
-- microdollar, to even).
priceOf :: Map ModelName ModelPrices -> ModelName -> Tokens -> Maybe Cost
priceOf prices model tokens
    | tokens == noTokens = Just $ Cost 0
    | otherwise = costAt <$> Map.lookup model prices
  where
    costAt row = Cost $ MkFixed $ microdollars row
    microdollars row = round $ dollars row * microdollarsPerDollar
    dollars row =
        sum
            [ part tokens.input row.input
            , part tokens.cacheWrite row.cacheWrite
            , part tokens.cacheRead row.cacheRead
            , part tokens.output row.output
            ]
    part count price = fromIntegral count * toRational price.unPrice / tokensPerPriceUnit
    noTokens = Tokens {input = 0, cacheWrite = 0, cacheRead = 0, output = 0}


-- | The tokens one price covers: the profile's prices are USD per
-- million tokens.
tokensPerPriceUnit :: Rational
tokensPerPriceUnit = 1000000


-- | The microdollars in a dollar: 'Micro''s own resolution, so the
-- constant follows the type.
microdollarsPerDollar :: Rational
microdollarsPerDollar = fromInteger $ resolution (0 :: Micro)


-- | The sums as a report's rows, one per model in name order, each
-- priced through 'priceOf'. From sums of @y@ and @x@ at the same prices
-- the rows are @x@ then @y@.
pricedModels :: Map ModelName ModelPrices -> Map ModelName Tokens -> [ModelUsage]
pricedModels prices sums =
    [ModelUsage {model, tokens, cost = priceOf prices model tokens} | (model, tokens) <- Map.toAscList sums]
