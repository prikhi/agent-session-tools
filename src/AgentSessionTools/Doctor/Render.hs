{- | The text of the @doctor@ report: the verdict with the counts, then
one aligned line per check: the mark, the check, where it ran, what it
cost, and what it found or why it did not run. The tool's own words are
ASCII. A note and a reason are echoed text, folded through 'plainText'.
A next command keeps every character, a control character in its dir
included, since it runs as it is and a folded one would run on another
path. The first line is the verdict.
-}
module AgentSessionTools.Doctor.Render
    ( renderDoctor
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)

import Data.Text qualified as T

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
import AgentSessionTools.Git (describeGitFailure)
import AgentSessionTools.GitHub.Types (NextCommand (..), NonZeroExit (unNonZeroExit))
import AgentSessionTools.Process (ProgramNotStartedData (..))
import AgentSessionTools.Text (count, plainText, showText)


-- | The verdict, then one line per check: the mark, the check, where it
-- ran, what it cost, and what it found or why it did not run. A note and
-- a reason carry echoed text (a dir, an origin, a program's line), so
-- each is folded through 'plainText'. A next command is printed as it
-- is, a control character in its dir included: it runs as it is, and a
-- folded @mkdir -p@ would make a dir named with a literal @?@. The
-- @--json@ form keeps all three exact. From a report with one passing
-- line the text is @OK: 1 check passed@, then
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
        Ok -> plainText $ fromMaybe "" entry.note
        Skip reason -> "skipped: " <> skipWords reason
        Broken failure ->
            plainText (reasonWords failure.reason) <> "; next: " <> failure.next.unNextCommand


-- | A check as words.
checkWords :: DoctorCheck -> Text
checkWords = \case
    ProfileMatchesOrigin -> "profile matches origin"
    GhLoggedIn -> "gh logged in"
    TokenReadable -> "token readable"
    StateDirWritable -> "state dir writable"
    GitPresent -> "git present"
    GhPresent -> "gh present"
    GateLogDirWritable -> "gate log dir writable"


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
    NoGateTable -> "the profile has no [gate] table"


-- | Why a check is broken, as words.
reasonWords :: DoctorFailureReason -> Text
reasonWords = \case
    OriginMatchesNoProfile url -> "no profile matches origin " <> url
    OriginUnreadable failure -> "the origin could not be read: " <> describeGitFailure failure
    NotLoggedIn -> "gh is not logged in"
    TokenUnreadable -> "gh printed no token"
    DirNotWritable directory -> "not writable: " <> T.pack directory
    ProgramMissing program -> program <> " is not installed or not on the PATH"
    ProgramExited exited ->
        exited.program <> " --version exited " <> showText exited.code.unNonZeroExit <> stderrLine exited.line
    ProgramNotStartable notStarted -> T.pack notStarted.program <> " could not be started: " <> notStarted.why
  where
    -- The first stderr line follows a colon; a program that wrote none
    -- gets no colon.
    stderrLine written = if T.null written then "" else ": " <> written
