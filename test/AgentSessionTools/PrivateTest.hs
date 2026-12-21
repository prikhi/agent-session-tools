{- | The private terms: what a term may be, how it matches, every hit and
the first, the two terms built into the tool, each checked against a
spelling that the tree's own scan cannot match, and the union a scan runs
with. The spellings are built at run time from pieces (@T.replace@ over a
different literal), so neither term appears whole in this file:
otherwise the scan that CI runs over the tool's own tree would find it
here.
-}
module AgentSessionTools.PrivateTest
    ( tests
    ) where

import Data.Either (isLeft)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Private
    ( Hit (..)
    , Term
    , attributionLine
    , attributionTrailer
    , everyHit
    , everyTerm
    , firstHit
    , heldTerms
    , parseTerm
    , renderTerm
    , within
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Private"
        [ testCase "a term is non-empty and may end, only end, in a word boundary" $ do
            isLeft (parseTerm "") @?= True
            isLeft (parseTerm "\\b") @?= True
            isLeft (parseTerm "a\\bb") @?= True
            fmap renderTerm (parseTerm "secret\\b") @?= Right "secret\\b"
            fmap renderTerm (parseTerm "Secret") @?= Right "Secret"
        , testCase
            "a term matches in any letter case, anywhere in a line; a word-ending term stops at a word's end"
            $ do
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
                alpha <- term "alpha"
                beta <- term "beta"
                let text = "none\nalpha and beta\nBETA\nalpha"
                everyHit [alpha, beta] text
                    @?= [ Hit {line = 2, text = "alpha and beta", term = alpha}
                        , Hit {line = 2, text = "alpha and beta", term = beta}
                        , Hit {line = 3, text = "BETA", term = beta}
                        , Hit {line = 4, text = "alpha", term = alpha}
                        ]
                firstHit [alpha, beta] text @?= Just Hit {line = 2, text = "alpha and beta", term = alpha}
                firstHit [alpha, beta] "none" @?= Nothing
                everyHit [] text @?= []
        , testCase
            ( "the attribution trailer's key, colon included, equals the test's own spelling, which is built"
                <> " from pieces, and matches in any letter case"
            )
            $ do
                let key = T.replace "_" "-" "Co_Authored_By:"
                    trailer = key <> " Someone <someone@example.com>"
                renderTerm attributionTrailer @?= key
                firstHit [attributionTrailer] ("Subject\n\n" <> trailer)
                    @?= Just Hit {line = 3, text = trailer, term = attributionTrailer}
                within attributionTrailer (T.toLower key) @?= True
                within attributionTrailer (T.dropEnd 1 key) @?= False
        , testCase
            ( "the attribution line's phrase equals the test's own spelling, built from pieces, and matches"
                <> " in any letter case"
            )
            $ do
                let phrase = T.replace "_" " " "Generated_with_Cl" <> "aude"
                renderTerm attributionLine @?= phrase
                within attributionLine (T.toUpper phrase <> " Code") @?= True
                within attributionLine (T.dropEnd 1 phrase) @?= False
        , testCase "every scan's terms: the terms built into the tool first, then the lists' terms, each once" $ do
            alpha <- term "alpha"
            beta <- term "beta"
            heldTerms @?= [attributionTrailer, attributionLine]
            everyTerm [[alpha, beta], [beta, attributionTrailer]] @?= [attributionTrailer, attributionLine, alpha, beta]
            everyTerm [] @?= heldTerms
        ]


-- | A term from its spelling.
term :: Text -> IO Term
term = either (fail . T.unpack) pure . parseTerm
