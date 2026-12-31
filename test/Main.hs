{- | The suite. The fake gh scripts the token tests run are written, and
their handles closed, here before any test starts: a child forked by one
test between its fork and its exec holds every file another test has
open, so a script still being written when it is run would be "text file
busy". The suite still runs on one thread: on the default thread count
the detached-child cases of the Process tests race the child's exit
against the read of its process-table line (6 of 10 runs red, 2026-12-16,
in the fix pass after b964e28), and a test of a real OS child has no
clock to fake. The logged-run cases of the same tests read the child's
line before the child is reaped, so they do not race; they share the
one thread with the detached cases. One thread is also what lets a
@GitTest@ close-out case change the process's working directory
(@withCurrentDirectory@), which every thread of the process would see.
-}
module Main (main) where

import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (defaultMain, localOption, testGroup)
import Test.Tasty.Runners (NumThreads (..))

import AgentSessionTools.Census.DecisionsTest qualified
import AgentSessionTools.CensusTest qualified
import AgentSessionTools.Checks.DecisionsTest qualified
import AgentSessionTools.ChecksTest qualified
import AgentSessionTools.CliTest qualified
import AgentSessionTools.ClockTest qualified
import AgentSessionTools.Commit.DecisionsTest qualified
import AgentSessionTools.CommitTest qualified
import AgentSessionTools.Diagram.DecisionsTest qualified
import AgentSessionTools.DiagramTest qualified
import AgentSessionTools.DoctorTest qualified
import AgentSessionTools.ExitTest qualified
import AgentSessionTools.FilesTest qualified
import AgentSessionTools.Gate.DecisionsTest qualified
import AgentSessionTools.GateTest qualified
import AgentSessionTools.GitHub.ActivityTest qualified
import AgentSessionTools.GitHub.EffectsTest qualified
import AgentSessionTools.GitHub.FailureTest qualified
import AgentSessionTools.GitHub.Http.PagingTest qualified
import AgentSessionTools.GitHub.Http.RetryTest qualified
import AgentSessionTools.GitHub.Http.StatusTest qualified
import AgentSessionTools.GitHub.Http.TransportTest qualified
import AgentSessionTools.GitHub.HttpTest qualified
import AgentSessionTools.GitHub.WireTest qualified
import AgentSessionTools.GitTest qualified
import AgentSessionTools.LogTest qualified
import AgentSessionTools.Mutate.DecisionsTest qualified
import AgentSessionTools.MutateTest qualified
import AgentSessionTools.Page.DecisionsTest qualified
import AgentSessionTools.PageTest qualified
import AgentSessionTools.PrivateTest qualified
import AgentSessionTools.ProcessTest qualified
import AgentSessionTools.ProfileTest qualified
import AgentSessionTools.Ps.DecisionsTest qualified
import AgentSessionTools.PsTest qualified
import AgentSessionTools.Pull.DecisionsTest qualified
import AgentSessionTools.Pull.Finish.DecisionsTest qualified
import AgentSessionTools.Pull.FinishTest qualified
import AgentSessionTools.Pull.UpdateTest qualified
import AgentSessionTools.PullTest qualified
import AgentSessionTools.RenderTest qualified
import AgentSessionTools.ScanTest qualified
import AgentSessionTools.ScratchFilesTest qualified
import AgentSessionTools.StateTest qualified
import AgentSessionTools.TextTest qualified
import AgentSessionTools.ThreadsTest qualified
import AgentSessionTools.TokenTest qualified
import AgentSessionTools.Transcript.DecisionsTest qualified
import AgentSessionTools.Transcript.WireTest qualified
import AgentSessionTools.TranscriptTest qualified
import AgentSessionTools.Watch.DecisionsTest qualified
import AgentSessionTools.WatchTest qualified
import ModuleRulesTest qualified


-- | Run every test group.
main :: IO ()
main = withSystemTempDirectory "fake-gh" $ \scripts -> do
    tokenTests <- AgentSessionTools.TokenTest.setup scripts
    defaultMain $
        localOption (NumThreads 1) $
            testGroup
                "agent-session-tools"
                [ ModuleRulesTest.tests
                , AgentSessionTools.ExitTest.tests
                , AgentSessionTools.ClockTest.tests
                , AgentSessionTools.LogTest.tests
                , AgentSessionTools.FilesTest.tests
                , AgentSessionTools.StateTest.tests
                , AgentSessionTools.TextTest.tests
                , AgentSessionTools.PrivateTest.tests
                , tokenTests
                , AgentSessionTools.ProcessTest.tests
                , AgentSessionTools.GitTest.tests
                , AgentSessionTools.ProfileTest.tests
                , AgentSessionTools.DoctorTest.tests
                , AgentSessionTools.ScanTest.tests
                , AgentSessionTools.ScratchFilesTest.tests
                , AgentSessionTools.Gate.DecisionsTest.tests
                , AgentSessionTools.GateTest.tests
                , AgentSessionTools.Ps.DecisionsTest.tests
                , AgentSessionTools.PsTest.tests
                , AgentSessionTools.ThreadsTest.tests
                , AgentSessionTools.Checks.DecisionsTest.tests
                , AgentSessionTools.ChecksTest.tests
                , AgentSessionTools.Watch.DecisionsTest.tests
                , AgentSessionTools.WatchTest.tests
                , AgentSessionTools.Pull.DecisionsTest.tests
                , AgentSessionTools.Pull.UpdateTest.tests
                , AgentSessionTools.Pull.FinishTest.tests
                , AgentSessionTools.Pull.Finish.DecisionsTest.tests
                , AgentSessionTools.PullTest.tests
                , AgentSessionTools.Transcript.WireTest.tests
                , AgentSessionTools.Transcript.DecisionsTest.tests
                , AgentSessionTools.TranscriptTest.tests
                , AgentSessionTools.Census.DecisionsTest.tests
                , AgentSessionTools.CensusTest.tests
                , AgentSessionTools.Commit.DecisionsTest.tests
                , AgentSessionTools.CommitTest.tests
                , AgentSessionTools.Mutate.DecisionsTest.tests
                , AgentSessionTools.MutateTest.tests
                , AgentSessionTools.Page.DecisionsTest.tests
                , AgentSessionTools.PageTest.tests
                , AgentSessionTools.Diagram.DecisionsTest.tests
                , AgentSessionTools.DiagramTest.tests
                , AgentSessionTools.RenderTest.tests
                , AgentSessionTools.CliTest.tests
                , AgentSessionTools.GitHub.FailureTest.tests
                , AgentSessionTools.GitHub.Http.TransportTest.tests
                , AgentSessionTools.GitHub.Http.RetryTest.tests
                , AgentSessionTools.GitHub.Http.StatusTest.tests
                , AgentSessionTools.GitHub.Http.PagingTest.tests
                , AgentSessionTools.GitHub.HttpTest.tests
                , AgentSessionTools.GitHub.WireTest.tests
                , AgentSessionTools.GitHub.ActivityTest.tests
                , AgentSessionTools.GitHub.EffectsTest.tests
                ]
