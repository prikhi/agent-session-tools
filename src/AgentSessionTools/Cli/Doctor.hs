{- | The @doctor@ and @scan@ specs: their help, the one exit list of each
(the exits beyond 2 and 6, which every command shares), and the requests
each makes per run.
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


-- | @doctor@: the seven checks.
doctor :: Node
doctor =
    leaf
        Spec
            { name = "doctor"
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
                    <> "merge base with <ref> here, so the commits HEAD reaches in this clone were scanned`, and "
                    <> "the scratch check, when the profile has patterns, counts every file of HEAD as added. A "
                    <> "shallow clone holds no commit past its depth, so older commits are unread, and a `commit` "
                    <> "or `added` hit or a `scratch` line may then be the base's own history. When the profile "
                    <> "sets [repository] default-base, the report's last line is the next command, a fetch of "
                    <> "that base that deepens a shallow clone; without it the ref is origin/HEAD and no next line "
                    <> "prints: set default-base and run scan again. Then: run the printed fetch and scan again; "
                    <> "when it fails with couldn't find remote ref, the base is not on the remote: check its name "
                    <> "(git ls-remote --heads origin) and fix default-base, and only when the name is right (a "
                    <> "repository's first push) are the scratch lines true; when it runs and the clause remains, "
                    <> "the branch shares no history with its base: run git merge --allow-unrelated-histories "
                    <> "<ref>, with <ref> the one the verdict names, then scan again, never before the fetch. Act "
                    <> "on a scratch line when the verdict names no missing merge base, or when the fetch found "
                    <> "the base absent from the remote."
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


-- | @doctor@'s exits beyond 2 and 6 (which every command shares) with
-- what each means here: the one list, which
-- 'AgentSessionTools.Doctor.doctorExit' ranges over.
doctorExitHelp :: [(Exit, String)]
doctorExitHelp =
    [ (Done, "no check is broken (a check may be skipped)")
    , (SubjectFailed, "a check is broken")
    ]


-- | @scan@'s exits beyond 2 and 6 (which every command shares) with what
-- each means here: the one list, which 'AgentSessionTools.Scan.scanExit'
-- ranges over.
scanExitHelp :: [(Exit, String)]
scanExitHelp =
    [ (Done, "no hit or every hit allowed and no scratch file added")
    , (SubjectFailed, "a hit no entry allows or a file the branch adds whose name matches a scratch pattern")
    ]
