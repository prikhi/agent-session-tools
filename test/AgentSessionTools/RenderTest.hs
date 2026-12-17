{- | The renderers: the first line is the verdict, every line is ASCII,
the columns align, every skip reason and failure reason renders through
the doctor renderer, and a stop line has the one form every command
uses, with its next command on its own line.
-}
module AgentSessionTools.RenderTest
    ( tests
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.List qualified as List
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.Build (fullSha)
import AgentSessionTools.Cli.Types (CommandLineError (..))
import AgentSessionTools.Doctor
    ( DoctorCheck (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , DoctorLine (..)
    , DoctorReport (..)
    , ProgramExitedData (..)
    , Ran (..)
    , Result (..)
    , SkipReason (..)
    , Spent (..)
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Git (GitExitedData (..), GitFailure (..), GitOutputUnexpectedData (..), GitRead (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), Sha (..), parseNonZeroExit)
import AgentSessionTools.Private (Term, parseTerm)
import AgentSessionTools.Process (ProgramNotStartedData (..))
import AgentSessionTools.Profile
    ( ProfileError (..)
    , ProfileInvalidData (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileUnreadableData (..)
    , ProfilesUnlistedData (..)
    )
import AgentSessionTools.Render
    ( Stop (..)
    , checkoutStop
    , encodeReport
    , profileStop
    , renderDoctor
    , renderScan
    , renderStop
    , scanStop
    , tokenStop
    , usageStop
    )
import AgentSessionTools.Scan
    ( HitSite (..)
    , InAddedLineData (..)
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
                length (List.nub $ map (T.length . fst . T.breakOn " ms  ") (drop 1 lines')) @?= 1
                assertContains "profile matches origin" text
                assertContains "github" text
                assertContains "gh is not logged in; next: gh auth login --hostname github.com" text
                assertContains "skipped: no profile for this origin" text
                assertContains "git version 2.49.0" text
                T.takeWhile (/= '\n') (renderDoctor DoctorReport {lines = take 1 mixed.lines}) @?= "OK: 1 check passed"
        , testCase "doctor: every skip reason and every failure reason renders as its own words, in ASCII" $ do
            let skipLine reason = DoctorLine StateDirWritable Local (Milliseconds 0) (Skip reason) Nothing
                brokenLine reason = DoctorLine StateDirWritable Local (Milliseconds 0) (Broken $ DoctorFailure reason next) Nothing
                next = NextCommand "agent-session-tools doctor"
                text = renderDoctor $ DoctorReport $ map skipLine [minBound .. maxBound] <> map brokenLine everyReason
            assertPlainAscii text
            mapM_
                (`assertContains` text)
                [ "no profile for this origin"
                , "gh is missing"
                , "gh could not start"
                , "git is missing"
                , "the profile line is broken"
                , "no profile matches origin git@github.com:example-org/example-repo.git"
                , "the origin could not be read: git exited 128 finding the checkout root: fatal: not a repository"
                , "gh is not logged in"
                , "gh printed no token"
                , "gh could not be started: a fault"
                , "not writable: /state/x"
                , "git is not installed or not on the PATH"
                , "gh --version exited 3: boom"
                ]
        , testCase "scan: the verdict first, then one line per hit: its kind, its site and the term as configured" $ do
            let text = renderScan hits
            assertPlainAscii text
            -- The site column is as wide as the widest site, the added line's.
            let column site = T.justifyLeft (T.length $ aSha.unSha <> ":src/b.hs:7") ' ' site <> "  "
            T.lines text
                @?= [ "FAIL: 3 private term hits in 3 files and 2 commits (1 binary file skipped)"
                    , "file    " <> column "src/a.hs:12" <> "secret-host"
                    , "commit  " <> column (aSha.unSha <> ":3") <> "Private/"
                    , "added   " <> column (aSha.unSha <> ":src/b.hs:7") <> "secret-host"
                    ]
            T.takeWhile (/= '\n') (renderScan hits {hits = [], binariesSkipped = 0})
                @?= "OK: no private term in 3 files and 2 commits"
        , testCase "a report's JSON form is one line ending in a newline" $ do
            let text = encodeReport hits
            T.count "\n" text @?= 1
            T.last text @?= '\n'
            assertContains "\"filesScanned\":3" text
        , testCase "a stop line is one line in the one form, then the next command on its own line when there is one" $ do
            renderStop (Stop "scan" "git could not answer" "the checkout" "git exited 128" doctorNext)
                @?= "agent-session-tools: scan: git could not answer (the checkout); git exited 128.\n"
                    <> "next: agent-session-tools doctor\n"
            renderStop (Stop "doctor" "no profile named x" "/p" "name a file." Nothing)
                @?= "agent-session-tools: doctor: no profile named x (/p); name a file.\n"
        , testCase "every stop builder's line is ASCII, in the form, and names the command" $
            mapM_
                ( \(stop, command) -> do
                    let text = renderStop stop
                    assertPlainAscii text
                    assertContains ("agent-session-tools: " <> command <> ": ") text
                    assertContains "); " text
                    assertNotContains "..\n" text
                )
                [ (usageStop $ CommandLineError ["doctor"] "--profile: give a value", "doctor")
                , (usageStop $ CommandLineError [] "Missing mode", "usage")
                , (profileStop "scan" $ ProfilesUnlisted ProfilesUnlistedData {directory = "/p", problem = NoPermission}, "scan")
                , (profileStop "scan" $ ProfileUnreadable ProfileUnreadableData {file = "/p/x.toml", problem = WrongKind}, "scan")
                ,
                    ( profileStop "scan" $
                        ProfileInvalid ProfileInvalidData {file = "/p/x.toml", problems = NE.fromList ["origin: nope", "typo"]}
                    , "scan"
                    )
                , (profileStop "doctor" $ ProfileNotFound ProfileNotFoundData {name = ProfileName "x", directory = "/p"}, "doctor")
                , (checkoutStop "scan" "/cwd" notARepository, "scan")
                , (scanStop $ ScanGitFailed $ GitOutputUnexpected GitOutputUnexpectedData {read = ReadCommits, why = "nope"}, "scan")
                , (scanStop $ ScanFileUnreadable $ FileFailure "/r/a" NoPermission, "scan")
                , (tokenStop "watch" GhNotInstalled, "watch")
                , (tokenStop "watch" $ GhNoToken 1, "watch")
                , (tokenStop "watch" $ GhNotStarted "why", "watch")
                ]
        ]
  where
    doctorNext = Just $ NextCommand "agent-session-tools doctor"
    notARepository = GitExited GitExitedData {read = ReadRoot, code = code128, line = "fatal: not a repository"}
    code128 = fromMaybe (error "nonzero") $ parseNonZeroExit 128
    code3 = fromMaybe (error "nonzero") $ parseNonZeroExit 3
    everyReason =
        [ OriginMatchesNoProfile "git@github.com:example-org/example-repo.git"
        , OriginUnreadable notARepository
        , NotLoggedIn
        , TokenUnreadable
        , StateDirNotWritable "/state/x"
        , ProgramMissing "git"
        , ProgramExited ProgramExitedData {program = "gh", code = code3, line = "boom"}
        , ProgramNotStartable ProgramNotStartedData {program = "gh", why = "a fault"}
        ]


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
        , symlinksSkipped = 0
        , submodulesSkipped = 0
        , commitsScanned = 2
        , hits =
            [ PrivateTermHit (InFile $ InFileData "src/a.hs" 12) (term "secret-host")
            , PrivateTermHit (InCommit $ InCommitData aSha 3) (term "Private/")
            , PrivateTermHit (InAddedLine $ InAddedLineData aSha "src/b.hs" 7) (term "secret-host")
            ]
        }


-- | A term from its spelling.
term :: Text -> Term
term = either (error . T.unpack) id . parseTerm
