{- | The suite. It runs on one thread: several groups start programs (the
real git on scratch repositories, a fake gh written by the test, detached
children), and a child forked by one test between its fork and its exec
holds every file another test has open, so a script still being written
would be "text file busy" when it runs. The fixture server's own threads
are untouched by this.
-}
module Main (main) where

import Test.Tasty (defaultMain, localOption, testGroup)
import Test.Tasty.Runners (NumThreads (..))

import AgentSessionTools.CliTest qualified
import AgentSessionTools.ClockTest qualified
import AgentSessionTools.DoctorTest qualified
import AgentSessionTools.ExitTest qualified
import AgentSessionTools.FilesTest qualified
import AgentSessionTools.GitHub.ActivityTest qualified
import AgentSessionTools.GitHub.EffectsTest qualified
import AgentSessionTools.GitHub.Http.PagingTest qualified
import AgentSessionTools.GitHub.Http.RetryTest qualified
import AgentSessionTools.GitHub.Http.StatusTest qualified
import AgentSessionTools.GitHub.Http.TransportTest qualified
import AgentSessionTools.GitHub.HttpTest qualified
import AgentSessionTools.GitHub.WireTest qualified
import AgentSessionTools.GitTest qualified
import AgentSessionTools.LogTest qualified
import AgentSessionTools.PrivateTest qualified
import AgentSessionTools.ProcessTest qualified
import AgentSessionTools.ProfileTest qualified
import AgentSessionTools.RenderTest qualified
import AgentSessionTools.ScanTest qualified
import AgentSessionTools.StateTest qualified
import AgentSessionTools.TokenTest qualified
import ModuleRulesTest qualified


-- | Run every test group.
main :: IO ()
main =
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
                , AgentSessionTools.PrivateTest.tests
                , AgentSessionTools.TokenTest.tests
                , AgentSessionTools.ProcessTest.tests
                , AgentSessionTools.GitTest.tests
                , AgentSessionTools.ProfileTest.tests
                , AgentSessionTools.DoctorTest.tests
                , AgentSessionTools.ScanTest.tests
                , AgentSessionTools.RenderTest.tests
                , AgentSessionTools.CliTest.tests
                , AgentSessionTools.GitHub.Http.TransportTest.tests
                , AgentSessionTools.GitHub.Http.RetryTest.tests
                , AgentSessionTools.GitHub.Http.StatusTest.tests
                , AgentSessionTools.GitHub.Http.PagingTest.tests
                , AgentSessionTools.GitHub.HttpTest.tests
                , AgentSessionTools.GitHub.WireTest.tests
                , AgentSessionTools.GitHub.ActivityTest.tests
                , AgentSessionTools.GitHub.EffectsTest.tests
                ]
