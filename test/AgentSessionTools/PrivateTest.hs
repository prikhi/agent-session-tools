{- | The private terms: what a term may be, how it matches, every hit and
the first, and the one term held in code.
-}
module AgentSessionTools.PrivateTest
    ( tests
    ) where

import Data.Either (isLeft)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Private (Hit (..), Term, attributionTrailer, everyHit, firstHit, mkTerm, renderTerm, within)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Private"
        [ testCase "a term is non-empty and may end, only end, in a word boundary" $ do
            isLeft (mkTerm "") @?= True
            isLeft (mkTerm "\\b") @?= True
            isLeft (mkTerm "a\\bb") @?= True
            fmap renderTerm (mkTerm "secret\\b") @?= Right "secret\\b"
            fmap renderTerm (mkTerm "Secret") @?= Right "Secret"
        , testCase "a term matches in any case, anywhere in a line; a word-ending term stops at a word's end" $ do
            plain <- term "secret"
            ending <- term "secret\\b"
            within plain "A SECRET here" @?= True
            within plain "secretive" @?= True
            within ending "secretive" @?= False
            within ending "a secret." @?= True
            within ending "SECRET" @?= True
            within ending "secret_key" @?= False
            within plain "nothing" @?= False
        , testCase
            "every hit: each line holding a term, once per term, in line then term order; the first hit is the first of them"
            $ do
                a <- term "alpha"
                b <- term "beta"
                let text = "none\nalpha and beta\nBETA\nalpha"
                everyHit [a, b] text
                    @?= [ Hit {line = 2, text = "alpha and beta", term = a}
                        , Hit {line = 2, text = "alpha and beta", term = b}
                        , Hit {line = 3, text = "BETA", term = b}
                        , Hit {line = 4, text = "alpha", term = a}
                        ]
                firstHit [a, b] text @?= Just Hit {line = 2, text = "alpha and beta", term = a}
                firstHit [a, b] "none" @?= Nothing
                everyHit [] text @?= []
        , testCase "the attribution trailer's key is held in code: it matches its own spelling in any case, colon included" $ do
            let key = renderTerm attributionTrailer
                trailer = key <> " Someone <someone@example.com>"
            T.length key @?= 15
            T.last key @?= ':'
            firstHit [attributionTrailer] ("Subject\n\n" <> trailer)
                @?= Just Hit {line = 3, text = trailer, term = attributionTrailer}
            within attributionTrailer (T.toLower key) @?= True
            within attributionTrailer (T.dropEnd 1 key) @?= False
        ]


-- | A term from its spelling.
term :: Text -> IO Term
term = either (fail . T.unpack) pure . mkTerm
