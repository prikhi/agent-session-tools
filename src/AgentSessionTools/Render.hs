{- | The text of every report and every refusal: the per-command renderers
composed, text only, ASCII only. A report's first line is the verdict;
the lines after it are one item each, in aligned columns. The JSON form
of a report is the typed report itself through aeson, so nothing parses
the text. A refusal or an error is one line for stderr, in the one form
every command uses, with the next command on its own line when there is
one.
-}
module AgentSessionTools.Render
    ( -- * Reports
      renderDoctor
    , renderScan
    , encodeReport

      -- * Refusals and errors
    , Refusal (..)
    , renderRefusal
    , usageRefusal
    , profileRefusal
    , checkoutRefusal
    , scanRefusal
    , tokenRefusal
    ) where

import Data.Aeson (ToJSON, encode)
import Data.Maybe (fromMaybe)
import Data.Text (Text)

import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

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
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Git (GitFailure, describeGitFailure)
import AgentSessionTools.GitHub.Types (NextCommand (..), Sha (..))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Profile (ProfileError (..), ProfileName (..))
import AgentSessionTools.Scan
    ( HitSite (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanReport (..)
    )
import AgentSessionTools.Token (TokenError, describeTokenError)


-- | The verdict, then one line per check: the mark, the check, where it
-- ran, what it cost, and what it found or why it did not run.
renderDoctor :: DoctorReport -> Text
renderDoctor report = T.unlines $ verdict : map checkLine report.lines
  where
    verdict
        | brokenCount > 0 =
            "FAIL: " <> count brokenCount "check" <> " broken, " <> count okCount "check" <> " passed" <> skips
        | otherwise = "OK: " <> count okCount "check" <> " passed" <> skips
    skips = if skipCount > 0 then ", " <> count skipCount "check" <> " skipped" else ""
    brokenCount = length [() | l <- report.lines, Broken _ <- [l.result]]
    skipCount = length [() | l <- report.lines, Skip _ <- [l.result]]
    okCount = length [() | l <- report.lines, Ok <- [l.result]]
    checkLine l =
        T.justifyLeft 6 ' ' (mark l.result)
            <> T.justifyLeft 24 ' ' (checkWords l.check)
            <> T.justifyLeft 8 ' ' (ranWord l.ran)
            <> T.justifyRight 6 ' ' (T.pack $ show l.spent.unMilliseconds)
            <> " ms  "
            <> detail l
    mark = \case
        Ok -> "OK"
        Skip _ -> "SKIP"
        Broken _ -> "FAIL"
    detail l = case l.result of
        Ok -> fromMaybe "" l.note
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
    GitMissing -> "git is missing"
    NotInCheckout -> "not in a git checkout with an origin"


-- | Why a check is broken, as words.
reasonWords :: DoctorFailureReason -> Text
reasonWords = \case
    OriginMatchesNoProfile url -> "no profile matches origin " <> url
    NotLoggedIn -> "gh is not logged in"
    TokenUnreadable -> "gh printed no token"
    StateDirNotWritable dir -> "not writable: " <> T.pack dir
    ProgramMissing program -> program <> " is not installed or not on the PATH"


-- | The verdict, then one line per hit: where, and the term.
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
    skipped
        | report.binariesSkipped > 0 = " (" <> count report.binariesSkipped "binary file" <> " skipped)"
        | otherwise = ""
    hitLine hit =
        T.justifyLeft 8 ' ' (kind hit.site) <> T.justifyLeft width ' ' (site hit.site) <> "  " <> renderTerm hit.term
    width = maximum $ 1 : map (T.length . site . (.site)) report.hits
    kind = \case
        InFile _ -> "file"
        InCommit _ -> "commit"
    site = \case
        InFile d -> T.pack d.file <> ":" <> T.pack (show d.lineNumber)
        InCommit d -> d.commit.unSha <> ":" <> T.pack (show d.lineNumber)


-- | A count with its noun: @1 file@, @2 files@.
count :: Int -> Text -> Text
count n noun = T.pack (show n) <> " " <> noun <> (if n == 1 then "" else "s")


-- | The typed report as JSON, one line.
encodeReport :: (ToJSON a) => a -> Text
encodeReport report = TE.decodeUtf8 (LBS.toStrict $ encode report) <> "\n"


-- | A refusal or an error, as the one stderr line says it: what was
-- found, where, why, and the next command when there is one.
data Refusal = Refusal
    { command :: Text
    -- ^ The command's words, as typed.
    , what :: Text
    -- ^ What was found.
    , site :: Text
    -- ^ Where: a path, a flag, a program.
    , why :: Text
    -- ^ Why it stops the command, without a final full stop.
    , next :: Maybe NextCommand
    }
    deriving stock (Eq, Show)


-- | @agent-session-tools: <command>: <what> (<where>); <why>.@, then
-- @next: <command>@ on its own line when one exists; every line ends
-- with a newline.
renderRefusal :: Refusal -> Text
renderRefusal refusal =
    T.unlines $
        ( "agent-session-tools: "
            <> refusal.command
            <> ": "
            <> refusal.what
            <> " ("
            <> refusal.site
            <> "); "
            <> T.dropWhileEnd (== '.') refusal.why
            <> "."
        )
            : ["next: " <> next.unNextCommand | Just next <- [refusal.next]]


-- | A usage error: the parser's message, at the command line.
usageRefusal :: UsageError -> Refusal
usageRefusal usage =
    Refusal
        { command = T.unwords $ map T.pack $ if null usage.commandWords then ["usage"] else usage.commandWords
        , what = T.pack usage.problem
        , site = "the command line"
        , why = "nothing ran; --help lists the commands and flags"
        , next = Nothing
        }


-- | A profile could not be used.
profileRefusal :: Text -> ProfileError -> Refusal
profileRefusal command = \case
    ProfilesUnlisted dir problem ->
        refusal "the profiles folder could not be listed" (T.pack dir) (describeFileProblem problem)
    ProfileUnreadable file problem -> refusal "a profile could not be read" (T.pack file) (describeFileProblem problem)
    ProfileInvalid file problems -> refusal "a profile does not parse" (T.pack file) (T.intercalate "; " problems)
    ProfileNotFound name dir ->
        refusal
            ("no profile named " <> name.unProfileName)
            (T.pack dir)
            "name a .toml file in the folder, without the extension"
  where
    refusal what site why = Refusal {command, what, site, why, next = Nothing}


-- | The checkout could not be read.
checkoutRefusal :: Text -> FilePath -> GitFailure -> Refusal
checkoutRefusal command cwd failure =
    Refusal
        { command
        , what = "the checkout could not be read"
        , site = T.pack cwd
        , why = describeGitFailure failure
        , next = Just $ NextCommand "agent-session-tools doctor"
        }


-- | The scan could not read.
scanRefusal :: ScanError -> Refusal
scanRefusal = \case
    ScanGitFailed failure ->
        Refusal
            { command = "scan"
            , what = "git could not answer"
            , site = "the checkout"
            , why = describeGitFailure failure
            , next = Just $ NextCommand "agent-session-tools doctor"
            }
    ScanFileUnreadable failure ->
        Refusal
            { command = "scan"
            , what = "a tracked file could not be read"
            , site = T.pack failure.path
            , why = describeFileProblem failure.problem
            , next = Nothing
            }


-- | No token for a command that needs one.
tokenRefusal :: Text -> TokenError -> Refusal
tokenRefusal command failure =
    Refusal
        { command
        , what = "no token"
        , site = "gh"
        , why = describeTokenError failure
        , next = Just $ NextCommand "agent-session-tools doctor"
        }
