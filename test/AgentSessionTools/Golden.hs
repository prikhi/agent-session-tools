{- | Goldens: a stored JSON value under @test/golden/@ that a report's
JSON form must equal. A missing golden fails, with the value to store;
it is never written by the suite.
-}
module AgentSessionTools.Golden
    ( assertGolden
    ) where

import Control.Monad (unless, when)
import Data.Aeson (ToJSON, Value, eitherDecode, encode, toJSON)
import GHC.Stack (HasCallStack)
import System.Directory (doesFileExist)
import Test.Tasty.HUnit (assertFailure)

import Data.ByteString.Lazy qualified as LBS
import Data.ByteString.Lazy.Char8 qualified as LBC


-- | The value's JSON equals the golden's; the golden is compared as a
-- JSON value, so its layout is free.
assertGolden :: (HasCallStack, ToJSON a) => FilePath -> a -> IO ()
assertGolden name value = do
    let path = "test/golden/" <> name
        actual = LBC.unpack $ encode value
    exists <- doesFileExist path
    unless exists $
        assertFailure $
            path <> " is missing: a golden is never written by the suite; store this value there:\n" <> actual
    golden <- LBS.readFile path
    case eitherDecode golden :: Either String Value of
        Left why -> assertFailure $ path <> " is not JSON: " <> why
        Right expected ->
            when (expected /= toJSON value) $
                assertFailure $
                    path <> " differs; the value:\n" <> actual <> "\nthe golden:\n" <> LBC.unpack (encode expected)
