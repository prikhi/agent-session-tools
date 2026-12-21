{- | The @doctor@ and @scan@ specs: their help, the one exit list of each,
and the requests each makes per run.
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
                    <> "the merge base with the default branch, and the lines those commits added. "
                    <> "Run it before a push. The terms are every profile's, plus the two attribution terms "
                    <> "built into the tool. The profile in use (the one --profile names, else the one the "
                    <> "checkout's origin picks) gives the default branch and the [[private.allow]] entries. "
                    <> "With no profile in use, the default branch is origin/HEAD and no entry counts. Each "
                    <> "entry names one of that profile's terms and the tracked files it may sit in. A hit of "
                    <> "that term in those files, on disk or in a line a commit added there, is let stand: it "
                    <> "gets no hit line and does not fail the scan. A hit in a commit message is never let "
                    <> "stand. An entry naming a path git does not track stops the scan before it reads a "
                    <> "file (exit 2). One line per hit, then one allowed line per entry with how many hits "
                    <> "it let stand, 0 included. The first line adds the total let stand when it is not 0."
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
scanExitHelp =
    [ (Done, "no private term found outside what the allow entries let stand")
    , (SubjectFailed, "a private term found that no allow entry lets stand")
    ]
