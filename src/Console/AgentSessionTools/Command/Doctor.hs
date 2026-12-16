{- | The wiring for @doctor@ and @scan@: read what each needs, run it
under the local stack, print, exit.
-}
module Console.AgentSessionTools.Command.Doctor
    ( runDoctor
    , runScan
    ) where

import Effectful (liftIO)
import System.Directory (getCurrentDirectory)

import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Doctor
    ( DoctorInput (..)
    , ProfileFound (..)
    , Timed (..)
    , TokenStatus (..)
    , doctor
    , doctorExit
    , timed
    )
import AgentSessionTools.Exit (Exit (Unreachable))
import AgentSessionTools.Git (defaultBaseRef)
import AgentSessionTools.Profile
    ( Profile (..)
    , ProfileEntry (..)
    , RepoProfile (..)
    , profileErrorExit
    , profilesDirectory
    )
import AgentSessionTools.Render (checkoutRefusal, profileRefusal, renderDoctor, renderScan, scanRefusal)
import AgentSessionTools.Scan (ScanInput (..), scan, scanErrorExit, scanExit, scanTerms)
import AgentSessionTools.State (stateDirectory)
import AgentSessionTools.Token (ghProgram, readGhToken)
import Console.AgentSessionTools.Finish (finish, refuse)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Checkout (..), Setting (..), locate, profileInUse)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @doctor@: the checkout and the profile, the token's status, then
-- the checks; exit 1 when a line is broken.
runDoctor :: Shared -> IO ()
runDoctor shared = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        setting <-
            locate profilesDir shared.profile cwd
                >>= either (\e -> liftIO $ refuse (profileRefusal "doctor" e) (profileErrorExit e)) pure
        profile <- case (setting.checkout.value, profileInUse setting) of
            (Right checkout, Just entry) -> do
                stateDir <- liftIO $ stateDirectory entry.name checkout.root
                pure $ Just ProfileFound {entry, stateDir}
            _ -> pure Nothing
        token <- timed $ liftIO $ either TokenNotRead (const TokenRead) <$> readGhToken ghProgram
        report <-
            doctor
                DoctorInput
                    { origin = Timed {value = (.origin) <$> setting.checkout.value, spent = setting.checkout.spent}
                    , profile
                    , profilesDir
                    , token
                    }
        liftIO $ printReport shared renderDoctor report
        liftIO $ finish $ doctorExit report


-- | Run @scan@: the checkout, the terms of every profile (the named one
-- alone under @--profile@), the base from the profile in use; exit 1 when
-- a term is found.
runScan :: Shared -> IO ()
runScan shared = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    runLocal $ do
        setting <-
            locate profilesDir shared.profile cwd
                >>= either (\e -> liftIO $ refuse (profileRefusal "scan" e) (profileErrorExit e)) pure
        checkout <-
            either (\e -> liftIO $ refuse (checkoutRefusal "scan" cwd e) Unreachable) pure setting.checkout.value
        let inUse = profileInUse setting
            terms = scanTerms $ maybe setting.profiles pure setting.named
        report <-
            scan
                ScanInput
                    { root = checkout.root
                    , base = defaultBaseRef $ (.profile.repo.defaultBase) =<< inUse
                    , terms
                    }
                >>= either (\e -> liftIO $ refuse (scanRefusal e) (scanErrorExit e)) pure
        liftIO $ printReport shared renderScan report
        liftIO $ finish $ scanExit report
