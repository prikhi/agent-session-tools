{- | The text of the @transcript@ reports: usage's verdict with the
session's cost, then a heading and one aligned line per model, then
each subagent's heading with its own lines per model; turns' verdict
with the counts, then per turn a heading line (its time, its channels)
and its text as an indented block. The tool's own words are ASCII; a
model's name, a subagent's description and a turn's text, which it
echoes, are folded by 'plainText' (a control that would break a line
shown as @?@), a turn's lines through 'bodyLines' (a line end's
carriage return dropped), while the JSON form keeps them exact. A cost
prints to the cent ('centsText', half-even from the microdollar); a
model with no price row prints WARN. The first line answers.
-}
module AgentSessionTools.Transcript.Render
    ( renderUsage
    , renderTurns
    , centsText
    ) where

import Data.Text (Text)
import Data.Time.Format.ISO8601 (iso8601Show)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Profile.Types (ModelName (..))
import AgentSessionTools.Render.Conversation (bodyLines)
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Transcript.Types
    ( AgentName (..)
    , AgentUsage (..)
    , Cost (..)
    , ModelUsage (..)
    , SessionId (..)
    , Tokens (..)
    , Turn (..)
    , TurnsReport (..)
    , UsageReport (..)
    , channelWord
    )


-- | The usage report as text. The first line is the verdict: @OK:
-- \<id\> \<cost\> USD, \<n\> models, \<m\> subagents@, the cost the sum
-- of every priced model to the cent; @WARN@ in place of @OK@ when a
-- model has no price row, with @(\<k\> without a price row)@ after the
-- model count; @, \<k\> records without usage@ at the end when any
-- assistant record lacked its id, model or usage. Then the heading
-- @model  input  cache write  cache read  output  cost@ and one line
-- per model in aligned columns (the counts right-aligned, the cost as
-- it is; @WARN no price row@ for a model without one); then
-- @subagents:@ and,
-- per subagent, its name with its description in double quotes when
-- known, then its lines per model indented two spaces in the same
-- columns. From a session @s@ of one model @x@ at 1 input token and
-- nothing else, priced at 3 USD per million, with no subagent, the text
-- is @OK: s 0.00 USD, 1 model, 0 subagents@, the heading,
-- @x  1  0  0  0  0.00@ with its columns padded, and @subagents:@.
renderUsage :: UsageReport -> Text
renderUsage report = T.unlines $ verdict : layout heading : map (layout . modelCells "") report.byModel <> agentsLines
  where
    priced = [cost | row <- report.byModel, Just cost <- [row.cost]]
    unpriced = length report.byModel - length priced
    total = Cost $ sum $ map (.unCostUsd) priced
    verdict =
        (if unpriced == 0 then "OK: " else "WARN: ")
            <> plainText report.session.unSessionId
            <> " "
            <> centsText total
            <> " USD, "
            <> count (length report.byModel) "model"
            <> (if unpriced == 0 then "" else " (" <> showText unpriced <> " without a price row)")
            <> ", "
            <> count (length report.agents) "subagent"
            <> (if report.withoutUsage == 0 then "" else ", " <> count report.withoutUsage "record" <> " without usage")
    agentsLines = "subagents:" : concatMap agentLines report.agents
    agentLines agent = agentHeading agent : map (layout . modelCells "  ") agent.byModel
    agentHeading agent =
        plainText agent.agent.unAgentName
            <> maybe "" (\description -> " \"" <> plainText description <> "\"") agent.description
    heading = ["model", "input", "cache write", "cache read", "output", "cost"]
    -- Every model line's cells, the session's and the subagents', so one
    -- set of widths aligns them all.
    rows = heading : map (modelCells "") report.byModel <> concatMap (map (modelCells "  ") . (.byModel)) report.agents
    widths = map (maximum . map T.length) $ transpose' rows
    -- The first column left-aligned, the counts right-aligned, the last
    -- cell as it is, two spaces between.
    layout cells = T.intercalate "  " $ zipWith3 pad [0 :: Int ..] widths cells
    pad index width cell
        | index == lastColumn = cell
        | index == 0 = T.justifyLeft width ' ' cell
        | otherwise = T.justifyRight width ' ' cell
    lastColumn = length heading - 1


-- | A model row's cells: its name (echoed, so folded) behind the indent,
-- its four counts and its cost, or @WARN no price row@.
modelCells :: Text -> ModelUsage -> [Text]
modelCells indent row =
    [ indent <> plainText row.model.unModelName
    , showText row.tokens.input
    , showText row.tokens.cacheWrite
    , showText row.tokens.cacheRead
    , showText row.tokens.output
    , maybe "WARN no price row" centsText row.cost
    ]


-- | The columns of rows that all have the same length: the first cells,
-- the second cells, and so on. From @[[a, b], [c, d]]@ it is
-- @[[a, c], [b, d]]@; from no rows, no columns.
transpose' :: [[Text]] -> [[Text]]
transpose' = \case
    [] -> []
    rows
        | any null rows -> []
        | otherwise -> map head' rows : transpose' (map (drop 1) rows)
  where
    head' = T.concat . take 1


-- | A cost to the cent, rounded half-even from the microdollar: two
-- places always, @0.00@ for nothing. From 3.702701 it is @3.70@; from
-- 0.045000, @0.04@ (half, to even); from 0.055000, @0.06@.
centsText :: Cost -> Text
centsText cost = showText dollars <> "." <> T.justifyRight 2 '0' (showText pennies)
  where
    (dollars, pennies) = (round (toRational cost.unCostUsd * 100) :: Integer) `divMod` 100


-- | The turns report as text. The first line is the verdict: @OK: \<n\>
-- turns of \<id\>, \<k\> shown@ (n the turns found before the bounds
-- cut, k the turns kept). Then per turn a heading line, its time in RFC
-- 3339 as 'iso8601Show' writes it and the channels it was seen in as
-- the harness's words joined by a comma, and its text as an indented
-- block through 'bodyLines' (each line folded, a line end's carriage
-- return dropped). From one turn of @s@ typed at 09:00 on 2026-12-08
-- saying @Start.@, the text is @OK: 1 turn of s, 1 shown@,
-- @2026-12-08T09:00:00Z user@ and @    Start.@.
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
    heading turn = T.pack (iso8601Show turn.at) <> " " <> T.intercalate ", " (map channelWord $ NE.toList turn.channels)
