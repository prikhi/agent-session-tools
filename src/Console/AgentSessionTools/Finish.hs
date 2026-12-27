{- | How one invocation ends: the process exits with the report's code
through 'AgentSessionTools.Exit.exitCode'. Before the exit, a stop
prints its stderr lines, one per refusal or one per path an error names,
then its next command. 'orStop' turns a read's failure into its stop
line; 'orStops' turns several refusals, or an error's several paths,
into their lines, then the one next command. A run under
'dyingBySignalStop' ends by the signal itself when a bounded run's
handler caught a stop of the tool ('SignalStop'): 'dieBySignal' restores
the signal's default disposition and raises the signal to the tool's
own process, so no exit code is minted for it.
-}
module Console.AgentSessionTools.Finish
    ( finish
    , stop
    , stopUsage
    , orStop
    , orStops
    , dyingBySignalStop
    ) where

import Control.Exception (handle)
import Data.List.NonEmpty (NonEmpty)
import Effectful (Eff, IOE, liftIO, (:>))
import System.Exit (exitWith)
import System.IO (stderr)
import System.Posix.Signals (Handler (Default), installHandler, raiseSignal)

import Data.Text.IO qualified as T

import AgentSessionTools.Cli.Types (CommandLineError, commandLineErrorExit)
import AgentSessionTools.Exit (Exit, exitCode)
import AgentSessionTools.Process.Signal (SignalStop (..))
import AgentSessionTools.Render (Stop, renderStop, renderStops, usageStop)


-- | Exit the process with the exit's code.
finish :: Exit -> IO a
finish = exitWith . exitCode


-- | Print the stop line to stderr, then exit with the exit's code.
stop :: Stop -> Exit -> IO a
stop line exit = do
    T.hPutStr stderr $ renderStop line
    finish exit


-- | A command line that does not parse: its stop line, exit 2.
stopUsage :: CommandLineError -> IO a
stopUsage usage = stop (usageStop usage) (commandLineErrorExit usage)


-- | The value, or the stop line and the exit the failure stands for.
orStop :: (IOE :> es) => (e -> Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStop toStop toExit = either (\failure -> liftIO $ stop (toStop failure) (toExit failure)) pure


-- | The value, or the stop lines (one per refusal, or one per path an
-- error names, rendered in order by 'renderStops', the one next command
-- on the last) and the exit the failure stands for.
orStops :: (IOE :> es) => (e -> NonEmpty Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStops toStops toExit = either (\failure -> liftIO $ stops (toStops failure) (toExit failure)) pure
  where
    stops stopLines exit = do
        T.hPutStr stderr $ renderStops stopLines
        finish exit


-- | The run, under the one catch of a signal stop: a 'SignalStop' a
-- bounded run's handler threw ends the tool by that signal
-- ('dieBySignal'), after the wait's exception handler has ended the
-- suite's group.
dyingBySignalStop :: IO a -> IO a
dyingBySignalStop = handle dieBySignal


-- | Die by the signal: its default disposition restored, then the signal
-- raised to the tool's own process, which ends it. The call never
-- returns; the line after the raise is a bug trap, since a signal whose
-- default disposition is to end the process ends it before that line.
dieBySignal :: SignalStop -> IO a
dieBySignal stopped = do
    _ <- installHandler stopped.unSignalStop Default Nothing
    raiseSignal stopped.unSignalStop
    error $
        "the signal "
            <> show stopped.unSignalStop
            <> " was raised with its default disposition and did not end the process"
