{- | The wiring for @doctor@ and @scan@: read what each needs, run it
under the local stack, print, exit. A read that fails stops the run with
its stop line and exit, through 'orStop'; a scan that cannot run stops
the run with its stop lines (one when git or a tracked file cannot be
read, one per path an allow entry names that is not a tracked file the
scan reads) and its exit, through 'orStops'.
-}
module Console.AgentSessionTools.Command.Doctor
    ( runDoctor
    , runScan
    ) where

import Effectful (liftIO)
import System.Directory (getCurrentDirectory)

import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Doctor (DoctorInput (..), ProfileFound (..), Timed (..), doctor, doctorExit)
import AgentSessionTools.Git (gitFailureExit)
import AgentSessionTools.Profile
    ( PrivateProfile (..)
    , Profile (..)
    , ProfileEntry (..)
    , RepositoryProfile (..)
    , profileErrorExit
    , profilesDirectory
    )
import AgentSessionTools.Render (checkoutStop, profileStop, renderDoctor, renderScan, scanStops)
import AgentSessionTools.Scan (ScanInput (..), scan, scanErrorExit, scanExit, scanTerms)
import AgentSessionTools.State (stateDirectory)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Checkout (..), Setting (..), locate, profileInUse, scratchPatterns)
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
                pure $ Just ProfileFound {entry, stateDir, root = checkout.root}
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


-- | Run @scan@: the checkout; the terms of every profile on the machine;
-- from the profile in use (the one @--profile@ names, else the one
-- matching the checkout's origin) the base, the @[[private.allow]]@
-- entries and the @[scratch]@ patterns. The base is the profile's
-- @default-base@, and none (so @origin/HEAD@) when no
-- profile is in use or it sets no @default-base@; there are no entries
-- and no patterns when none is in use. Exit
-- 1 when a hit no entry allows, or a scratch file, is found; exit 2 when an entry names a
-- path that is not a tracked file the scan reads; exit 6 when git or a
-- tracked file cannot be read.
runScan :: Shared -> IO ()
runScan shared = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop "scan") profileErrorExit
        checkout <- orStop (checkoutStop "scan" cwd) gitFailureExit setting.checkout.value
        report <-
            scan
                ScanInput
                    { root = checkout.root
                    , base = (.profile.repository.defaultBase) =<< profileInUse setting
                    , terms = scanTerms setting.profiles
                    , allow = maybe [] (.allow) $ (.profile.private) =<< profileInUse setting
                    , scratch = maybe [] scratchPatterns $ profileInUse setting
                    }
                >>= orStops scanStops scanErrorExit
        liftIO $ printReport shared renderScan report
        liftIO $ finish $ scanExit report
