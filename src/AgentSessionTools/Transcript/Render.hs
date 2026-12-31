{- | The text of the @transcript@ reports: the usage report's verdict
with the session's cost, a WARN line when the one-hour tier of the
cache-write tokens was priced at the five-minute rate, then a heading
and one aligned line per model, then @subagents:@ and each subagent's
heading with its own lines per model; the turns report's verdict with
the counts, then per turn a heading line (its time, its channels) and
its text as an indented block. The tool's own words are ASCII; a
session's id, a model's name and a subagent's name and description,
which it echoes, are folded by 'plainText' (a control that would break
a line is shown as @?@), and a turn's text goes through 'bodyLines'
(each line folded and indented, a line end's carriage return dropped),
while the JSON form keeps them exact. A cost prints to the cent
('centsText', half-even from the microdollar); a model with no price
row prints WARN. The first line is the verdict.
-}
module AgentSessionTools.Transcript.Render
    ( renderUsage
    , renderTurns
    ) where

import Data.Fixed (Centi, Fixed (..), showFixed)
import Data.List (mapAccumL)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Data.Time (UTCTime, defaultTimeLocale, formatTime)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Profile.Types (ModelName (..))
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (Padding (..), aligned, count, plainText, showText)
import AgentSessionTools.Transcript.Types
    ( Cost (..)
    , ModelUsage (..)
    , SessionId (..)
    , SubagentName (..)
    , SubagentUsage (..)
    , Tokens (..)
    , Turn (..)
    , TurnsReport (..)
    , UsageReport (..)
    , channelWord
    )


-- | The usage report as text. The first line is the verdict: @OK:
-- \<id\> \<cost\> USD, \<n\> models, \<m\> subagents@, the cost the sum
-- of every priced model to the cent; @WARN@ in place of @OK@ when a
-- model's row carries no cost (a model with tokens and no price row;
-- a row of no tokens is priced at 0, by
-- 'AgentSessionTools.Transcript.Internal.Usage.priceOf'), with
-- @(\<j\> without a price row)@
-- after the model count; @, \<k\> records left out@ at the end when
-- any assistant record lacked its id, model or usage. Then, when the
-- one-hour tier of the cache-write tokens is not 0, one line @WARN:
-- \<t\> one-hour cache-write tokens priced at the five-minute rate@
-- (the cost is a floor: the profile's one @cache-write@ price is the
-- five-minute tier's). Then the heading @model  input  cache write  cache
-- read  output  cost@ and one line per model in aligned columns
-- (the counts right-aligned, the cost as it is; @WARN no price row@
-- for a model without one); then @subagents:@ and, per subagent, its
-- name with its description in double quotes when known, then its
-- lines per model indented two spaces in the same columns. From a
-- session @s@ of one model @x@ at 1 input token and nothing else,
-- priced at 3 USD per million, with no subagent, the text is @OK: s
-- 0.00 USD, 1 model, 0 subagents@, the heading, @x  1  0  0  0  0.00@
-- with its columns padded, and @subagents:@.
renderUsage :: UsageReport -> Text
renderUsage report =
    T.unlines $
        [verdict]
            <> oneHourWarning
            <> headingLines
            <> sessionLines
            <> subagentLines
  where
    priced = mapMaybe (.cost) report.byModel
    unpriced = length report.byModel - length priced
    total = Cost $ sum $ map (.unCost) priced
    verdict =
        (if unpriced == 0 then "OK: " else "WARN: ")
            <> plainText report.session.unSessionId
            <> " "
            <> centsText total
            <> " USD, "
            <> count (length report.byModel) "model"
            <> (if unpriced == 0 then "" else " (" <> showText unpriced <> " without a price row)")
            <> ", "
            <> count (length report.subagents) "subagent"
            <> leftOutClause
    leftOutClause
        | report.leftOut == 0 = ""
        | otherwise = ", " <> count report.leftOut "record" <> " left out"
    oneHourWarning =
        [ "WARN: "
            <> showText report.cacheWriteOneHour
            <> " one-hour cache-write tokens priced at the five-minute rate"
        | report.cacheWriteOneHour /= 0
        ]
    subagentLines = "subagents:" : concat (snd $ mapAccumL subagentBlock afterSession report.subagents)
    -- A subagent's heading and its own model lines, taken off the front
    -- of the lines not yet handed out; the rest go on to the next
    -- subagent.
    subagentBlock remaining subagent =
        let (own, rest) = splitAt (length subagent.byModel) remaining
         in (rest, subagentHeading subagent : own)
    subagentHeading subagent =
        plainText subagent.name.unSubagentName
            <> maybe "" (\description -> " \"" <> plainText description <> "\"") subagent.description
    columns = ["model", "input", "cache write", "cache read", "output", "cost"]
    -- The heading row, then every model row: the session's, then each
    -- subagent's.
    rows = columns : (sessionCells <> concatMap subagentCells report.subagents)
    sessionCells = map (modelCells "") report.byModel
    subagentCells subagent = map (modelCells "  ") subagent.byModel
    -- One 'aligned' call lays out every row, so one set of widths aligns
    -- them all: the first column left-aligned, the counts right-aligned,
    -- the cost as it is. Its lines come back in the rows' order, and the
    -- two splits cut them back into the heading, the session's lines and
    -- the subagents' lines.
    (headingLines, afterHeading) = splitAt 1 $ aligned (PadRight : replicate 4 PadLeft <> [NoPad]) rows
    (sessionLines, afterSession) = splitAt (length sessionCells) afterHeading


-- | The turns report as text. The first line is the verdict: @OK: \<n\>
-- turns of \<id\>, \<k\> shown@ (n the turns found before @--since@ and
-- @--last@ cut, k the turns kept). Then per turn a heading line, its
-- time in RFC 3339 at a fixed width with three fractional digits, the
-- harness's own form ('milliseconds'), and the channels it was seen in
-- as the harness's words joined by a comma, and its text as an indented
-- block through 'bodyLines' (each line folded, a line end's carriage
-- return dropped). From one turn of @s@ seen in the harness's @user@
-- channel at 09:00 on 2026-12-08 saying @Start.@, the text is @OK: 1
-- turn of s, 1 shown@, @2026-12-08T09:00:00.000Z user@ and
-- @    Start.@.
renderTurns :: TurnsReport -> Text
renderTurns report = T.unlines $ verdict : concatMap turnLines report.turns
  where
    verdict =
        "OK: "
            <> count report.found "turn"
            <> " of "
            <> plainText report.session.unSessionId
            <> ", "
            <> showText (length report.turns)
            <> " shown"
    turnLines turn = heading turn : bodyLines turn.text
    heading turn = milliseconds turn.at <> " " <> channelWords turn
    channelWords turn = T.intercalate ", " $ map channelWord $ NE.toList turn.channels


-- | A model row's cells: its name (echoed, so folded) behind the indent,
-- its four counts and its cost, or @WARN no price row@. From a row of
-- @x@ at 1 input token and nothing else, costing 0.000003 USD, with no
-- indent, the cells are @x@, @1@, @0@, @0@, @0@ and @0.00@.
modelCells :: Text -> ModelUsage -> [Text]
modelCells indent row =
    [ indent <> plainText row.model.unModelName
    , showText row.tokens.input
    , showText row.tokens.cacheWrite
    , showText row.tokens.cacheRead
    , showText row.tokens.output
    , maybe "WARN no price row" centsText row.cost
    ]


-- | A cost to the cent, rounded half-even from the microdollar ('round'
-- rounds a half to even), shown by "Data.Fixed" at 'Centi': two places
-- always, @0.00@ for nothing. From 3.702701 it is @3.70@; from
-- 0.045000, @0.04@ (half, to even); from 0.055000, @0.06@.
centsText :: Cost -> Text
centsText cost = T.pack $ showFixed False (MkFixed (round $ toRational cost.unCost * 100) :: Centi)


-- | A time in RFC 3339 UTC with @Z@ at a fixed width, three fractional
-- digits: the form the harness writes its timestamps in, which sorts
-- as text in time order. From 2026-12-08T09:05:00.1 UTC it is
-- @2026-12-08T09:05:00.100Z@.
milliseconds :: UTCTime -> Text
milliseconds = T.pack . formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%S%3QZ"
