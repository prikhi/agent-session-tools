{- | The stop lines: the stderr line a command prints for each refusal
and each error ('Stop', rendered once by 'renderStop'; several at once
by 'renderStops'); an error that names several paths prints one line per
path. Here too: the stop builders of the wiring's reads (the command
line, the profile, the checkout, the token), of the local commands
(@scan@, @ps@, the @gate@ commands) and of @threads@ and @watch@, which
read GitHub; two builders for any command, a read or write of GitHub
that failed ('gitHubStop') and a state file that could not be used
('stateStop'); and the next command @doctor@ under the run's profile
('doctorNext'). The @checks@ commands' builders are
"AgentSessionTools.Render.Stop.Checks", the @pr@ commands'
"AgentSessionTools.Render.Stop.Pull" and the @transcript@ commands'
"AgentSessionTools.Render.Stop.Transcript".
-}
module AgentSessionTools.Render.Stop
    ( Stop (..)
    , renderStop
    , renderStops
    , doctorNext
    , usageStop
    , profileStop
    , checkoutStop
    , scanStops
    , psStop
    , threadsStop
    , watchStop
    , tokenStop
    , gateErrorStop
    , supervisorErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    , gitHubStop
    , stateStop
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Cli.Types (CommandLineError (..))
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
import AgentSessionTools.Gate.Types (GateName (unGateName), NamedGate (..), ProcessStanding (..))
import AgentSessionTools.Git (GitFailure, TrackedKind (..), describeGitFailure)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), describeApiFailure)
import AgentSessionTools.GitHub.Types (NextCommand (..), PullNumber (..), Seconds (..))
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
import AgentSessionTools.Scan (AllowPathNotAFile (..), ScanError (..))
import AgentSessionTools.State (StateFailure (..), StateProblem (..), describeStateProblem)
import AgentSessionTools.Text (plainText, quoted, showText)
import AgentSessionTools.Threads (ThreadsError (..))
import AgentSessionTools.Token (TokenError, describeTokenError)
import AgentSessionTools.Watch.Types (ActivityUnreadData (..), WatchError (..))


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


-- | Several stop lines as one text, each rendered by 'renderStop' in
-- order: a command that refuses on several pre-checks prints every
-- refusal, an error that names several paths prints a line per path,
-- and the builder puts the one next command on the last stop, so the
-- next line comes last. From two stops, the second with a next
-- command, the text is the first line, the second line, then @next:
-- ...@.
renderStops :: NonEmpty Stop -> Text
renderStops = T.concat . map renderStop . NE.toList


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


-- | The scan could not run: one line for a read it could not make, one
-- line per path an allow entry names that is not a tracked file the
-- scan reads. An allow entry is a profile's @[[private.allow]]@ table:
-- it allows one private term in the tracked files it names. Such a
-- path is one of three kinds. An untracked path would allow its term in
-- a file added there later; a @./@ prefix or a directory is a path git
-- lists for no file, and a glob is matched as its literal text. At a
-- symbolic link the scan reads no file. At a submodule the scan reads
-- no file either. The scan stops rather than skip the entry, and the
-- why names what git tracks there with the fixes that apply.
scanStops :: ScanError -> NonEmpty Stop
scanStops = \case
    ScanGitFailed failure ->
        pure
            Stop
                { command = "scan"
                , what = "git could not answer"
                , site = "the checkout"
                , why = describeGitFailure failure
                , next = Just $ NextCommand "agent-session-tools doctor"
                }
    ScanFileUnreadable failure ->
        pure
            Stop
                { command = "scan"
                , what = "a tracked file could not be read"
                , site = T.pack failure.path
                , why = describeFileProblem failure.problem
                , next = Nothing
                }
    AllowPathsNotFiles entries -> fmap notAFileStop entries
  where
    notAFileStop notAFile =
        Stop
            { command = "scan"
            , what =
                "the allow entry for the term "
                    <> renderTerm notAFile.term
                    <> " names a path that is not a tracked file the scan reads"
            , site = T.pack notAFile.path
            , -- The cause first; then the case, what git tracks there; then
              -- the fixes that apply. For an untracked path, between them:
              -- what a path must be, and the risk the stop averts.
              why = "the scan reads no file at that path, so nothing was scanned; " <> caseAndFixes notAFile.kind
            , next = Nothing
            }
    caseAndFixes = \case
        Nothing ->
            "git tracks nothing there; a path names one tracked file as git spells it from the checkout root,"
                <> " with no ./, no glob and no directory; the entry would allow its term in a file added at that"
                <> " path later, with no stop to show it; fix the path, drop it from the entry in"
                <> " [[private.allow]] of the profile in use, or add the file to git"
        Just SymbolicLink ->
            "git tracks a symbolic link there, which the scan skips, so the entry allows nothing; name a"
                <> " regular file instead, or drop the path from the entry in [[private.allow]] of the profile"
                <> " in use"
        Just Submodule ->
            "git tracks a submodule there, whose files belong to another checkout, so the entry allows"
                <> " nothing; name a regular file instead, or drop the path from the entry in [[private.allow]]"
                <> " of the profile in use"
        -- A file kind never reaches the stop ('isFile'): the scan reads a
        -- file there, so the line names the tool's fault.
        Just RegularFile -> fileKind
        Just ExecutableFile -> fileKind
    fileKind =
        "yet git tracks a file there, which the scan reads: this stop is the tool's fault, not the entry's"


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


-- | The conversation could not be read: 'gitHubStop' for @threads@,
-- with @doctor@ next when GitHub refused the token or the account.
threadsStop :: Maybe ProfileName -> ThreadsError -> Stop
threadsStop profile failure =
    gitHubStop "threads" "the conversation could not be read" profile failure.unConversationUnread


-- | @watch@ could not read GitHub ('gitHubStop', the read that failed
-- named: the listing of the signed-in user's open pull requests, or the
-- pull request whose activity could not be read; with @doctor@ next when
-- GitHub refused the token or the account) or use a state file
-- ('stateStop', with @rm -f@ next on one that does not decode).
watchStop :: Maybe ProfileName -> WatchError -> Stop
watchStop profile = \case
    OpenPullsUnlisted failure -> gitHubStop "watch" "your open pull requests could not be listed" profile failure
    ActivityUnread unread ->
        gitHubStop
            "watch"
            ("pull request " <> showText unread.number.unPullNumber <> " could not be read")
            profile
            unread.failure
    WatchStateUnusable failure -> stateStop "watch" failure


-- | @agent-session-tools doctor@, under the profile when the run named
-- one, so doctor reads the profile the run did; the name in single
-- quotes through 'quoted', so a name with a space runs as is. From the
-- profile @example@ it is @agent-session-tools --profile 'example'
-- doctor@.
doctorNext :: Maybe ProfileName -> NextCommand
doctorNext profile = NextCommand $ T.unwords $ ["agent-session-tools"] <> profileWords <> ["doctor"]
  where
    profileWords = maybe [] (\name -> ["--profile", quoted name.unProfileName]) profile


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
    removeNext = NextCommand $ "rm -f " <> quoted (T.pack failure.file)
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


-- | A GitHub read or write that failed, for the command: GitHub is the
-- site, the failure's own line the why; @doctor@ under the command's
-- profile is the next command when GitHub refused the token or the
-- account, since doctor is what reads them; no other failure has one.
gitHubStop :: Text -> Text -> Maybe ProfileName -> ApiFailure -> Stop
gitHubStop command what profile failure =
    Stop
        { command
        , what
        , site = "GitHub"
        , why = describeApiFailure failure
        , next = case failure of
            Challenged -> Just $ doctorNext profile
            NotFound _ -> Nothing
            RateLimited _ -> Nothing
            ServerError _ -> Nothing
            NoReply _ -> Nothing
            Undecodable _ -> Nothing
            UnexpectedStatus _ -> Nothing
            DownloadFailed _ -> Nothing
            PagingBroken _ -> Nothing
            GraphQLErrors _ -> Nothing
            Rejected _ -> Nothing
        }


-- | A state file the command could not use: the file is the site, the
-- problem the why; one that does not decode, or is of a version this
-- tool does not read, names @rm -f@ on it as the next command (the tool
-- never removes what it cannot read; the agent clears it knowingly).
stateStop :: Text -> StateFailure -> Stop
stateStop command failure =
    Stop
        { command
        , what = "the state file could not be used"
        , site = T.pack failure.path
        , why = describeStateProblem failure.problem
        , next = case failure.problem of
            StateUndecodable _ -> Just removeNext
            StateUnknownVersion _ -> Just removeNext
            StateUnreadable _ -> Nothing
            StateUnwritable _ -> Nothing
        }
  where
    removeNext = NextCommand $ "rm -f " <> quoted (T.pack failure.path)
