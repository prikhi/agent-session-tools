{- | In-memory interpreters for every effect: a 'World' the test builds,
answered the way GitHub answers (a missing pull request is 'NotFound'
at the path the real interpreter would ask), a local disk, the programs
the fake machine has with their scripted replies, one checkout the fake
git knows, and a clock that never waits. The world lives in a state
effect, so what a program writes it can read back, and every GitHub
call and every program run is logged as a typed 'FakeCall'. A world
with 'blockedBy' set fails every GitHub call with that failure, as a
refused token does.
-}
module AgentSessionTools.Fake
    ( World (..)
    , emptyWorld
    , FakeCheckout (..)
    , fakeCheckout
    , exitedWith
    , FakeCall (..)
    , FakeState
    , runFake
    , runPullsFake
    , runActivityFake
    , runFilesFake
    , runProcessFake
    , runGitFake
    , runClockFake
    , runLogCollect
    ) where

import Data.Bifunctor (bimap)
import Data.ByteString (ByteString)
import Data.List (isPrefixOf)
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime, addUTCTime)
import Effectful (Eff, (:>))
import Effectful.Dispatch.Dynamic (interpret_, reinterpret_)
import Effectful.State.Static.Local (State, get, gets, modify, runState)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Clock (Clock (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files (..))
import AgentSessionTools.Git (BaseRef, Commit (..), Git (..), GitFailure (..), GitRead (..), Standing (..), StatusRow)
import AgentSessionTools.GitHub.Activity (PullActivity (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity (..), WindowCut (..), cutAtWindow)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls (..), pullFilesPath, pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Pull (PullFile, PullRequest (..), PullSummary)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, RepoRef, Sha, graphqlPath, mkNonZeroExit)
import AgentSessionTools.Log (Log (..), LogEvent)
import AgentSessionTools.Process
    ( Argv (..)
    , ChildIdentity (..)
    , Finished (..)
    , Pid (..)
    , Process (..)
    , ProcessFailure (..)
    , ProgramExit (..)
    , StartTicks (..)
    )


-- | What the fake GitHub, the fake disk, the fake programs and the fake
-- git hold.
data World = World
    { pulls :: Map RepoRef [PullRequest]
    , mine :: Map RepoRef [PullSummary]
    -- ^ What the search answers for the signed-in user's open pull
    -- requests.
    , pullFiles :: Map (RepoRef, PullNumber) [PullFile]
    , activity :: Map (RepoRef, PullNumber) PullActivity
    -- ^ What the activity query answers per pull request, held whole: the
    -- fake cuts the comments at the window as the real interpreter does,
    -- and answers the timeline as held, since GitHub applies that window.
    , disk :: Map FilePath ByteString
    -- ^ The local disk's files, by path.
    , links :: Map FilePath FilePath
    -- ^ The local disk's symbolic links, by path, with their targets.
    , writeRefused :: FilePath -> Maybe FileProblem
    -- ^ A path the disk refuses to write, with why.
    , programs :: Map Argv (Either ProcessFailure Finished)
    -- ^ What the machine's programs answer, by argv; an argv not here is
    -- a missing program.
    , checkout :: Maybe FakeCheckout
    -- ^ The one checkout the fake git knows; a folder outside it is no
    -- checkout.
    , blockedBy :: Maybe ApiFailure
    -- ^ Every GitHub call fails so.
    , failOn :: FakeCall -> Maybe ApiFailure
    -- ^ One kind of call failing while the rest answer.
    }


-- | No pull requests, an empty disk, no programs, no checkout.
emptyWorld :: World
emptyWorld =
    World
        { pulls = Map.empty
        , mine = Map.empty
        , pullFiles = Map.empty
        , activity = Map.empty
        , disk = Map.empty
        , links = Map.empty
        , writeRefused = const Nothing
        , programs = Map.empty
        , checkout = Nothing
        , blockedBy = Nothing
        , failOn = const Nothing
        }


-- | What the fake git answers about its one checkout.
data FakeCheckout = FakeCheckout
    { root :: FilePath
    , origin :: Text
    -- ^ The origin URL as the checkout spells it.
    , headSha :: Sha
    , remoteBranches :: Map Branch Sha
    -- ^ The remote-tracking refs @origin/<branch>@ and what they point at.
    , status :: [StatusRow]
    , tracked :: [FilePath]
    , bases :: Map BaseRef Sha
    -- ^ The merge base per base ref; a ref not here does not exist.
    , history :: [Commit]
    -- ^ Every commit @HEAD@ reaches, newest first.
    }


-- | A checkout at the root with the origin and a head, nothing else.
fakeCheckout :: FilePath -> Text -> Sha -> FakeCheckout
fakeCheckout root origin headSha =
    FakeCheckout
        { root
        , origin
        , headSha
        , remoteBranches = Map.empty
        , status = []
        , tracked = []
        , bases = Map.empty
        , history = []
        }


-- | A scripted reply: the program exited with the code and wrote these
-- to stdout and stderr.
exitedWith :: Int -> ByteString -> ByteString -> Either ProcessFailure Finished
exitedWith code stdout stderr =
    Right Finished {exit = either (const ExitedZero) ExitedNonZero $ mkNonZeroExit code, stdout, stderr}


-- | Which GitHub operation or program the code under test asked for, in
-- order.
data FakeCall
    = GotPull PullNumber
    | ListedMyOpenPulls
    | GotFiles PullNumber
    | -- | The activity read, with the window's start.
      GotActivity PullNumber UTCTime
    | -- | A program run to its end.
      RanProgram Argv
    | -- | A program started detached, with its log file.
      StartedDetached Argv FilePath
    deriving stock (Eq, Show)


-- | The state every fake shares: the world and the calls so far (newest
-- first).
type FakeState es = (State World :> es, State [FakeCall] :> es)


-- | Run fakes over a world; returns the result, the world as the program
-- left it, and the calls in order.
runFake :: World -> Eff (State World : State [FakeCall] : es) a -> Eff es (a, World, [FakeCall])
runFake world program = do
    ((a, world'), calls) <- runState [] $ runState world program
    pure (a, world', reverse calls)


-- | Answer from the world.
runPullsFake :: (FakeState es) => Eff (Pulls : es) a -> Eff es a
runPullsFake = interpret_ $ \case
    GetPull repo number -> answer (GotPull number) $ \world ->
        case filter ((== number) . (.number)) (Map.findWithDefault [] repo world.pulls) of
            found : _ -> Right found
            [] -> Left $ NotFound $ pullPath repo number
    ListMyOpenPulls repo -> answer ListedMyOpenPulls $ \world ->
        Right $ Map.findWithDefault [] repo world.mine
    GetFiles repo number -> answer (GotFiles number) $ \world ->
        maybe (Left $ NotFound $ pullFilesPath repo number) Right $ Map.lookup (repo, number) world.pullFiles


-- | Answer from the world: the held activity with its comments cut at the
-- window; a pull request not held is 'NotFound' at the GraphQL path, as
-- GitHub's @NOT_FOUND@ error reads.
runActivityFake :: (FakeState es) => Eff (Activity : es) a -> Eff es a
runActivityFake = interpret_ $ \case
    GetActivity repo number since -> answer (GotActivity number since) $ \world ->
        case Map.lookup (repo, number) world.activity of
            Nothing -> Left $ NotFound graphqlPath
            Just held -> Right held {comments = within $ cutAtWindow since held.comments}
  where
    within = \case
        AllWithin kept -> kept
        ReadShort kept -> kept


-- | The world's local disk.
runFilesFake :: (FakeState es) => Eff (Files : es) a -> Eff es a
runFilesFake = interpret_ $ \case
    ReadBytes path -> do
        world :: World <- get
        pure $ maybe (Left $ FileFailure path Missing) Right $ Map.lookup path world.disk
    WriteBytes path bytes -> do
        world :: World <- get
        case world.writeRefused path of
            Just problem -> pure $ Left $ FileFailure path problem
            Nothing -> do
                modify $ \w -> w {disk = Map.insert path bytes w.disk}
                pure $ Right ()
    PathExists path -> do
        world :: World <- get
        pure $
            Map.member path world.disk
                || Map.member path world.links
                || any (\file -> (path <> "/") `isPrefixOf` file) (Map.keys world.disk)
    ListFiles dir -> do
        world :: World <- get
        pure $ Right [drop (length dir + 1) path | path <- Map.keys world.disk, (dir <> "/") `isPrefixOf` path]
    ReadLink path -> do
        world :: World <- get
        pure $ maybe (Left $ FileFailure path Missing) Right $ Map.lookup path world.links
    RemoveFile path -> modify $ \w -> w {disk = Map.delete path w.disk}


-- | The world's programs: each run is logged and answered by its argv; a
-- detached start is logged and answers a fixed identity.
runProcessFake :: (FakeState es) => Eff (Process : es) a -> Eff es a
runProcessFake = interpret_ $ \case
    RunProgram _ argv -> do
        modify (RanProgram argv :)
        world :: World <- get
        pure $ fromMaybe (Left $ ProgramMissing argv.program) $ Map.lookup argv world.programs
    StartDetached argv logFile -> do
        modify (StartedDetached argv logFile :)
        pure $ Right ChildIdentity {pid = Pid 4242, startTicks = StartTicks 1}


-- | The world's one checkout: a folder under its root is answered from
-- it; any other folder is no repository, as git says it (exit 128).
runGitFake :: (FakeState es) => Eff (Git : es) a -> Eff es a
runGitFake = interpret_ $ \case
    RepoRoot cwd -> inCheckout cwd ReadRoot $ \c -> c.root
    OriginUrl root -> inCheckout root ReadOrigin $ \c -> c.origin
    HeadSha root -> inCheckout root ReadHead $ \c -> c.headSha
    BranchStanding root branch sha -> inCheckout root ReadStanding $ \c -> case Map.lookup branch c.remoteBranches of
        Nothing -> NotPushed
        Just remote
            | remote == sha -> PushedAtCommit
            | otherwise -> PushedElsewhere remote
    StatusRows root -> inCheckout root ReadStatus $ \c -> c.status
    TrackedFiles root -> inCheckout root ReadTracked $ \c -> c.tracked
    MergeBase root base -> inCheckout root ReadMergeBase $ \c -> Map.lookup base c.bases
    CommitsSince root base -> inCheckout root ReadCommits $ \c ->
        maybe c.history (\sha -> takeWhile ((/= sha) . (.sha)) c.history) base
  where
    inCheckout dir which reply = do
        world :: World <- get
        pure $ case world.checkout of
            Just c | dir == c.root || (c.root <> "/") `isPrefixOf` dir -> Right $ reply c
            _ -> Left $ GitExited which code128 "fatal: not a git repository (or any of the parent directories): .git"
    code128 = either (error . show) id $ mkNonZeroExit 128


-- | A clock that never waits: it starts at the time given, a wait moves it
-- on, and every wait is returned in order with the result.
runClockFake :: UTCTime -> Eff (Clock : es) a -> Eff es (a, [NominalDiffTime])
runClockFake start =
    fmap (\(a, (_, waits)) -> (a, reverse waits))
        . reinterpret_
            (runState (start, [] :: [NominalDiffTime]))
            ( \case
                Now -> gets (fst :: FakeClock -> UTCTime)
                Wait duration -> modify (bimap (addUTCTime duration) (duration :) :: FakeClock -> FakeClock)
            )


-- | The fake clock's state: the time now, and the waits made, newest first.
type FakeClock = (UTCTime, [NominalDiffTime])


-- | Keep every event, in order, and return them with the result.
runLogCollect :: Eff (Log : es) a -> Eff es (a, [LogEvent])
runLogCollect =
    fmap (fmap reverse) . reinterpret_ (runState []) (\(Emit event) -> modify (event :))


-- | Log the call, then answer from the world unless it is blocked or that
-- call fails.
answer :: (FakeState es) => FakeCall -> (World -> Either ApiFailure a) -> Eff es (Either ApiFailure a)
answer call reply = do
    modify (call :)
    world :: World <- get
    pure $ maybe (maybe (reply world) Left $ world.failOn call) Left world.blockedBy
