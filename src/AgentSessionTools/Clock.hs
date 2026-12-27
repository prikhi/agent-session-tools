{-# LANGUAGE TypeFamilies #-}

{- | Time as the tool sees it: the clock and a wait, as an effect. Every
timed wait of the tool's goes through it, so a test can run each on a
fake clock; nothing sleeps there. A bound a real interpreter puts on a
child's wait (the bounded run's @timeout@ in "AgentSessionTools.Process")
is no timed wait of the tool's and stays outside it (the Output law of
@AGENTS.md@, its timed-wait line). The real interpreter is the one
caller of 'threadDelay' in the tree (@.hlint.yaml@ fences it).
-}
module AgentSessionTools.Clock
    ( Clock (..)
    , now
    , wait
    , runClockIO
    ) where

import Control.Concurrent (threadDelay)
import Data.Time (NominalDiffTime, UTCTime, getCurrentTime)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)


-- | The clock operations.
data Clock :: Effect where
    -- | The time now.
    Now :: Clock m UTCTime
    -- | Wait this long.
    Wait :: NominalDiffTime -> Clock m ()


type instance DispatchOf Clock = Dynamic


-- | The time now.
now :: (Clock :> es) => Eff es UTCTime
now = send Now


-- | Wait this long; a wait of zero or less returns at once.
wait :: (Clock :> es) => NominalDiffTime -> Eff es ()
wait = send . Wait


-- | The wall clock and a real wait.
runClockIO :: (IOE :> es) => Eff (Clock : es) a -> Eff es a
runClockIO = interpret_ $ \case
    Now -> liftIO getCurrentTime
    Wait duration
        | duration <= 0 -> pure ()
        | otherwise -> liftIO $ threadDelay $ ceiling $ duration * 1_000_000
