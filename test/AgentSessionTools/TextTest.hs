{- | The shared text helpers of "AgentSessionTools.Text" that no command's
test covers on its own: the strict UTF-8 decode a pull request's body and
a commit's message are read through ('decodeUtf8Text').
-}
module AgentSessionTools.TextTest
    ( tests
    ) where

import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.ByteString qualified as BS

import AgentSessionTools.Text (DecodedText (..), decodeUtf8Text)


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
        ]
