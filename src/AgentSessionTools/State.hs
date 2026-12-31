{- | What a command remembers between invocations: versioned JSON files under the
state dir (@$XDG_STATE_HOME\/agent-session-tools\/\<profile\>\/\<checkout-key\>\/@,
under @~\/.local\/state@ when the variable is unset), read and written
whole through the 'Files' effect. A file
carries its @version@ first; a version the codec does not know is refused
by name, and a file that does not decode stops the command by name, never
silently replaced. A missing file is nothing yet. A write goes through
'writeBytes', which lands the file whole, and is logged.
-}
module AgentSessionTools.State
    ( -- * The state dir
      StateDir (..)
    , stateDirectory
    , stateRootOf
    , stateDirectoryUnder
    , checkoutKey
    , stateFilePath

      -- * Files
    , StateCodec (..)
    , recordCodec
    , readState
    , writeState
    , encodeStateFile
    , decodeStateFile
    , StateFailure (..)
    , StateProblem (..)
    , describeStateFailure
    , describeStateProblem
    ) where

import Data.Aeson (FromJSON (..), Object, ToJSON (..), Value (..), withObject, (.:))
import Data.Aeson.Types (Parser, parseEither)
import Data.Text (Text)
import Effectful (Eff, (:>))
import System.Directory (XdgDirectory (XdgState), getXdgDirectory)
import System.FilePath ((</>))

import Data.Aeson qualified as Aeson
import Data.Aeson.Encoding qualified as Encoding
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, describeFileProblem, readBytes, writeBytes)
import AgentSessionTools.Log (Log, LogEvent (StateWritten), logEvent)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Text (showText)


-- | The directory a checkout's state files live under.
newtype StateDir = StateDir {unStateDir :: FilePath}
    deriving stock (Eq, Show)


-- | @$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout key>/@, with
-- @$XDG_STATE_HOME@ falling back to @~/.local/state@ (the XDG base
-- directory rule, as @directory@'s 'getXdgDirectory' applies it).
stateDirectory :: ProfileName -> FilePath -> IO StateDir
stateDirectory profile root = StateDir . (`stateDirectoryUnder` root) <$> stateRootOf profile


-- | A profile's state root, @$XDG_STATE_HOME/agent-session-tools/<profile>/@
-- (@~/.local/state@ when the variable is unset), the dir that holds
-- every checkout's state dir for that profile.
stateRootOf :: ProfileName -> IO FilePath
stateRootOf profile = getXdgDirectory XdgState ("agent-session-tools" </> T.unpack profile.unProfileName)


-- | The state dir of a checkout root under a profile's state root: the
-- root's key ('checkoutKey') under it. From @\/s@ and @\/w@ it is
-- @\/s\/-w@.
stateDirectoryUnder :: FilePath -> FilePath -> FilePath
stateDirectoryUnder stateRoot root = stateRoot </> checkoutKey root


-- | A checkout root's path with every @/@ as @-@: one directory name per
-- checkout, so a second checkout of the same origin has its own.
checkoutKey :: FilePath -> FilePath
checkoutKey = map $ \character -> if character == '/' then '-' else character


-- | A file under the state dir, by its relative path (@watch/12.json@).
stateFilePath :: StateDir -> FilePath -> FilePath
stateFilePath directory relative = directory.unStateDir </> relative


-- | How one kind of state file is written and read: the version written,
-- the fields after it, and a reader per version the codec still reads
-- (an old version is read, never written).
data StateCodec a = StateCodec
    { version :: Int
    -- ^ The version written.
    , encode :: a -> Object
    -- ^ The fields after @version@; a @version@ key among them is dropped.
    , decode :: Int -> Maybe (Object -> Parser a)
    -- ^ The reader for a version, 'Nothing' for one the codec does not
    -- know.
    }


-- | The codec of a record kept whole at one version: the record's
-- generic JSON encoding as the fields after @version@, read back by its
-- generic decoding at that version alone. A record whose generic
-- encoding is not an object cannot happen (a record's generic encoding
-- is always one), so that case is a bug trap, not a file. From a record
-- @{a = 1, b = "x"}@ at version 2 the file reads
-- @{"version":2,"a":1,"b":"x"}@.
recordCodec :: (ToJSON a, FromJSON a) => Int -> StateCodec a
recordCodec version =
    StateCodec
        { version
        , encode = \record -> case toJSON record of
            Object fields -> fields
            -- A record's generic encoding is an object; anything else is a
            -- bug in the instance, not a file to write.
            other -> error $ "a state record encodes as an object, not " <> show other
        , decode = \fileVersion -> if fileVersion == version then Just (parseJSON . Object) else Nothing
        }


-- | The state in the file, 'Nothing' when there is no file yet.
readState :: (Files :> es) => FilePath -> StateCodec a -> Eff es (Either StateFailure (Maybe a))
readState path codec =
    readBytes path >>= \case
        Left failure
            | failure.problem == Missing -> pure $ Right Nothing
            | otherwise -> pure $ Left $ StateFailure path $ StateUnreadable failure.problem
        Right raw ->
            pure $ either (Left . StateFailure path) (Right . Just) $ decodeStateFile codec $ LBS.fromStrict raw


-- | Write the state whole, and log it.
writeState :: (Files :> es, Log :> es) => FilePath -> StateCodec a -> a -> Eff es (Either StateFailure ())
writeState path codec state =
    writeBytes path (LBS.toStrict $ encodeStateFile codec state) >>= \case
        Left failure -> pure $ Left $ StateFailure path $ StateUnwritable failure.problem
        Right () -> do
            logEvent $ StateWritten path
            pure $ Right ()


-- | The file's JSON: @version@ first, then the codec's fields. From a
-- codec at version 2 and fields @note@ and @count@ the file starts
-- @{"version":2,"note":...@.
encodeStateFile :: StateCodec a -> a -> LBS.ByteString
encodeStateFile codec state =
    Encoding.encodingToLazyByteString $
        Encoding.pairs $
            Encoding.pair "version" (Aeson.toEncoding codec.version)
                <> foldMap (\(key, value) -> Encoding.pair key (Aeson.toEncoding value)) fields
  where
    fields = KeyMap.toList $ KeyMap.delete "version" $ codec.encode state


-- | Read the file's JSON: its version picks the reader.
decodeStateFile :: StateCodec a -> LBS.ByteString -> Either StateProblem a
decodeStateFile codec raw = do
    (fileVersion, fields) <-
        either (Left . StateUndecodable . T.pack) Right $
            Aeson.eitherDecode raw
                >>= parseEither (withObject "state file" $ \file -> (,) <$> file .: "version" <*> pure file)
    reader <- maybe (Left $ StateUnknownVersion fileVersion) Right $ codec.decode fileVersion
    either (Left . StateUndecodable . T.pack) Right $ parseEither reader fields


-- | A state file that could not be used: the file and why.
data StateFailure = StateFailure
    { path :: FilePath
    -- ^ The state file.
    , problem :: StateProblem
    -- ^ Why it could not be used.
    }
    deriving stock (Eq, Show)


-- | Why a state file could not be used.
data StateProblem
    = -- | The file could not be read.
      StateUnreadable FileProblem
    | -- | The file could not be written.
      StateUnwritable FileProblem
    | -- | The file is not JSON of the codec's shape: the field that did not
      -- decode.
      StateUndecodable Text
    | -- | The file's version is one the codec does not know: an older tool
      -- stops here rather than drop what a newer one wrote.
      StateUnknownVersion Int
    deriving stock (Eq, Show)


-- | One line: the file, why, and the next step.
describeStateFailure :: StateFailure -> Text
describeStateFailure failure = T.pack failure.path <> ": " <> describeStateProblem failure.problem


-- | Why, and the next step; the caller names the file.
describeStateProblem :: StateProblem -> Text
describeStateProblem = \case
    StateUnreadable problem -> describeFileProblem problem
    StateUnwritable problem -> describeFileProblem problem
    StateUndecodable what -> "the state file does not decode (" <> what <> "); move it away to start over"
    StateUnknownVersion version ->
        "the state file is version "
            <> showText version
            <> ", which this tool does not read; a newer tool wrote it"
