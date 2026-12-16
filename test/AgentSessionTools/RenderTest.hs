{- | The renderers: the first line is the verdict, every line is ASCII,
the columns align, and a refusal has the one form every command uses,
with its next command on its own line.
-}
module AgentSessionTools.RenderTest
    ( tests
    ) where

import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.List qualified as List
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.Build (fullSha)
import AgentSessionTools.Cli.Types (UsageError (..))
import AgentSessionTools.Doctor
    ( DoctorCheck (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , DoctorLine (..)
    , DoctorReport (..)
    , Ran (..)
    , Result (..)
    , SkipReason (..)
    , Spent (..)
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Git (GitFailure (..), GitRead (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), Sha (..), mkNonZeroExit)
import AgentSessionTools.Private (Term, mkTerm)
import AgentSessionTools.Profile (ProfileError (..), ProfileName (..))
import AgentSessionTools.Render
    ( Refusal (..)
    , checkoutRefusal
    , encodeReport
    , profileRefusal
    , renderDoctor
    , renderRefusal
    , renderScan
    , scanRefusal
    , tokenRefusal
    , usageRefusal
    )
import AgentSessionTools.Scan
    ( HitSite (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanReport (..)
    )
import AgentSessionTools.Token (TokenError (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Render"
        [ testCase
            "doctor: the verdict first, then one aligned ASCII line per check: mark, where it ran, cost, finding"
            $ do
                let text = renderDoctor mixed
                    lines' = T.lines text
                assertPlainAscii text
                take 1 lines' @?= ["FAIL: 1 check broken, 3 checks passed, 2 checks skipped"]
                length lines' @?= 7
                map (T.take 4) (drop 1 lines') @?= ["OK  ", "SKIP", "FAIL", "SKIP", "OK  ", "OK  "]
                List.nub (map (T.length . fst . T.breakOn " ms  ") (drop 1 lines')) @?= [44]
                assertContains "profile matches origin" text
                assertContains "github" text
                assertContains "gh is not logged in; next: gh auth login --hostname github.com" text
                assertContains "skipped: no profile for this origin" text
                assertContains "git version 2.49.0" text
                T.takeWhile (/= '\n') (renderDoctor DoctorReport {lines = take 1 mixed.lines}) @?= "OK: 1 check passed"
        , testCase "scan: the verdict first, then one line per hit: its kind, its site and the term as configured" $ do
            let text = renderScan hits
            assertPlainAscii text
            T.lines text
                @?= [ "FAIL: 2 private term hits in 3 files and 2 commits (1 binary file skipped)"
                    , "file    src/a.hs:12                                 secret-host"
                    , "commit  " <> aSha.unSha <> ":3  Private/"
                    ]
            T.takeWhile (/= '\n') (renderScan hits {hits = [], binariesSkipped = 0})
                @?= "OK: no private term in 3 files and 2 commits"
        , testCase "a report's JSON form is one line ending in a newline" $ do
            let text = encodeReport hits
            T.count "\n" text @?= 1
            T.last text @?= '\n'
            assertContains "\"filesScanned\":3" text
        , testCase "a refusal is one line in the one form, then the next command on its own line when there is one" $ do
            renderRefusal (Refusal "scan" "git could not answer" "the checkout" "git exited 128" doctorNext)
                @?= "agent-session-tools: scan: git could not answer (the checkout); git exited 128.\n"
                    <> "next: agent-session-tools doctor\n"
            renderRefusal (Refusal "doctor" "no profile named x" "/p" "name a file." Nothing)
                @?= "agent-session-tools: doctor: no profile named x (/p); name a file.\n"
        , testCase "every refusal builder's line is ASCII, in the form, and names the command" $
            mapM_
                ( \(refusal, command) -> do
                    let text = renderRefusal refusal
                    assertPlainAscii text
                    assertContains ("agent-session-tools: " <> command <> ": ") text
                    assertContains "); " text
                    assertNotContains "..\n" text
                )
                [ (usageRefusal $ UsageError ["doctor"] "--profile: give a value", "doctor")
                , (usageRefusal $ UsageError [] "Missing mode", "usage")
                , (profileRefusal "scan" $ ProfilesUnlisted "/p" NoPermission, "scan")
                , (profileRefusal "scan" $ ProfileUnreadable "/p/x.toml" WrongKind, "scan")
                , (profileRefusal "scan" $ ProfileInvalid "/p/x.toml" ["origin: nope", "typo"], "scan")
                , (profileRefusal "doctor" $ ProfileNotFound (ProfileName "x") "/p", "doctor")
                ,
                    ( checkoutRefusal "scan" "/cwd" $
                        GitExited ReadRoot code128 "fatal: not a git repository"
                    , "scan"
                    )
                , (scanRefusal $ ScanGitFailed $ GitOutputUnexpected ReadCommits "nope", "scan")
                , (scanRefusal $ ScanFileUnreadable $ FileFailure "/r/a" NoPermission, "scan")
                , (tokenRefusal "watch" GhNotInstalled, "watch")
                , (tokenRefusal "watch" $ GhNoToken 1, "watch")
                , (tokenRefusal "watch" $ GhNotStarted "why", "watch")
                ]
        ]
  where
    code128 = either (error . T.unpack) id $ mkNonZeroExit 128
    doctorNext = Just $ NextCommand "agent-session-tools doctor"


-- | A report with every result kind.
mixed :: DoctorReport
mixed =
    DoctorReport
        [ DoctorLine ProfileMatchesOrigin Local (Milliseconds 6) Ok (Just "profile example")
        , DoctorLine GhLoggedIn AtGitHub (Milliseconds 0) (Skip GhMissing) Nothing
        , DoctorLine
            TokenReadable
            Local
            (Milliseconds 12)
            (Broken $ DoctorFailure NotLoggedIn $ NextCommand "gh auth login --hostname github.com")
            Nothing
        , DoctorLine StateDirWritable Local (Milliseconds 0) (Skip NoProfileForOrigin) Nothing
        , DoctorLine GitPresent Local (Milliseconds 1200) Ok (Just "git version 2.49.0")
        , DoctorLine GhPresent Local (Milliseconds 3) Ok (Just "gh version 2.74.2")
        ]


-- | The commit the hits name.
aSha :: Sha
aSha = fullSha "a"


-- | A scan report with a hit of each kind.
hits :: ScanReport
hits =
    ScanReport
        { filesScanned = 3
        , binariesSkipped = 1
        , commitsScanned = 2
        , hits =
            [ PrivateTermHit (InFile $ InFileData "src/a.hs" 12) (term "secret-host")
            , PrivateTermHit (InCommit $ InCommitData aSha 3) (term "Private/")
            ]
        }


-- | A term from its spelling.
term :: Text -> Term
term = either (error . T.unpack) id . mkTerm
