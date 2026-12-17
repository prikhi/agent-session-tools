{-# LANGUAGE TypeFamilies #-}

{- | What the tool reports about its own doings, as typed events: one
stderr line each. An event holds paths, counts and durations only, never
a header or a token, so logging cannot leak a secret. Tests collect the
events instead of printing them; a detached process whose stderr is a
gate's log drops them, so the log holds the command's output and the
stop lines alone.
-}
module AgentSessionTools.Log
    ( Log (..)
    , LogEvent (..)
    , RetriedData (..)
    , RateLimitWaitData (..)
    , logEvent
    , runLogStderr
    , runLogNowhere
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
import AgentSessionTools.Text (showText)


-- | The logging effect.
data Log :: Effect where
    -- | Record an event.
    Emit :: LogEvent -> Log m ()


type instance DispatchOf Log = Dynamic


-- | Something the tool did that a reader may want to know.
data LogEvent
    = -- | A read is sent again after a gateway error or a broken
      -- connection.
      Retried RetriedData
    | -- | A read hit GitHub's rate limit and waits to try again.
      RateLimitWait RateLimitWaitData
    | -- | A state file was written whole.
      StateWritten FilePath
    deriving stock (Eq, Show)


-- | A read sent again: which, which retry, and the wait before it.
data RetriedData = RetriedData
    { path :: ApiPath
    -- ^ The path read.
    , attempt :: Int
    -- ^ Which retry this is: the first or the second.
    , wait :: NominalDiffTime
    -- ^ The wait before it.
    }
    deriving stock (Eq, Show)


-- | A read waiting a rate limit out: which, and for how long.
data RateLimitWaitData = RateLimitWaitData
    { path :: ApiPath
    -- ^ The path read.
    , wait :: Seconds
    -- ^ The wait before it is sent again.
    }
    deriving stock (Eq, Show)


-- | Record an event.
logEvent :: (Log :> es) => LogEvent -> Eff es ()
logEvent = send . Emit


-- | Write events to stderr, one line each.
runLogStderr :: (IOE :> es) => Eff (Log : es) a -> Eff es a
runLogStderr = interpret_ $ \case
    Emit event -> liftIO $ T.hPutStrLn stderr $ renderLogEvent event


-- | Drop every event: for the supervisor of a gate, whose stderr is the
-- gate's log, where a line about a state file would sit between the
-- command's output and its @EXIT=@ line.
runLogNowhere :: Eff (Log : es) a -> Eff es a
runLogNowhere = interpret_ $ \case
    Emit _ -> pure ()


-- | One line, prefixed with @agent-session-tools:@. From a first retry of
-- @/repos/x@ after half a second the line is @agent-session-tools:
-- /repos/x: retry 1 after 0.5s@.
renderLogEvent :: LogEvent -> Text
renderLogEvent =
    ("agent-session-tools: " <>) . \case
        Retried retried ->
            renderApiPath retried.path <> ": retry " <> showText retried.attempt <> " after " <> showText retried.wait
        RateLimitWait waited ->
            renderApiPath waited.path
                <> ": rate limited; waiting "
                <> showText waited.wait.unSeconds
                <> " s to try again"
        StateWritten path -> "state written: " <> T.pack path
