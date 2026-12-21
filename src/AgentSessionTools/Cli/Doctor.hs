{- | The @doctor@ and @scan@ specs: their help, the one exit list of each
(which the suite ties to the report's exit function and to the exits the
reports produce), and the requests each makes per run, as constants the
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
            , arguments = ([], Nothing)
            , finish = \_ () -> Right Doctor
            }


-- | @scan@: the private-terms scan.
scan :: Node
scan =
    leaf
        Spec
            { name = "scan"
            , help =
                "Scan for private terms: the tracked files as they are on disk, the commit messages since "
                    <> "the merge base with the default branch, and the lines those commits added; the terms "
                    <> "are every profile's, whichever profile --profile names, plus the attribution terms "
                    <> "held in code; the [[private.allow]] entries of the profile in use let a term stand in the "
                    <> "files they name. One line per hit, then one per allow entry with the hits it let stand."
            , exits = scanExitHelp
            , requests = scanRequests
            , stateFiles = "none"
            , start = ()
            , flags = []
            , arguments = ([], Nothing)
            , finish = \_ () -> Right Scan
            }


-- | The requests one @doctor@ run makes: @gh auth status@, which checks
-- the stored login against GitHub.
doctorRequests :: Int
doctorRequests = 1


-- | The requests one @scan@ run makes: none.
scanRequests :: Int
scanRequests = 0


-- | @doctor@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Doctor.doctorExit' ranges over.
doctorExitHelp :: [(Exit, String)]
doctorExitHelp = [(Done, "every check passed"), (SubjectFailed, "a check is broken")]


-- | @scan@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Scan.scanExit' ranges over.
scanExitHelp :: [(Exit, String)]
scanExitHelp = [(Done, "no private term found"), (SubjectFailed, "a private term found")]
