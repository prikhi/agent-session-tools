{- | The exit of every command: one meaning each, the same across every
command. A report, a refusal or an error type carries its own
exit function beside it, named @<report>Exit@ (@doctorExit@); the process
exits through 'exitCode'.
-}
module AgentSessionTools.Exit
    ( Exit (..)
    , exitCode
    ) where

import System.Exit (ExitCode (..))


-- | How a run ended.
data Exit
    = -- | Done: the report printed, the gate passed, or the write landed as
      -- planned.
      Done
    | -- | The subject failed: a red required check, a gate that exited nonzero
      -- or vanished, a broken doctor line, a private term that no allow
      -- entry (a profile's [[private.allow]] table) allows, a file the
      -- branch adds whose name a scratch pattern of the profile in use
      -- matches, a write git declined (@commit@'s stage or commit: a
      -- hook failed, or git refused; @pr update@'s merge, on a conflict or
      -- otherwise, or its push), a commit to push holding a term, or no
      -- merge base here (@pr update@); a close-out whose failed proof
      -- kept its worktree and branch, a base that could not move, a head
      -- something other than the run moved, or a removal, a switch,
      -- a deletion or a fast-forward git declined (@pr finish@). For
      -- @mutate@: a mutant
      -- that survived, was flaky or was untested, or an unmutated run
      -- that failed. For @diagram render@: the renderer exited nonzero.
      SubjectFailed
    | -- | The call or the profile is what to fix: a usage or profile error
      -- (a profile missing the table a command needs among them), an
      -- allow entry naming a path that is not a tracked file the scan
      -- reads, a call naming a pull request GitHub does not have, or a
      -- file the call names that is not there (@mutate@'s mutants file,
      -- @diagram render@'s source); a read may have run, nothing was
      -- written.
      UsageError
    | -- | Refused before any write, by a pre-check or by GitHub's own
      -- refusal; the message names the next command when one exists.
      Refused
    | -- | Not finished: the subject is still running; the state is saved
      -- where the command keeps state.
      NotFinished
    | -- | Written, but the read-back differs from the plan, a commit git
      -- made could not be read back (@commit@), a read or a write
      -- failed after a merge, a push or a saved state file (@pr update@),
      -- a failure after a tick or a local write (@pr finish@), a
      -- worktree's file restored after a mutant read back otherwise,
      -- in bytes or in kind, or could not be read back, or a file the
      -- run removed is still there (@mutate@), or an image absent, empty
      -- or unread after the renderer's zero exit (@diagram render@).
      ReadBackDiffers
    | -- | The tool could not reach or read: GitHub, the network, a file
      -- it was told to read, or a git call or a program it could not run
      -- (@mutate@: git or the suite could not run; the worktree's add,
      -- reset, clean or root read failed; a copy was not made; a log
      -- was not written; the process table was not read); or, for
      -- @mutate@, the worktree's root read ran and named another root,
      -- so the path is no worktree of this checkout and the suite's git
      -- calls there would reach that other checkout, which nothing of
      -- the tool's can mend; or, for @diagram render@, the source the
      -- disk would not read, OUT's path it would not resolve, a working
      -- file it would not write, or the renderer not started.
      Unreachable
    deriving stock (Eq, Show, Bounded, Enum)


-- | The process exit code: 'Done' is success; the others are 1 to 6, in
-- declaration order.
exitCode :: Exit -> ExitCode
exitCode = \case
    Done -> ExitSuccess
    SubjectFailed -> ExitFailure 1
    UsageError -> ExitFailure 2
    Refused -> ExitFailure 3
    NotFinished -> ExitFailure 4
    ReadBackDiffers -> ExitFailure 5
    Unreachable -> ExitFailure 6
