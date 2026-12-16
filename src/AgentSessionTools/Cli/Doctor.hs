{- | The @doctor@ and @scan@ specs: their help, their exits from the
report types, and the requests each makes per run, as constants the
suite checks against the fakes' call counts.
-}
module AgentSessionTools.Cli.Doctor
    ( doctor
    , scan
    , doctorRequests
    , scanRequests
    , doctorExitHelp
    , scanExitHelp
    ) where

import AgentSessionTools.Cli.Internal.Spec (Node, Spec (..), leaf)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))


-- | @doctor@: the six checks.
doctor :: Node
doctor =
    leaf
        Spec
            { name = "doctor"
            , help =
                "Check that this machine can run the tool here: a profile matches the checkout's origin, "
                    <> "gh is logged in, the token is readable, the state dir is writable, git and gh are present; "
                    <> "one line per check, with where it ran and what it cost."
            , exits = doctorExitHelp
            , requests = doctorRequests
            , stateFiles = "none"
            , start = ()
            , flags = []
            , args = ([], Nothing)
            , finish = \_ () -> Right Doctor
            }


-- | @scan@: the private-terms scan.
scan :: Node
scan =
    leaf
        Spec
            { name = "scan"
            , help =
                "Scan the tracked files of the working tree and the commit messages since the merge base "
                    <> "with the default branch for private terms: every profile's terms (the named profile's "
                    <> "alone under --profile) and the attribution trailer; one line per hit."
            , exits = scanExitHelp
            , requests = scanRequests
            , stateFiles = "none"
            , start = ()
            , flags = []
            , args = ([], Nothing)
            , finish = \_ () -> Right Scan
            }


-- | The requests one @doctor@ run makes: @gh auth status@, which checks
-- the stored login against GitHub.
doctorRequests :: Int
doctorRequests = 1


-- | The requests one @scan@ run makes: none.
scanRequests :: Int
scanRequests = 0


-- | @doctor@'s exits with what each means here; the exits are
-- 'AgentSessionTools.Doctor.doctorExits'.
doctorExitHelp :: [(Exit, String)]
doctorExitHelp = [(Done, "every check passed"), (SubjectFailed, "a check is broken")]


-- | @scan@'s exits with what each means here; the exits are
-- 'AgentSessionTools.Scan.scanExits'.
scanExitHelp :: [(Exit, String)]
scanExitHelp = [(Done, "no private term found"), (SubjectFailed, "a private term found")]
