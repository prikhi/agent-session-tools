{- | The shared text helpers of "AgentSessionTools.Text" that no command's
test covers on its own: the strict UTF-8 decode a pull request's body and
a commit's message are read through ('decodeUtf8Text'), and the last
lines of a list of lines as a caller split them ('lastLines', which the
gate's log tail, @checks classify@'s log tail and the renderer's stderr
tail share).
-}
module AgentSessionTools.TextTest
    ( tests
    ) where

import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Text qualified as T

import AgentSessionTools.Text (DecodedText (..), decodeUtf8Text, lastLines)


-- | The text helpers.
tests :: TestTree
tests =
    testGroup
        "text"
        [ testCase "UTF-8 decodes; an invalid byte, or a sequence cut short at the end, names the valid prefix" $ do
            decodeUtf8Text (BS.pack [0x63, 0x61, 0x66, 0xc3, 0xa9]) @?= Decoded "caf\x00e9"
            decodeUtf8Text (BS.pack [0x61, 0xff, 0x62]) @?= NotUtf8At 1
            decodeUtf8Text (BS.pack [0x61, 0x62, 0xc3]) @?= NotUtf8At 2
            decodeUtf8Text "" @?= Decoded ""
        , testCase "the last n lines, oldest first, the lines as the caller split them; every line when fewer" $ do
            assertEqual "of 25 lines, the last 20" (map numbered [6 .. 25]) (lastLines 20 $ map numbered [1 .. 25])
            assertEqual "of exactly 20, every one" (map numbered [1 .. 20]) (lastLines 20 $ map numbered [1 .. 20])
            assertEqual "of fewer, every one" (map numbered [1 .. 3]) (lastLines 20 $ map numbered [1 .. 3])
            assertEqual "of none, none" [] (lastLines 20 [])
            assertEqual "a line keeps what the caller's split left in it" ["a\rb"] (lastLines 1 ["x", "a\rb"])
        ]


-- | A line by its number.
numbered :: Int -> Text
numbered number = "line " <> T.pack (show number)
