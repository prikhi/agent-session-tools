{- | The text of every report and every stop line: the per-command
renderers composed, text only, ASCII only. A report's first line is the
verdict; the lines after it are one item each, in aligned columns. The
JSON form of a report is the typed report itself through aeson, so
nothing parses the text. A stop line is the one stderr line a command
prints when it refuses or errors, in the one form every command uses,
with the next command on its own line when there is one.
-}
module AgentSessionTools.Render
    ( -- * Reports
      renderDoctor
    , renderScan
    , encodeReport

      -- * Stop lines
    , Stop (..)
    , renderStop
    , usageStop
    , profileStop
    , checkoutStop
    , scanStop
    , tokenStop
    ) where

import Data.Aeson (ToJSON, encode)
import Data.Maybe (fromMaybe)
import Data.Text (Text)

import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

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
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Git (GitFailure, describeGitFailure)
import AgentSessionTools.GitHub.Types (NextCommand (..), NonZeroExit (unNonZeroExit), Sha (..))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Process (ProgramNotStartedData (..))
import AgentSessionTools.Profile
    ( ProfileError (..)
    , ProfileInvalidData (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileUnreadableData (..)
    , ProfilesUnlistedData (..)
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
import AgentSessionTools.Text (showText)
import AgentSessionTools.Token (TokenError, describeTokenError)


-- | The verdict, then one line per check: the mark, the check, where it
-- ran, what it cost, and what it found or why it did not run. From a
-- report with one passing line the text is @OK: 1 check passed@, then
-- @OK    profile matches origin  local        6 ms  profile example@.
renderDoctor :: DoctorReport -> Text
renderDoctor report = T.unlines $ verdict : map checkLine report.lines
  where
    verdict
        | brokenCount > 0 =
            "FAIL: " <> count brokenCount "check" <> " broken, " <> count okCount "check" <> " passed" <> skips
        | otherwise = "OK: " <> count okCount "check" <> " passed" <> skips
    skips = if skipCount > 0 then ", " <> count skipCount "check" <> " skipped" else ""
    brokenCount = length $ filter (isBroken . (.result)) report.lines
    skipCount = length $ filter (isSkip . (.result)) report.lines
    okCount = length $ filter ((== Ok) . (.result)) report.lines
    isBroken = \case
        Broken _ -> True
        Ok -> False
        Skip _ -> False
    isSkip = \case
        Skip _ -> True
        Ok -> False
        Broken _ -> False
    checkLine entry =
        T.justifyLeft 6 ' ' (mark entry.result)
            <> T.justifyLeft 24 ' ' (checkWords entry.check)
            <> T.justifyLeft 8 ' ' (ranWord entry.ran)
            <> T.justifyRight 6 ' ' (showText entry.spent.unMilliseconds)
            <> " ms  "
            <> detail entry
    mark = \case
        Ok -> "OK"
        Skip _ -> "SKIP"
        Broken _ -> "FAIL"
    detail entry = case entry.result of
        Ok -> fromMaybe "" entry.note
        Skip reason -> "skipped: " <> skipWords reason
        Broken failure -> reasonWords failure.reason <> "; next: " <> failure.next.unNextCommand


-- | A check as words.
checkWords :: DoctorCheck -> Text
checkWords = \case
    ProfileMatchesOrigin -> "profile matches origin"
    GhLoggedIn -> "gh logged in"
    TokenReadable -> "token readable"
    StateDirWritable -> "state dir writable"
    GitPresent -> "git present"
    GhPresent -> "gh present"


-- | Where a check ran, as a word.
ranWord :: Ran -> Text
ranWord = \case
    Local -> "local"
    AtGitHub -> "github"


-- | Why a check did not run, as words.
skipWords :: SkipReason -> Text
skipWords = \case
    NoProfileForOrigin -> "no profile for this origin"
    GhMissing -> "gh is missing"
    GhCouldNotStart -> "gh could not start"
    GitMissing -> "git is missing"
    ProfileLineBroken -> "the profile line is broken"


-- | Why a check is broken, as words.
reasonWords :: DoctorFailureReason -> Text
reasonWords = \case
    OriginMatchesNoProfile url -> "no profile matches origin " <> url
    OriginUnreadable failure -> "the origin could not be read: " <> describeGitFailure failure
    NotLoggedIn -> "gh is not logged in"
    TokenUnreadable -> "gh printed no token"
    StateDirNotWritable directory -> "not writable: " <> T.pack directory
    ProgramMissing program -> program <> " is not installed or not on the PATH"
    ProgramExited exited ->
        exited.program <> " --version exited " <> showText exited.code.unNonZeroExit <> stderrLine exited.line
    ProgramNotStartable notStarted -> T.pack notStarted.program <> " could not be started: " <> notStarted.why
  where
    -- The first stderr line follows a colon; a program that wrote none
    -- gets no colon.
    stderrLine written = if T.null written then "" else ": " <> written


-- | The verdict, then one line per hit: where, and the term. From a
-- report of one hit in @src/a.hs@ line 12 over three files and two
-- commits the text is @FAIL: 1 private term hit in 3 files and 2
-- commits@, then @file    src/a.hs:12  secret-host@.
renderScan :: ScanReport -> Text
renderScan report = T.unlines $ verdict : map hitLine report.hits
  where
    verdict
        | null report.hits = "OK: no private term in " <> scanned
        | otherwise = "FAIL: " <> count (length report.hits) "private term hit" <> " in " <> scanned
    scanned =
        count report.filesScanned "file"
            <> " and "
            <> count report.commitsScanned "commit"
            <> skipped
    skipped = case skippedCounts of
        [] -> ""
        counts -> " (" <> T.intercalate ", " counts <> " skipped)"
    skippedCounts =
        [ count number noun
        | (number, noun) <-
            [ (report.binariesSkipped, "binary file")
            , (report.symlinksSkipped, "symbolic link")
            , (report.submodulesSkipped, "submodule")
            ]
        , number > 0
        ]
    hitLine hit =
        T.justifyLeft 8 ' ' (kind hit.site) <> T.justifyLeft width ' ' (site hit.site) <> "  " <> renderTerm hit.term
    width = maximum $ 1 : map (T.length . site . (.site)) report.hits
    kind = \case
        InFile _ -> "file"
        InCommit _ -> "commit"
        InAddedLine _ -> "added"
    site = \case
        InFile inFile -> T.pack inFile.file <> ":" <> showText inFile.lineNumber
        InCommit inCommit -> inCommit.commit.unSha <> ":" <> showText inCommit.lineNumber
        InAddedLine inLine -> inLine.commit.unSha <> ":" <> T.pack inLine.file <> ":" <> showText inLine.lineNumber


-- | A count with its noun: @1 file@, @2 files@.
count :: Int -> Text -> Text
count number noun = showText number <> " " <> noun <> (if number == 1 then "" else "s")


-- | The typed report as JSON, one line.
encodeReport :: (ToJSON a) => a -> Text
encodeReport report = TE.decodeUtf8 (LBS.toStrict $ encode report) <> "\n"


-- | A stop line: what a command says on stderr when it refuses or errors.
-- What was found, where, why, and the next command when there is one.
data Stop = Stop
    { command :: Text
    -- ^ The command's words, as typed.
    , what :: Text
    -- ^ What was found.
    , site :: Text
    -- ^ Where: a path, a flag, a program.
    , why :: Text
    -- ^ Why it stops the command, without a final full stop.
    , next :: Maybe NextCommand
    -- ^ What to run next, when something mends it.
    }
    deriving stock (Eq, Show)


-- | @agent-session-tools: <command>: <what> (<where>); <why>.@, then
-- @next: <command>@ on its own line when one exists; every line ends
-- with a newline. From a stop for @scan@ reading @git exited 128@ at
-- @the checkout@ with doctor as the next command the text is
-- @agent-session-tools: scan: git could not answer (the checkout); git
-- exited 128.@, then @next: agent-session-tools doctor@.
renderStop :: Stop -> Text
renderStop stop =
    T.unlines $
        ( "agent-session-tools: "
            <> stop.command
            <> ": "
            <> stop.what
            <> " ("
            <> stop.site
            <> "); "
            <> T.dropWhileEnd (== '.') stop.why
            <> "."
        )
            : maybe [] (\next -> ["next: " <> next.unNextCommand]) stop.next


-- | A command line that does not parse: the parser's message, at the
-- command line.
usageStop :: CommandLineError -> Stop
usageStop usage =
    Stop
        { command = T.unwords $ map T.pack $ if null usage.commandWords then ["usage"] else usage.commandWords
        , what = T.pack usage.problem
        , site = "the command line"
        , why = "nothing ran; --help lists the commands and flags"
        , next = Nothing
        }


-- | A profile could not be used.
profileStop :: Text -> ProfileError -> Stop
profileStop command = \case
    ProfilesUnlisted unlisted ->
        stop "the profiles directory could not be listed" (T.pack unlisted.directory) $
            describeFileProblem unlisted.problem
    ProfileUnreadable unreadable ->
        stop "a profile could not be read" (T.pack unreadable.file) (describeFileProblem unreadable.problem)
    ProfileInvalid invalid ->
        stop "a profile does not parse" (T.pack invalid.file) (T.intercalate "; " $ NE.toList invalid.problems)
    ProfileNotFound notFound ->
        stop
            ("no profile named " <> notFound.name.unProfileName)
            (T.pack notFound.directory)
            "name a .toml file in the directory, without the extension"
  where
    stop what site why = Stop {command, what, site, why, next = Nothing}


-- | The checkout could not be read.
checkoutStop :: Text -> FilePath -> GitFailure -> Stop
checkoutStop command cwd failure =
    Stop
        { command
        , what = "the checkout could not be read"
        , site = T.pack cwd
        , why = describeGitFailure failure
        , next = Just $ NextCommand "agent-session-tools doctor"
        }


-- | The scan could not read.
scanStop :: ScanError -> Stop
scanStop = \case
    ScanGitFailed failure ->
        Stop
            { command = "scan"
            , what = "git could not answer"
            , site = "the checkout"
            , why = describeGitFailure failure
            , next = Just $ NextCommand "agent-session-tools doctor"
            }
    ScanFileUnreadable failure ->
        Stop
            { command = "scan"
            , what = "a tracked file could not be read"
            , site = T.pack failure.path
            , why = describeFileProblem failure.problem
            , next = Nothing
            }


-- | No token for a command that needs one.
tokenStop :: Text -> TokenError -> Stop
tokenStop command failure =
    Stop
        { command
        , what = "no token"
        , site = "gh"
        , why = describeTokenError failure
        , next = Just $ NextCommand "agent-session-tools doctor"
        }
