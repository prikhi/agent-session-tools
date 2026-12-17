{- | The wiring for @doctor@ and @scan@: read what each needs, run it
under the local stack, print, exit. A read that fails stops the run with
its stop line and exit, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Doctor
    ( runDoctor
    , runScan
    ) where

import Effectful (Eff, IOE, liftIO, (:>))
import System.Directory (getCurrentDirectory)

import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Doctor (DoctorInput (..), ProfileFound (..), Timed (..), doctor, doctorExit)
import AgentSessionTools.Exit (Exit (Unreachable))
import AgentSessionTools.Git (defaultBaseRef)
import AgentSessionTools.Profile
    ( Profile (..)
    , ProfileEntry (..)
    , RepositoryProfile (..)
    , profileErrorExit
    , profilesDirectory
    )
import AgentSessionTools.Render (Stop, checkoutStop, profileStop, renderDoctor, renderScan, scanStop)
import AgentSessionTools.Scan (ScanInput (..), scan, scanErrorExit, scanExit, scanTerms)
import AgentSessionTools.State (stateDirectory)
import Console.AgentSessionTools.Finish (finish, stop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Checkout (..), Setting (..), locate, profileInUse)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @doctor@: the checkout and the profile, then the checks; exit 1
-- when a line is broken.
runDoctor :: Shared -> IO ()
runDoctor shared = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop "doctor") profileErrorExit
        profile <- case (setting.checkout.value, profileInUse setting) of
            (Right checkout, Just entry) -> do
                stateDir <- liftIO $ stateDirectory entry.name checkout.root
                pure $ Just ProfileFound {entry, stateDir}
            _ -> pure Nothing
        report <-
            doctor
                DoctorInput
                    { origin = Timed {value = (.origin) <$> setting.checkout.value, spent = setting.checkout.spent}
                    , profile
                    , profilesDir
                    }
        liftIO $ printReport shared renderDoctor report
        liftIO $ finish $ doctorExit report


-- | Run @scan@: the checkout, the terms of every profile on the machine
-- (@--profile@ picks the base only), the base from the profile in use;
-- exit 1 when a term is found.
runScan :: Shared -> IO ()
runScan shared = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop "scan") profileErrorExit
        checkout <- orStop (checkoutStop "scan" cwd) (const Unreachable) setting.checkout.value
        report <-
            scan
                ScanInput
                    { root = checkout.root
                    , base = defaultBaseRef $ (.profile.repository.defaultBase) =<< profileInUse setting
                    , terms = scanTerms setting.profiles
                    }
                >>= orStop scanStop scanErrorExit
        liftIO $ printReport shared renderScan report
        liftIO $ finish $ scanExit report


-- | The value, or the stop line and the exit the failure stands for.
orStop :: (IOE :> es) => (e -> Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStop toStop toExit = either (\failure -> liftIO $ stop (toStop failure) (toExit failure)) pure
