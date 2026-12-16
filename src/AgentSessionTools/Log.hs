{-# LANGUAGE TypeFamilies #-}

{- | What the tool reports about its own doings, as typed events: one
stderr line each. An event holds paths, counts and durations only, never
a header or a token, so logging cannot leak a secret. Tests collect the
events instead of printing them.
-}
module AgentSessionTools.Log
    ( Log (..)
    , LogEvent (..)
    , logEvent
    , runLogStderr
    , renderLogEvent
    ) where

import Data.Text (Text)
import Data.Time (NominalDiffTime)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)
import System.IO (stderr)

import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.GitHub.Types (ApiPath, Seconds (..), renderApiPath)


-- | The logging effect.
data Log :: Effect where
    Emit :: LogEvent -> Log m ()


type instance DispatchOf Log = Dynamic


-- | Something the tool did that a reader may want to know.
data LogEvent
    = -- | A read is sent again after a gateway error or a broken
      -- connection: the path, which retry this is (the first or the
      -- second), and the wait before it.
      Retried ApiPath Int NominalDiffTime
    | -- | A read hit GitHub's rate limit and waits this long to try
      -- again.
      RateLimitWait ApiPath Seconds
    | -- | A state file was written whole.
      StateWritten FilePath
    deriving stock (Eq, Show)


-- | Record an event.
logEvent :: (Log :> es) => LogEvent -> Eff es ()
logEvent = send . Emit


-- | Write events to stderr, one line each.
runLogStderr :: (IOE :> es) => Eff (Log : es) a -> Eff es a
runLogStderr = interpret_ $ \case
    Emit event -> liftIO $ T.hPutStrLn stderr $ renderLogEvent event


-- | One line, prefixed with @agent-session-tools:@.
renderLogEvent :: LogEvent -> Text
renderLogEvent =
    ("agent-session-tools: " <>) . \case
        Retried path n delay ->
            renderApiPath path <> ": retry " <> tshow n <> " after " <> T.pack (show delay)
        RateLimitWait path seconds ->
            renderApiPath path <> ": rate limited; waiting " <> tshow seconds.unSeconds <> " s to try again"
        StateWritten path -> "state written: " <> T.pack path
  where
    tshow :: Int -> Text
    tshow = T.pack . show
