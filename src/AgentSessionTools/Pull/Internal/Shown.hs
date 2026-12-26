{- | What a @pr update@ show prints, and how the run's shows are cut: a
show's head part ('showHead': its heading, its rule files, the files
both sides changed, the local commits the push would send and the remote
head's commits that merge first) and its tail ('showTail': the base's
commits, the other files, the definitions), and the cut over the run's
shows at a bound ('cutShows'): every head part placed whole first, in
number order, the first whatever its size and a later one that does
not fit left out whole; then the tails in number order, each cut on a
line boundary. A line counts with
its newline, as 'takeWithin' counts it, which @pr body N --current@'s
cut reads by too. Every echoed value goes through 'plainText'. Pure.
-}
module AgentSessionTools.Pull.Internal.Shown
    ( showHead
    , showTail
    , cutShows
    , takeWithin
    ) where

import Data.List (mapAccumL)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Git (RangeCommit (..))
import AgentSessionTools.GitHub.Types (Branch (unBranch), PullNumber, numberText, shortSha)
import AgentSessionTools.Pull.Update.Types
    ( BaseGained (..)
    , ChangedSides (..)
    , DefinitionChange (..)
    , DefinitionLine (..)
    , Definitions (..)
    , GainedFile (..)
    , RuleFiles (..)
    , ShowPrinted (..)
    , ShowRead (..)
    )
import AgentSessionTools.Text (plainText, showText)


-- | A show's head part: its heading, then the rule files (each marked
-- when the branch changed it too), the other files both sides changed,
-- the worktree's commits the push would send and the remote head's
-- commits that merge first, each under its heading when it holds any. A
-- commit prints by its first 12 hex digits and its subject. From pull
-- request 7 into @main@ with one rule file @docs/x.md@ and nothing else
-- of the head part it is @== #7 what origin/main gained@, @  rule
-- files:@, @    docs/x.md@.
showHead :: PullNumber -> ShowRead -> [Text]
showHead number shownData =
    ("== #" <> numberText number <> " what origin/" <> plainText shownData.base.unBranch <> " gained")
        : concat
            [ section "rule files" [plainPath file.path <> bothMark file | file <- ruleNamed]
            , section "changed on both sides" [plainPath file.path | file <- bothSides]
            , section ("commits on HEAD to push (origin/" <> headName <> " lacks them)") $
                map commitLine gained.localCommits
            , section ("commits on origin/" <> headName <> " to merge first") $ map commitLine gained.remoteCommits
            ]
  where
    gained = shownData.gained
    headName = plainText shownData.headBranch.unBranch
    ruleNamed = [file | file <- gained.files, file.path `elem` rulePathsOf gained]
    bothMark file = if file.sides == BothSides then "  (changed on both sides)" else ""
    bothSides = [file | file <- gained.files, file.sides == BothSides, file.path `notElem` rulePathsOf gained]


-- | A show's tail: the base's commits, the files the base alone changed
-- (the rule files aside) and the definitions, each under its heading
-- when it holds any; with no @definitions@ in the profile, one line
-- saying that check did not run. A definition prints by its path, its
-- line, how it changed and its line. From @main@'s one commit @Main
-- moves@ and nothing else, with no definitions key, it is @  commits on
-- origin/main:@, @    \<12 digits\>  Main moves@, @  definitions: not
-- checked (no definitions in the profile)@.
showTail :: ShowRead -> [Text]
showTail shownData =
    concat
        [ section ("commits on origin/" <> plainText shownData.base.unBranch) $ map commitLine gained.baseCommits
        , section "other files" [plainPath file.path | file <- others]
        , definitionSection
        ]
  where
    gained = shownData.gained
    others = [file | file <- gained.files, file.sides == BaseAlone, file.path `notElem` rulePathsOf gained]
    definitionSection = case gained.definitions of
        DefinitionsUnset -> ["  definitions: not checked (no definitions in the profile)"]
        DefinitionsFound found -> section "definitions" $ map definitionLine found
    definitionLine found =
        plainPath found.path
            <> ":"
            <> showText found.lineNumber
            <> "  "
            <> changeWord found.change
            <> "  "
            <> plainText found.text
    changeWord = \case
        DefinitionAdded -> "added"
        DefinitionBodyChanged -> "body changed"


-- | How much of each show the text prints, in the shows' order, within
-- the bound over them all: each head part whole, in order, the first
-- whatever its size (so a show alone always prints its head part and is
-- saved) and a later one while it fits what is left, else left out whole
-- ('HeadLeftOut'); then each placed show's tail, in order, cut on a line
-- boundary within what the heads left ('PrintedWhole' when it all fits,
-- else 'TailCut' with the lines left out). From a bound of 100 and two
-- shows whose head parts take 20 each and whose tails take 40 each, the
-- first prints whole and the second's tail is cut; from a bound of 10
-- and one show whose head part takes 30, its head part prints and its
-- tail is cut whole.
cutShows :: Int -> [(PullNumber, ShowRead)] -> [ShowPrinted]
cutShows bound runShows = snd $ mapAccumL cutTail afterHeads $ zip placed runShows
  where
    (afterHeads, placed) = mapAccumL placeHead bound $ zip (True : repeat False) runShows
    placeHead left (isFirst, (number, shownData))
        | isFirst || cost <= left = (max 0 (left - cost), True)
        | otherwise = (left, False)
      where
        cost = linesCost $ showHead number shownData
    cutTail left = \case
        (False, _) -> (left, HeadLeftOut)
        (True, (_, shownData)) ->
            let (kept, rest) = takeWithin id left $ showTail shownData
             in (left - linesCost kept, if null rest then PrintedWhole else TailCut $ length rest)
    linesCost = sum . map ((+ 1) . T.length)


-- | The items whose lines (each read by the function given) fit within
-- the limit, counted with their newlines, and the rest: the cut falls
-- before the first line that would carry the total past the limit, the
-- first line like any other. From a limit of 4 and the lines @a@, @b@,
-- @c@ (one character and a newline each) the shown are @a@, @b@ (2, then
-- 4) and the rest is @c@ (6 would pass).
takeWithin :: (item -> Text) -> Int -> [item] -> ([item], [item])
takeWithin lineOf limit = go 0
  where
    go _ [] = ([], [])
    go used (item : rest)
        | used' <= limit = let (shown, left) = go used' rest in (item : shown, left)
        | otherwise = ([], item : rest)
      where
        used' = used + T.length (lineOf item) + 1


-- | The rule files' paths, none with no rule paths in the profile.
rulePathsOf :: BaseGained -> [FilePath]
rulePathsOf gained = case gained.ruleFiles of
    RulePathsUnset -> []
    RuleFilesNamed named -> named


-- | A heading and its items, indented; nothing for no item.
section :: Text -> [Text] -> [Text]
section heading = \case
    [] -> []
    items -> ("  " <> heading <> ":") : map ("    " <>) items


-- | A commit by its first 12 hex digits and its subject.
commitLine :: RangeCommit -> Text
commitLine commit = shortSha commit.sha <> "  " <> plainText commit.subject


-- | A path, echoed.
plainPath :: FilePath -> Text
plainPath = plainText . T.pack
