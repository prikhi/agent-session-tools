{-# LANGUAGE TypeFamilies #-}

{- | What the tool reports about its own doings, as typed events: one
stderr line each. An event holds paths, counts, durations and, for a
read a wait makes again, the read's failure, never a header or a token,
so logging cannot leak a secret. Tests collect the
events instead of printing them; a detached process whose stderr is a
gate's log drops them, so the log holds the command's output and the
stop lines alone.
-}
module AgentSessionTools.Log
    ( Log (..)
    , LogEvent (..)
    , RetriedData (..)
    , RateLimitWaitData (..)
    , ReadAgainData (..)
    , WaitedRead (..)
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

import AgentSessionTools.GitHub.Failure (ApiFailure, describeApiFailure)
import AgentSessionTools.GitHub.Types (ApiPath, PullNumber (..), Seconds (..), renderApiPath)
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
    | -- | A read under a wait failed for a reason that may pass, and the
      -- wait reads it again at its next poll.
      ReadAgain ReadAgainData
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


-- | A read under a wait that failed and is read again: which, and why.
data ReadAgainData = ReadAgainData
    { reading :: WaitedRead
    -- ^ The read that failed.
    , failure :: ApiFailure
    -- ^ Why it failed, a failure that may pass
    -- ('AgentSessionTools.GitHub.Failure.transientFailure').
    }
    deriving stock (Eq, Show)


-- | A read a wait makes again.
data WaitedRead
    = -- | The search for the signed-in user's open pull requests.
      OpenPullsSearch
    | -- | One pull request's activity read: its number.
      PullActivityRead PullNumber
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
-- /repos/x: retry 1 after 0.5s@; from pull request 7's read failing with
-- a 502 under a wait, @agent-session-tools: pull request 7's read failed
-- (server error 502; retry later); the wait reads it again at its next
-- poll@.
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
        ReadAgain again ->
            readWords again.reading
                <> " failed ("
                <> describeApiFailure again.failure
                <> "); the wait reads it again at its next poll"
  where
    readWords = \case
        OpenPullsSearch -> "the search for the open pull requests"
        PullActivityRead number -> "pull request " <> showText number.unPullNumber <> "'s read"
