{- | A stop of the tool by a signal while a bounded run waits:
'SignalStop', the exception the bounded run's handlers throw to the
waiting thread, carrying the signal, so the wait's exception handler
ends the suite's group before the stop reaches the top; and the signals it is
caught on ('stopSignals': TERM, INT and HUP).
-}
module AgentSessionTools.Process.Signal
    ( SignalStop (..)
    , stopSignals
    ) where

import Control.Exception (Exception)
import System.Posix.Signals (Signal, sigHUP, sigINT, sigTERM)


-- | The tool was sent one of 'stopSignals' while a bounded run waited:
-- the signal.
newtype SignalStop = SignalStop {unSignalStop :: Signal}
    deriving stock (Eq, Show)


instance Exception SignalStop


-- | The signals a stop of the tool is caught on: TERM (the harness ending
-- the command), INT (a terminal's interrupt) and HUP (a terminal's
-- hangup). Any other signal is not caught, so KILL and QUIT leave a
-- bounded run's group running.
stopSignals :: [Signal]
stopSignals = [sigTERM, sigINT, sigHUP]
