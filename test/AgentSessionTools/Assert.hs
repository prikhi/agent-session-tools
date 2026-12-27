{- | Assertions that name what they expected, for the whole suite. They
match constructors and fragments, never whole rendered text.
-}
module AgentSessionTools.Assert
    ( assertRight
    , assertLeft
    , assertContains
    , assertNotContains
    , assertLastLine
    , assertPlainAscii
    , assertVerdictAscii
    , notPlainAscii
    ) where

import Control.Monad (when)
import Data.Char (ord)
import Data.Text (Text)
import GHC.Stack (HasCallStack)
import Test.Tasty.HUnit (assertFailure)

import Data.Text qualified as T


-- | The 'Right' value, or a failure showing the 'Left'.
assertRight :: (HasCallStack, Show e) => Either e a -> IO a
assertRight = \case
    Right a -> pure a
    Left e -> assertFailure $ "expected Right, got Left " <> show e


-- | The 'Left' value, or a failure showing the 'Right'.
assertLeft :: (HasCallStack, Show a) => Either e a -> IO e
assertLeft = \case
    Left e -> pure e
    Right a -> assertFailure $ "expected Left, got Right " <> show a


-- | The text contains the fragment.
assertContains :: (HasCallStack) => Text -> Text -> IO ()
assertContains fragment text =
    if fragment `T.isInfixOf` text
        then pure ()
        else assertFailure $ "expected " <> show fragment <> " in " <> show text


-- | The text does not contain the fragment.
assertNotContains :: (HasCallStack) => Text -> Text -> IO ()
assertNotContains fragment text =
    when (fragment `T.isInfixOf` text) $ assertFailure $ "did not expect " <> show fragment <> " in " <> show text


-- | The text's last line is the line given; a text with no line fails
-- naming the text.
assertLastLine :: (HasCallStack) => Text -> Text -> IO ()
assertLastLine expected text = case reverse $ T.lines text of
    [] -> assertFailure $ "expected a last line " <> show expected <> " in the empty text"
    actual : _ ->
        when (actual /= expected) $
            assertFailure $
                "expected the last line " <> show expected <> ", got " <> show actual


-- | A text the tool wrote itself prints printable ASCII and newlines
-- only: no emoji, check marks, box drawing, tabs or carriage returns. A
-- line the tool echoes keeps its characters, and a next command keeps
-- its control characters, so a text holding one outside printable ASCII
-- in either is asserted through 'assertVerdictAscii'.
assertPlainAscii :: (HasCallStack) => Text -> IO ()
assertPlainAscii text = case notPlainAscii text of
    [] -> pure ()
    bad -> assertFailure $ "not printable ASCII (offset, character): " <> show bad <> " in " <> show text


-- | The first line of a text, the tool's own verdict, prints printable
-- ASCII only; the lines after it may echo text the tool did not write,
-- or carry a next command with a control character. Never over the log,
-- whose first line is echoed. A failure's text starts @verdict line: @.
assertVerdictAscii :: (HasCallStack) => Text -> IO ()
assertVerdictAscii text = case notPlainAscii verdict of
    [] -> pure ()
    bad ->
        assertFailure $
            "verdict line: not printable ASCII (offset, character): " <> show bad <> " in " <> show verdict
  where
    verdict = T.takeWhile (/= '\n') text


-- | Each character outside printable ASCII and the newline, with its
-- offset in the text.
notPlainAscii :: Text -> [(Int, Char)]
notPlainAscii text = [(i, c) | (i, c) <- zip [0 ..] $ T.unpack text, c /= '\n', ord c < 0x20 || ord c > 0x7e]
