{- | What @pr finish@ reads from a body's text, and how it ticks a box:
the @Ticks:@ list items of a pull request's body ('TickName',
'tickNames'), the issues it names after @Part of@ ('partOfIssues'), the
task-list boxes of an issue's body ('Box', 'boxesOf'), a tick name's
match against them ('matchTick', 'TickProblem') and the body with every
tick applied ('tickedBody'). A box is a GitHub task-list item (the docs
page "About task lists"): a list item (@-@, @*@, @+@, or a number then
@.@ or @)@) whose text opens with @[ ]@, @[x]@ or @[X]@. Each is read
outside fenced code by the tree's one fence rule ('fenceOf',
'closesFence'), a hand parse: a Markdown parser was refused as a
dependency. A body's lines are split on the newline alone, each keeping
a carriage return before it, so a ticked body keeps every other byte.
Pure.
-}
module AgentSessionTools.Pull.Internal.Ticks
    ( TickName (..)
    , tickNames
    , partOfIssues
    , Box (..)
    , boxesOf
    , TickProblem (..)
    , matchTick
    , tickedBody
    , bodyLines
    ) where

import Control.Monad (guard)
import Data.Char (isDigit, isSpace)
import Data.List (nub)
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Text (Text)

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.GitHub.Issue (IssueNumber, parseIssueNumber)
import AgentSessionTools.GitHub.Types (PullNumber, numberText)
import AgentSessionTools.Pull.Finish.Tick (Tick (..), TickState (..), tickedLine)
import AgentSessionTools.Text (CodeFence, closesFence, fenceOf, readDecimal)


-- | A @Ticks:@ list item of a pull request's body: the issue and the
-- opening words of the box it names.
data TickName = TickName
    { issue :: IssueNumber
    -- ^ The issue after the @#@.
    , words :: Text
    -- ^ The words after the number, as written, the space around them
    -- dropped.
    }
    deriving stock (Eq, Show)


-- | The body's @Ticks:@ list items outside fenced code, in order: a list
-- item (@-@, @*@ or @+@, then a space) whose text is @Ticks: #\<M\>
-- \<opening words\>@, the number read by 'readDecimal'. From @- Ticks:
-- #34 Ship the parser@ it is issue 34 with the words @Ship the parser@;
-- a line with no words after the number names nothing.
tickNames :: Text -> [TickName]
tickNames body = mapMaybe (nameOf . snd) $ outsideFences $ bodyLines body
  where
    nameOf line = do
        (marker, rest) <- T.uncons $ T.stripStart $ withoutReturn line
        guard $ marker `elem` ['-', '*', '+']
        afterMarker <- nonEmptyStripped rest
        named <- T.stripPrefix "Ticks: #" afterMarker
        let (digits, afterNumber) = T.span isDigit named
        issue <- readDecimal digits >>= parseIssueNumber
        opening <- case T.uncons afterNumber of
            Just (space, _) | isSpace space -> nonEmpty' afterNumber
            _ -> Nothing
        pure TickName {issue, words = opening}
    nonEmptyStripped rest
        | Just (space, _) <- T.uncons rest, isSpace space = Just $ T.stripStart rest
        | otherwise = Nothing
    nonEmpty' text = let stripped = T.strip text in if T.null stripped then Nothing else Just stripped


-- | Every issue the body names after @Part of #@ outside fenced code,
-- each once, in the order first named, the number read by
-- 'readDecimal'. From @Part of #11 and part of #12. Part of #11@ it is
-- @[11]@: the phrase is matched as written, its case kept.
partOfIssues :: Text -> [IssueNumber]
partOfIssues body = nub $ concatMap (numbersIn . withoutReturn . snd) $ outsideFences $ bodyLines body
  where
    numbersIn line = case T.breakOn phrase line of
        (_, found)
            | T.null found -> []
            | otherwise ->
                let after = T.drop (T.length phrase) found
                    (digits, rest) = T.span isDigit after
                 in maybe id (:) (readDecimal digits >>= parseIssueNumber) (numbersIn rest)
    phrase = "Part of #"


-- | A task-list box of an issue's body.
data Box = Box
    { lineNumber :: Int
    -- ^ Its line, from 1.
    , line :: Text
    -- ^ The line as read, a carriage return ending it kept.
    , checked :: Bool
    -- ^ Whether it reads @[x]@ or @[X]@.
    , text :: Text
    -- ^ Its text after the box and the space after it, a carriage return
    -- ending the line dropped.
    }
    deriving stock (Eq, Show)


-- | The boxes of a body, outside fenced code, in order: a line whose
-- text after its indent is a list marker (@-@, @*@, @+@, or digits then
-- @.@ or @)@), at least one space, then @[ ]@, @[x]@ or @[X]@ followed by
-- a space or the line's end. From @1. [x] Done@ on line 3 it is the box
-- on line 3, checked, with the text @Done@.
boxesOf :: Text -> [Box]
boxesOf body = mapMaybe (uncurry boxOn) $ outsideFences $ bodyLines body
  where
    boxOn lineNumber line = do
        afterMarker <- listItemText $ T.stripStart $ withoutReturn line
        (mark, afterBox) <- boxOf afterMarker
        text <- case T.uncons afterBox of
            Nothing -> Just ""
            Just (space, rest) | space == ' ' -> Just rest
            _ -> Nothing
        pure Box {lineNumber, line, checked = mark /= ' ', text}
    boxOf text = case T.unpack (T.take 3 text) of
        ['[', mark, ']'] | mark `elem` [' ', 'x', 'X'] -> Just (mark, T.drop 3 text)
        _ -> Nothing
    listItemText text = do
        afterMarker <- case T.uncons text of
            Just (marker, rest) | marker `elem` ['-', '*', '+'] -> Just rest
            _ ->
                let (digits, rest) = T.span isDigit text
                 in case T.uncons rest of
                        Just (closing, after) | not (T.null digits), closing `elem` ['.', ')'] -> Just after
                        _ -> Nothing
        case T.uncons afterMarker of
            Just (space, _) | space == ' ' -> Just $ T.stripStart afterMarker
            _ -> Nothing


-- | Why a tick name ticks no box.
data TickProblem
    = -- | Its words open no box.
      NoBoxMatches
    | -- | Its words open several boxes: their lines.
      SeveralBoxesMatch [Int]
    | -- | The box is ticked, and its line does not end with this pull
      -- request's number.
      BoxTickedElsewhere Box
    deriving stock (Eq, Show)


-- | The tick a name makes for the pull request among the boxes: the one
-- box whose text starts with the name's words, case and spacing as
-- written, ticked by the pull request ('ToTick' when open; 'TickPresent'
-- when ticked already and its line, a carriage return ending it read
-- past, ends with @ (#\<pr\>)@), else why none. In order: no box; several;
-- a box ticked by another; the tick. From the words @Ship@ and the one
-- open box @- [ ] Ship it@ on line 2 it is a 'ToTick' on line 2.
matchTick :: PullNumber -> TickName -> [Box] -> Either TickProblem Tick
matchTick pull name boxes = case filter ((name.words `T.isPrefixOf`) . (.text)) boxes of
    [] -> Left NoBoxMatches
    [box]
        | not box.checked -> Right $ tickOf box ToTick
        | (" (#" <> numberText pull <> ")") `T.isSuffixOf` withoutReturn box.line -> Right $ tickOf box TickPresent
        | otherwise -> Left $ BoxTickedElsewhere box
    several -> Left $ SeveralBoxesMatch $ map (.lineNumber) several
  where
    tickOf box state = Tick {issue = name.issue, pull, lineNumber = box.lineNumber, line = box.line, state}


-- | The body with every tick's line replaced by its 'tickedLine', every
-- other line and byte kept; a line two ticks name takes the first. From
-- @"- [ ] A\r\n- [ ] B"@ and a tick of line 2 by pull request 7 it is
-- @"- [ ] A\r\n- [x] B (#7)"@.
tickedBody :: [Tick] -> Text -> Text
tickedBody ticks body = T.intercalate "\n" $ zipWith lineAt [1 ..] $ bodyLines body
  where
    byLine :: Map Int Tick
    byLine = Map.fromListWith (\_ first' -> first') [(tick.lineNumber, tick) | tick <- ticks]
    lineAt number line = maybe line tickedLine $ Map.lookup number byLine


-- | A body's lines, split on the newline alone, each keeping a carriage
-- return before it: the lines a tick names by number. From @"a\r\nb"@
-- they are @"a\r"@ and @"b"@.
bodyLines :: Text -> [Text]
bodyLines = T.splitOn "\n"


-- | The lines outside fenced code, each with its number from 1: a line
-- opening a code fence, the lines inside it and the line closing it are
-- left out, and an unclosed fence runs to the end.
outsideFences :: [Text] -> [(Int, Text)]
outsideFences = go Nothing . zip [1 ..]
  where
    go :: Maybe CodeFence -> [(Int, Text)] -> [(Int, Text)]
    go _ [] = []
    go (Just open) ((_, line) : rest)
        | closesFence open (withoutReturn line) = go Nothing rest
        | otherwise = go (Just open) rest
    go Nothing (numbered@(_, line) : rest) = case fenceOf (withoutReturn line) of
        Just open -> go (Just open) rest
        Nothing -> numbered : go Nothing rest


-- | A line with a carriage return ending it dropped.
withoutReturn :: Text -> Text
withoutReturn line = fromMaybe line $ T.stripSuffix "\r" line
