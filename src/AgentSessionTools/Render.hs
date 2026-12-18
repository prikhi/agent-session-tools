{- | The text of every report and every stop line: the per-command
renderers composed, text only. The tool's own words are ASCII; a line it
echoes but did not write (a log's tail, a process's argv, the path and
the echoed words in a stop line) keeps its characters, a control that
would break the line shown as @?@; a carriage return ending a line of a
body is dropped instead ("AgentSessionTools.Threads.Render"). A report's
first line is the verdict; the lines after it are one item each, in
aligned columns, or, for a report whose items carry a body, one block per
item: a heading line, then the body's lines indented. The JSON form of a
report is the typed report itself through aeson's generic encoding
(the goldens pin it), which keeps every echoed text exact, so nothing
parses the text. A stop line is the one stderr line a command prints
when it refuses or errors, in the one form every command uses, with the
next command on its own line when there is one.
-}
module AgentSessionTools.Render
    ( -- * Reports
      renderDoctor
    , renderScan
    , renderLaunched
    , renderWaited
    , renderGateStatus
    , renderGateLog
    , renderForgotten
    , renderPs
    , renderThreads
    , encodeReport

      -- * Stop lines
    , Stop (..)
    , renderStop
    , usageStop
    , profileStop
    , checkoutStop
    , scanStop
    , psStop
    , threadsStop
    , tokenStop
    , gateErrorStop
    , supervisorErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    ) where

import Data.Aeson (ToJSON, encode)
import Data.Text (Text)

import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Cli.Types (CommandLineError (..))
import AgentSessionTools.Doctor.Render (renderDoctor)
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Gate.Failure
    ( GateError (..)
    , GateErrorKind (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , LaunchRefusal (..)
    , LogUnreadableData (..)
    , NamedGateRefusal (..)
    , RecordNotWrittenData (..)
    , SupervisorError (..)
    , gateForgetNext
    , gateStatusNext
    , gateWaitNext
    , psNext
    )
import AgentSessionTools.Gate.Render (renderForgotten, renderGateLog, renderGateStatus, renderLaunched, renderWaited)
import AgentSessionTools.Gate.Types (GateName (unGateName), NamedGate (..), ProcessStanding (..))
import AgentSessionTools.Git (GitFailure, describeGitFailure)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), describeApiFailure)
import AgentSessionTools.GitHub.Types (NextCommand (..), Seconds (..), Sha (..))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Process (Pid (..), ProcessIdentity (..), describeProcessFailure, ownProcStatPath)
import AgentSessionTools.Profile
    ( OriginHasNoProfileData (..)
    , ProfileError (..)
    , ProfileInvalidData (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileTableAbsentData (..)
    , ProfileUnreadableData (..)
    , ProfilesUnlistedData (..)
    , describeProfileError
    )
import AgentSessionTools.Ps (PsError (..))
import AgentSessionTools.Ps.Render (renderPs)
import AgentSessionTools.Scan
    ( HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanReport (..)
    )
import AgentSessionTools.State (StateFailure (..), StateProblem (..), describeStateProblem)
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Threads (ThreadsError (..))
import AgentSessionTools.Threads.Render (renderThreads)
import AgentSessionTools.Token (TokenError, describeTokenError)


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
-- with a newline. The what, the where and the why are folded as an
-- echoed line is (a path, a name as typed or git's own line reaches
-- them; a control that would break the line shown as @?@); the next
-- command is exact, since it runs as is. From a stop for @scan@ reading
-- @git exited 128@ at @the checkout@ with doctor as the next command the
-- text is @agent-session-tools: scan: git could not answer (the
-- checkout); git exited 128.@, then @next: agent-session-tools doctor@;
-- from a where of @a\\rb@ the line reads @(a?b)@.
renderStop :: Stop -> Text
renderStop stop =
    T.unlines $
        ( "agent-session-tools: "
            <> stop.command
            <> ": "
            <> plainText stop.what
            <> " ("
            <> plainText stop.site
            <> "); "
            <> plainText (T.dropWhileEnd (== '.') stop.why)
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


-- | A profile could not be used; for no profile naming the origin and
-- for a missing table, the why is the error's own line.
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
    OriginHasNoProfile none ->
        Stop
            { command
            , what = "no profile names the origin " <> none.origin
            , site = T.pack none.directory
            , why = describeProfileError $ OriginHasNoProfile none
            , next = Just $ NextCommand "agent-session-tools doctor"
            }
    ProfileTableAbsent absent ->
        stop ("no [" <> absent.table <> "] table") (T.pack absent.file) $
            describeProfileError $
                ProfileTableAbsent absent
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


-- | The process listing could not read a table, or its own line of the
-- process table: the file is the site.
psStop :: PsError -> Stop
psStop = \case
    ProcessTableUnlisted failure ->
        stop "the process table could not be listed" failure.path (describeFileProblem failure.problem)
    SocketTableUnread failure ->
        stop "a socket table could not be read" failure.path (describeFileProblem failure.problem)
    OwnPidUnread failure ->
        stop "the own process-table line could not be read" failure.path (describeFileProblem failure.problem)
    OwnPidUnparsed why -> stop "the own process-table line does not parse" ownProcStatPath why
  where
    stop what path why = Stop {command = "ps", what, site = T.pack path, why, next = Nothing}


-- | The conversation could not be read: GitHub is the site, the failure's
-- own line the why; @doctor@ is the next command, under the profile the
-- run named, when GitHub refused the token or the account, since doctor
-- is what reads them; no other failure has a next command.
threadsStop :: Maybe ProfileName -> ThreadsError -> Stop
threadsStop profile failure =
    Stop
        { command = "threads"
        , what = "the conversation could not be read"
        , site = "GitHub"
        , why = describeApiFailure failure.unConversationUnread
        , next = case failure.unConversationUnread of
            Challenged -> Just $ doctorNext profile
            NotFound _ -> Nothing
            RateLimited _ -> Nothing
            ServerError _ -> Nothing
            NoReply _ -> Nothing
            Undecodable _ -> Nothing
            UnexpectedStatus _ -> Nothing
            PagingBroken _ -> Nothing
            GraphQLErrors _ -> Nothing
        }


-- | @agent-session-tools doctor@, under the profile when the run named
-- one, so doctor reads the profile the run did; the name in single
-- quotes through 'quoted', so a name with a space runs as is. From the
-- profile @example@ it is @agent-session-tools --profile 'example'
-- doctor@.
doctorNext :: Maybe ProfileName -> NextCommand
doctorNext profile = NextCommand $ T.unwords $ ["agent-session-tools"] <> profileWords <> ["doctor"]
  where
    profileWords = maybe [] (\name -> ["--profile", quoted $ T.unpack name.unProfileName]) profile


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


-- | A gate command could not read, remove or get a file: the file is
-- the site, the kind says what and why. A record that does not decode,
-- or is of a version this tool does not read, names @rm -f@ on it as
-- the next command (the tool never removes what it cannot read; the
-- agent clears it knowingly); a log that could not be read, or is
-- another launch's, names @gate forget@ on its gate; a file still there
-- after its removal names @rm -f@ on it; a supervisor that wrote no
-- record carries its standing, the wait, and the log's last lines joined
-- by @ | @, and when it still runs names @ps@ as the next command.
gateErrorStop :: Text -> Maybe ProfileName -> GateError -> Stop
gateErrorStop command profile failure = case failure.why of
    RecordUnreadable problem -> stop "the record could not be used" (describeStateProblem problem) (clearNext problem)
    LogUnreadable unreadable ->
        stop "the log could not be read" (describeFileProblem unreadable.problem) $
            Just $
                gateForgetNext profile unreadable.name
    LogNotThisLaunch name ->
        stop
            "the log is not this launch's"
            "its header names another supervisor than the record does, or is missing; the log was replaced or truncated"
            (Just $ gateForgetNext profile name)
    GatesUnlisted problem -> stop "the gates directory could not be listed" (describeFileProblem problem) Nothing
    NotRemoved -> stop "the file is still there after its removal" "remove it by hand" (Just removeNext)
    SupervisorNotStarted problem -> stop "the supervisor could not be started" (describeProcessFailure problem) Nothing
    RecordNotWritten missing -> stop "the supervisor wrote no record" (notWritten missing) (notWrittenNext missing)
  where
    stop what why next = Stop {command, what, site = T.pack failure.file, why, next}
    -- rm -f: the last flag wins under GNU rm, so the line holds under an
    -- rm -i alias, where a non-TTY call would fail silently.
    removeNext = NextCommand $ "rm -f " <> quoted failure.file
    -- A record whose content the tool cannot use is cleared by hand; one
    -- the disk refused to read or write is not the content's fault.
    clearNext = \case
        StateUndecodable _ -> Just removeNext
        StateUnknownVersion _ -> Just removeNext
        StateUnreadable _ -> Nothing
        StateUnwritable _ -> Nothing
    notWritten missing = standingWords missing <> tailWords missing.logTail
    standingWords missing = case missing.standing of
        Gone -> "supervisor pid " <> showText missing.supervisor.pid.unPid <> " exited before writing it"
        Live ->
            "supervisor pid "
                <> showText missing.supervisor.pid.unPid
                <> " is still running after "
                <> showText missing.waited.unSeconds
                <> " s without writing it, and a second launch is refused while it lives"
    notWrittenNext missing = case missing.standing of
        Gone -> Nothing
        Live -> Just psNext
    tailWords = \case
        [] -> "; the log is empty"
        lines' -> "; the log ends: " <> T.intercalate " | " lines'


-- | The supervisor could not run the command to its end; its stderr is
-- the gate's log, so the line lands there for @launch@ and @wait@ to
-- show.
supervisorErrorStop :: SupervisorError -> Stop
supervisorErrorStop = \case
    OwnLineUnread failure ->
        stop "the supervisor's own process-table line could not be read" (T.pack failure.path) $
            describeFileProblem failure.problem
    OwnLineUnparsed why -> stop "the supervisor's own process-table line does not parse" (T.pack ownProcStatPath) why
    TreeStateUnread failure -> stop "the tree state could not be read" "the checkout" (describeGitFailure failure)
    LogUnappendable failure ->
        stop "the log could not be appended to" (T.pack failure.path) (describeFileProblem failure.problem)
    CommandNotStarted failure -> stop "the command could not be started" "the command" (describeProcessFailure failure)
    RecordUnwritable failure ->
        stop "the record could not be written" (T.pack failure.path) (describeStateProblem failure.problem)
  where
    stop what site why = Stop {command = "gate run", what, site, why, next = Nothing}


-- | A launch refused: the gate is still running, with the wait as the
-- next command; or its supervisor is still starting it, with @ps@ as
-- the next command, since no record exists yet for the wait to read.
launchRefusalStop :: Maybe ProfileName -> LaunchRefusal -> Stop
launchRefusalStop profile = \case
    GateStillRunning running ->
        Stop
            { command = "gate launch"
            , what = "gate " <> running.name.unGateName <> " is still running"
            , site = "supervisor pid " <> showText running.supervisor.pid.unPid
            , why = "one running gate per name; wait for it, or launch under another name"
            , next = Just $ gateWaitNext profile running.name
            }
    GateStillStarting starting ->
        Stop
            { command = "gate launch"
            , what = "gate " <> starting.name.unGateName <> " is still starting"
            , site = "supervisor pid " <> showText starting.supervisor.unPid
            , why = "it has not written its record yet, and a second launch is refused while it lives"
            , next = Just psNext
            }


-- | A command given @NAME@ refused: no gate of the name, with the listing
-- as the next command; @forget@ on a running gate, with the wait as the
-- next command; or @forget@ on a starting gate (a log whose header names
-- a live supervisor, and no record yet), with @ps@ as the next command,
-- since there is no record for the wait to read.
namedGateRefusalStop :: Text -> Maybe ProfileName -> NamedGateRefusal -> Stop
namedGateRefusalStop command profile = \case
    NoSuchGate gate ->
        Stop
            { command
            , what = "no gate named " <> gate.name.unGateName
            , site = T.pack gate.recordFile
            , why = "nothing was launched under that name here, or it was forgotten"
            , next = Just $ gateStatusNext profile
            }
    StillRunning running ->
        Stop
            { command
            , what = "gate " <> running.name.unGateName <> " is still running"
            , site = "supervisor pid " <> showText running.supervisor.pid.unPid
            , why = "a running gate is not forgotten; wait for it"
            , next = Just $ gateWaitNext profile running.name
            }
    StillStarting starting ->
        Stop
            { command
            , what = "gate " <> starting.name.unGateName <> " is still starting"
            , site = "supervisor pid " <> showText starting.supervisor.unPid
            , why = "it has not written its record yet, and a starting gate is not forgotten while its supervisor lives"
            , next = Just psNext
            }


-- | A path or a name in single quotes, so a space in it survives a
-- shell; a single quote inside it is written @'\\''@ (the quote closed,
-- escaped, and opened again), which sh reads as the one character. From
-- @/a'b c@ it is @'/a'\\''b c'@.
quoted :: FilePath -> Text
quoted path = "'" <> T.replace "'" "'\\''" (T.pack path) <> "'"
