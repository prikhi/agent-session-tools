{- | State files: version first, round trips through the fake disk and the
real one, an old version read through its own reader, an unknown version
and an undecodable file refused by name, a missing file as nothing yet,
and the state dir from the XDG rule.
-}
module AgentSessionTools.StateTest
    ( tests
    ) where

import Control.Exception (bracket)
import Data.Aeson (Value (..), toJSON, (.:))
import Data.Text (Text)
import Effectful (runEff, runPureEff)
import System.Environment (lookupEnv, setEnv, unsetEnv)
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii)
import AgentSessionTools.Fake (World (..), emptyWorld, runFake, runFilesFake, runLogCollect)
import AgentSessionTools.Files (FileProblem (..), runFilesIO)
import AgentSessionTools.Log (LogEvent (..))
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.State
    ( StateCodec (..)
    , StateDir (..)
    , StateFailure (..)
    , StateProblem (..)
    , checkoutKey
    , decodeStateFile
    , describeStateFailure
    , encodeStateFile
    , readState
    , stateDirectory
    , stateFilePath
    , writeState
    )


-- | A state the tests keep: a note, and a count added in version 2.
data Memo = Memo
    { note :: Text
    , count :: Int
    }
    deriving stock (Eq, Show)


-- | Version 2 written; version 1 (no count) still read.
memoCodec :: StateCodec Memo
memoCodec =
    StateCodec
        { version = 2
        , encode = \m -> KeyMap.fromList [("note", String m.note), ("count", toJSON m.count)]
        , decode = \case
            1 -> Just $ \o -> Memo <$> o .: "note" <*> pure 0
            2 -> Just $ \o -> Memo <$> o .: "note" <*> o .: "count"
            _ -> Nothing
        }


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "State"
        [ testCase
            "write then read gives the state back through the fake disk; the write is logged; the file starts with its version"
            $ do
                let memo = Memo "hello" 3
                    program = (,) <$> writeState path memoCodec memo <*> readState path memoCodec
                    (((written, back), events), world, _) = runPureEff $ runFake emptyWorld $ runFilesFake $ runLogCollect program
                written @?= Right ()
                back @?= Right (Just memo)
                events @?= [StateWritten path]
                fmap (LBS.take 13 . LBS.fromStrict) (Map.lookup path world.disk) @?= Just "{\"version\":2,"
        , testCase "the file carries its version first, and never twice" $ do
            LBS.take 13 (encodeStateFile memoCodec (Memo "n" 1)) @?= "{\"version\":2,"
            let sneaky = memoCodec {encode = KeyMap.insert "version" (toJSON (9 :: Int)) . memoCodec.encode}
            decodeStateFile memoCodec (encodeStateFile sneaky (Memo "n" 1)) @?= Right (Memo "n" 1)
        , testCase "a version 1 file reads through its own reader; an unknown version is refused by name" $ do
            decodeStateFile memoCodec "{\"version\":1,\"note\":\"old\"}" @?= Right (Memo "old" 0)
            decodeStateFile memoCodec "{\"version\":3,\"note\":\"new\",\"count\":1}" @?= Left (StateUnknownVersion 3)
        , testCase "a file that does not decode names what is wrong; one that is not JSON is undecodable too" $ do
            missingField <- assertLeft $ decodeStateFile memoCodec "{\"version\":2,\"count\":1}"
            case missingField of
                StateUndecodable why -> assertContains "note" why
                other -> assertFailure $ "expected StateUndecodable, got " <> show other
            notJson <- assertLeft $ decodeStateFile memoCodec "{not json"
            case notJson of
                StateUndecodable _ -> pure ()
                other -> assertFailure $ "expected StateUndecodable, got " <> show other
        , testCase "a missing file is nothing yet; a file that does not decode stops by name and is left as it was" $ do
            let world = emptyWorld {disk = Map.fromList [(path, "{not json")]}
                program = (,) <$> readState "/state/none.json" memoCodec <*> readState path memoCodec
                ((none, broken), world', _) = runPureEff $ runFake world $ runFilesFake program
            none @?= Right Nothing
            case broken of
                Left failure -> failure.path @?= path
                Right got -> assertFailure $ "expected a failure, got " <> show got
            Map.lookup path world'.disk @?= Just "{not json"
        , testCase "a disk that refuses the read for a reason other than a missing file is a failure naming it" $ do
            let refusing = emptyWorld {readRefused = \p -> if p == path then Just NoPermission else Nothing}
                (got, _, _) = runPureEff $ runFake refusing $ runFilesFake $ readState path memoCodec
            got @?= Left (StateFailure path (StateUnreadable NoPermission))
        , testCase "the real disk: write then read back, the directory made as needed" $
            withSystemTempDirectory "state" $ \dir -> do
                let file = dir </> "watch" </> "12.json"
                    memo = Memo "real" 7
                ((written, back), _) <-
                    runEff $ runFilesIO $ runLogCollect $ (,) <$> writeState file memoCodec memo <*> readState file memoCodec
                written @?= Right ()
                back @?= Right (Just memo)
        , testCase "the checkout key is the root with every slash as a dash; the state dir is under XDG_STATE_HOME" $
            withSystemTempDirectory "xdg" $ \dir -> do
                checkoutKey "/srv/checkouts/example-repo" @?= "-srv-checkouts-example-repo"
                got <- withStateHome dir $ stateDirectory (ProfileName "example") "/srv/checkouts/example-repo"
                got @?= StateDir (dir </> "agent-session-tools" </> "example" </> "-srv-checkouts-example-repo")
                stateFilePath got "watch/12.json" @?= got.unStateDir </> "watch/12.json"
        , testCase "each failure's line names the file and the next step, in ASCII" $
            mapM_
                ( \problem -> do
                    let line = describeStateFailure $ StateFailure path problem
                    assertPlainAscii line
                    assertContains (T.pack path) line
                )
                [StateUnreadable NoPermission, StateUnwritable DiskFull, StateUndecodable "note", StateUnknownVersion 3]
        ]
  where
    path = "/state/memo.json"


-- | Run with @XDG_STATE_HOME@ set to the directory, the variable restored
-- after.
withStateHome :: FilePath -> IO a -> IO a
withStateHome dir action =
    bracket
        (lookupEnv name <* setEnv name dir)
        (maybe (unsetEnv name) (setEnv name))
        (const action)
  where
    name = "XDG_STATE_HOME"
