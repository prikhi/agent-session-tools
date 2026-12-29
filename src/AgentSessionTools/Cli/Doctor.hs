{- | The @doctor@ and @scan@ specs: their summary, their help, the one exit
list of each (the exits beyond 2 and 6, which every command shares), and
the requests each makes per run; and the scan page's line
('scanPageLine'), which ends @scan@'s help and @pr open@'s.
-}
module AgentSessionTools.Cli.Doctor
    ( doctor
    , scan
    , doctorRequests
    , scanRequests
    , doctorExitHelp
    , scanExitHelp
    , scanPageLine
    ) where

import System.Console.CmdArgs.Explicit (Help)

import AgentSessionTools.Cli.Internal.Spec (Node, Spec (..), leaf, pageLine)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Page.Types (UsePage (..))


-- | @doctor@: the seven checks.
doctor :: Node
doctor =
    leaf
        Spec
            { name = "doctor"
            , summary = "Check that this machine can run the tool in this checkout"
            , help =
                "Run it first in a checkout, and when another command's error line names it. Check that this "
                    <> "machine can run the tool here: a profile matches the checkout's origin, gh is logged in, the "
                    <> "token is readable, the state dir is writable, git and gh are present, and the gate log dir "
                    <> "is writable (skipped when the profile has no [gate] table, or, when the state dir line "
                    <> "skips, with that line's reason). One line per check, with where it ran and what it cost."
            , exits = doctorExitHelp
            , requests = doctorRequests
            , stateFiles = "none"
            , start = ()
            , flags = []
            , arguments = ([], Nothing)
            , finish = \_ () -> Right Doctor
            }


-- | @scan@: the private-terms and scratch-file scan.
scan :: Node
scan =
    leaf
        Spec
            { name = "scan"
            , summary = "Scan the tree and the branch's commits for private terms"
            , help =
                "Scan for private terms: the tracked files on disk, the commit messages since the merge base "
                    <> "with the default branch, and the lines those commits added. Run it before a push. It "
                    <> "prints the verdict line, then one line per hit, then one `scratch` line per scratch file "
                    <> "(a session's own draft, named by the profile's [scratch] patterns), "
                    <> "then one `allowed` line per entry with how "
                    <> "many hits that entry allowed. The profile in use (--profile, else the one matching the "
                    <> "checkout's origin) can "
                    <> "allow its terms in named tracked files, one term per [[private.allow]] entry. Never "
                    <> "allowed: a hit in a commit message, a hit of an attribution term built into the tool, "
                    <> "or a hit in a line a commit added to a file whose name holds a double quote, a backslash "
                    <> "or an ASCII control character. With a [scratch] table in the profile in use (shell globs "
                    <> "over a file's own name, such as msg*.txt), it also fails on each file the branch adds (HEAD "
                    <> "holds it and the merge base does not) whose name matches one, one `scratch` line each with "
                    <> "its pattern. No allow entry applies to a scratch file; a commit that takes it out of the "
                    <> "branch clears it (git rm --cached keeps it on disk). With no merge base with the base ref "
                    <> "(the base never fetched here, a shallow clone, a mistyped default-base, or no history "
                    <> "shared with the base), with a [scratch] table or without, the verdict line ends with `; no "
                    <> "merge base with <ref> here, so the commits HEAD reaches in this clone were scanned`, adding "
                    <> "`and every file of HEAD counted as added` when the profile has scratch patterns; a "
                    <> "`scratch`, `commit` or `added` line the scan then prints may be the base's own history. "
                    <> "When the profile sets [repository] default-base, the report's last line is the next "
                    <> "command, a fetch of that base: run it, then scan again; without it the ref is origin/HEAD "
                    <> "and no next line prints: set default-base and run scan again. Act on a `scratch`, `commit` "
                    <> "or `added` line only when the verdict names no missing merge base, or when that fetch "
                    <> "failed with couldn't find remote ref and git ls-remote --heads origin lists no branch at "
                    <> "all (a repository's first push); when it lists branches but not the base, fix "
                    <> "default-base, then scan again. The other cases (a clone still shallow after the fetch, a "
                    <> "branch with no history shared with its base) and what to do in each are in its docs/use page, "
                    <> scanPageLine
            , exits = scanExitHelp
            , requests = scanRequests
            , stateFiles = "none"
            , start = ()
            , flags = []
            , arguments = ([], Nothing)
            , finish = \_ () -> Right Scan
            }


-- | The tail of the line that ends @scan@'s help and @pr open@'s: the scan
-- page's section on a missing merge base, which holds the way out of the
-- cases the helps leave to it.
scanPageLine :: Help
scanPageLine = pageLine ScanPage "When scan finds no merge base" "scan"


-- | The requests one @doctor@ run makes: @gh auth status@, which checks
-- the stored login against GitHub.
doctorRequests :: Int
doctorRequests = 1


-- | The requests one @scan@ run makes: none.
scanRequests :: Int
scanRequests = 0


-- | @doctor@'s exits beyond 2 and 6 (which every command shares) with
-- what each means here: the one list, which
-- 'AgentSessionTools.Doctor.doctorExit' maps a report to.
doctorExitHelp :: [(Exit, String)]
doctorExitHelp =
    [ (Done, "no check is broken (a check may be skipped)")
    , (SubjectFailed, "a check is broken")
    ]


-- | @scan@'s exits beyond 2 and 6 (which every command shares) with what
-- each means here: the one list, which 'AgentSessionTools.Scan.scanExit'
-- maps a report to.
scanExitHelp :: [(Exit, String)]
scanExitHelp =
    [ (Done, "no hit or every hit allowed and no scratch file added")
    , (SubjectFailed, "a hit no entry allows or a file the branch adds whose name matches a scratch pattern")
    ]
