{- | The scratch patterns and their match: a glob over a file's own name,
never its path; @*@ and @?@ taking a leading dot; case-sensitive; the
first pattern in order naming a file; the files' order kept; the
pattern's JSON form its source. The parse rules are
"AgentSessionTools.ProfileTest"'s, beside the table that reads them.
-}
module AgentSessionTools.ScratchFilesTest
    ( tests
    ) where

import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Aeson qualified as Aeson

import AgentSessionTools.Build (scratchPattern)
import AgentSessionTools.ScratchFiles (ScratchFile (..), scratchFilesAmong)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Scratch files"
        [ testCase "msg*.txt names msg.txt and msg2.txt, not message.txt" $
            map (.path) (scratchFilesAmong [scratchPattern "msg*.txt"] ["msg.txt", "msg2.txt", "message.txt"])
                @?= ["msg.txt", "msg2.txt"]
        , testCase "a pattern matches a file's own name at any depth, never a directory's name in its path" $ do
            map (.path) (scratchFilesAmong [scratchPattern "msg*.txt"] ["docs/sub/msg2.txt", "msg.d/a.txt"])
                @?= ["docs/sub/msg2.txt"]
            map (.path) (scratchFilesAmong [scratchPattern "*.patch"] ["x.patch/README.md"]) @?= []
        , testCase "* and ? take a leading dot, as git's ignore rules do; the match is case-sensitive" $ do
            map (.path) (scratchFilesAmong [scratchPattern "*.patch"] [".x.patch", "y.PATCH"]) @?= [".x.patch"]
            map (.path) (scratchFilesAmong [scratchPattern "?review.diff"] [".review.diff"]) @?= [".review.diff"]
        , testCase
            ( "each file is reported with the first pattern, in the profile's order, that matches its name; the files"
                <> " keep their order"
            )
            $ scratchFilesAmong
                [scratchPattern "msg*.txt", scratchPattern "*.txt"]
                ["src/a.hs", "notes.txt", "msg2.txt"]
                @?= [ ScratchFile {path = "notes.txt", matchedBy = scratchPattern "*.txt"}
                    , ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"}
                    ]
        , testCase "a bracket class and a literal star through [*]; no pattern names nothing" $ do
            map (.path) (scratchFilesAmong [scratchPattern "msg[0-9].txt"] ["msg2.txt", "msgx.txt"]) @?= ["msg2.txt"]
            map (.path) (scratchFilesAmong [scratchPattern "a[*]b"] ["a*b", "axb"]) @?= ["a*b"]
            scratchFilesAmong [] ["msg2.txt"] @?= []
        , testCase "a scratch file's JSON form: its path and the pattern's source" $
            assertEqual
                "the JSON form"
                (Aeson.object ["path" Aeson..= ("msg2.txt" :: String), "matchedBy" Aeson..= ("msg*.txt" :: String)])
                (Aeson.toJSON ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"})
        ]
