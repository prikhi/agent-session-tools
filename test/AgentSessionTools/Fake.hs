{- | In-memory interpreters for the local effects, and the 'World' every
fake answers from: a local disk, the programs the fake machine has with
their scripted replies, one checkout the fake git knows, what the fake
GitHub holds, and a clock that never waits. The world lives in a state
effect, so what a program writes it can read back, and every GitHub call
and every program run is logged as a typed 'FakeCall'. The GitHub fakes
themselves are "AgentSessionTools.GitHub.Fake", inside the GitHub fence.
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
    , answer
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
import AgentSessionTools.Git
    ( AddedLine (..)
    , BaseRef
    , Commit (..)
    , Git (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , RemoteStanding (..)
    , StatusRow
    , TrackedFile
    )
import AgentSessionTools.GitHub.Activity (PullActivity)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Pull (PullFile, PullRequest, PullSummary)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository, Sha, parseNonZeroExit)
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
    { pulls :: Map Repository [PullRequest]
    -- ^ The pull requests the fake GitHub holds, per repository.
    , mine :: Map Repository [PullSummary]
    -- ^ What the search answers for the logged-in user's open pull
    -- requests.
    , pullFiles :: Map (Repository, PullNumber) [PullFile]
    -- ^ The files per pull request.
    , activity :: Map (Repository, PullNumber) PullActivity
    -- ^ What the activity query answers per pull request, held whole: the
    -- fake cuts the comments at the window as the real interpreter does,
    -- and answers the timeline as held, since GitHub applies that window.
    , disk :: Map FilePath ByteString
    -- ^ The local disk's files, by path.
    , links :: Map FilePath FilePath
    -- ^ The local disk's symbolic links, by path, with their targets.
    , writeRefused :: FilePath -> Maybe FileProblem
    -- ^ A path the disk refuses to write, with why.
    , readRefused :: FilePath -> Maybe FileProblem
    -- ^ A path the disk refuses to read, with why; it wins over a file
    -- held at the path.
    , programs :: Map Argv (Either ProcessFailure Finished)
    -- ^ What the machine's programs answer, by argv; an argv not here is
    -- a missing program.
    , checkout :: Maybe FakeCheckout
    -- ^ The one checkout the fake git knows; a directory outside it is no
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
        , readRefused = const Nothing
        , programs = Map.empty
        , checkout = Nothing
        , blockedBy = Nothing
        , failOn = const Nothing
        }


-- | What the fake git answers about its one checkout.
data FakeCheckout = FakeCheckout
    { root :: FilePath
    -- ^ The checkout root.
    , origin :: Text
    -- ^ The origin URL as the checkout spells it.
    , headSha :: Sha
    -- ^ The commit @HEAD@ is at.
    , remoteBranches :: Map Branch Sha
    -- ^ The remote-tracking refs @origin/<branch>@ and what they point at.
    , status :: [StatusRow]
    -- ^ The rows of @git status@.
    , tracked :: [TrackedFile]
    -- ^ Every entry git tracks.
    , bases :: Map BaseRef Sha
    -- ^ The merge base per base ref; a ref not here does not exist.
    , history :: [Commit]
    -- ^ Every commit @HEAD@ reaches, newest first.
    , added :: [AddedLine]
    -- ^ The lines the commits of the history added, newest commit first.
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
        , added = []
        }


-- | A scripted reply: the program exited with the code and wrote these
-- to stdout and stderr.
exitedWith :: Int -> ByteString -> ByteString -> Either ProcessFailure Finished
exitedWith code stdout stderr =
    Right Finished {exit = maybe ExitedZero ExitedNonZero $ parseNonZeroExit code, stdout, stderr}


-- | Which GitHub operation or program the code under test asked for, in
-- order.
data FakeCall
    = -- | One pull request read.
      GotPull PullNumber
    | -- | The logged-in user's open pull requests listed.
      ListedMyOpenPulls
    | -- | A pull request's files read.
      GotFiles PullNumber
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
    ((result, world'), calls) <- runState [] $ runState world program
    pure (result, world', reverse calls)


-- | Log the call, then answer from the world unless it is blocked or that
-- call fails.
answer :: (FakeState es) => FakeCall -> (World -> Either ApiFailure a) -> Eff es (Either ApiFailure a)
answer call reply = do
    modify (call :)
    world :: World <- get
    pure $ maybe (maybe (reply world) Left $ world.failOn call) Left world.blockedBy


-- | The world's local disk.
runFilesFake :: (FakeState es) => Eff (Files : es) a -> Eff es a
runFilesFake = interpret_ $ \case
    ReadBytes path -> do
        world :: World <- get
        pure $ case world.readRefused path of
            Just problem -> Left $ FileFailure path problem
            Nothing -> maybe (Left $ FileFailure path Missing) Right $ Map.lookup path world.disk
    WriteBytes path bytes -> do
        world :: World <- get
        case world.writeRefused path of
            Just problem -> pure $ Left $ FileFailure path problem
            Nothing -> do
                modify $ \held -> held {disk = Map.insert path bytes held.disk}
                pure $ Right ()
    PathExists path -> do
        world :: World <- get
        pure $
            Map.member path world.disk
                || Map.member path world.links
                || any (\file -> (path <> "/") `isPrefixOf` file) (Map.keys world.disk)
    ListFiles directory -> do
        world :: World <- get
        pure $
            Right
                [ drop (length directory + 1) path
                | path <- Map.keys world.disk
                , (directory <> "/") `isPrefixOf` path
                ]
    ReadLink path -> do
        world :: World <- get
        pure $ maybe (Left $ FileFailure path Missing) Right $ Map.lookup path world.links
    RemoveFile path -> modify $ \held -> held {disk = Map.delete path held.disk}


-- | The world's programs: each run is logged and answered by its argv; a
-- detached start is logged and answers a fixed identity.
runProcessFake :: (FakeState es) => Eff (Process : es) a -> Eff es a
runProcessFake = interpret_ $ \case
    RunProgram _ argv -> do
        modify (RanProgram argv :)
        world :: World <- get
        pure $ fromMaybe (Left $ ProgramNotFound argv.program) $ Map.lookup argv world.programs
    StartDetached argv logFile -> do
        modify (StartedDetached argv logFile :)
        pure $ Right ChildIdentity {pid = Pid 4242, startTicks = StartTicks 1}


-- | The world's one checkout: a directory under its root is answered
-- from it; any other directory is no repository, as git says it (exit
-- 128).
runGitFake :: (FakeState es) => Eff (Git : es) a -> Eff es a
runGitFake = interpret_ $ \case
    CheckoutRoot cwd -> inCheckout cwd ReadRoot $ \held -> held.root
    OriginUrl root -> inCheckout root ReadOrigin $ \held -> held.origin
    HeadSha root -> inCheckout root ReadHead $ \held -> held.headSha
    BranchStanding root branch sha -> inCheckout root ReadStanding $ \held ->
        case Map.lookup branch held.remoteBranches of
            Nothing -> NotPushed
            Just remote
                | remote == sha -> PushedAtCommit
                | otherwise -> PushedElsewhere remote
    StatusRows root -> inCheckout root ReadStatus $ \held -> held.status
    TrackedFiles root -> inCheckout root ReadTracked $ \held -> held.tracked
    MergeBase root base -> inCheckout root ReadMergeBase $ \held -> Map.lookup base held.bases
    CommitsSince root base -> inCheckout root ReadCommits $ \held -> since base held
    AddedLinesSince root base -> inCheckout root ReadAddedLines $ \held ->
        [line | line <- held.added, line.commit `elem` map (.sha) (since base held)]
  where
    since base held = maybe held.history (\sha -> takeWhile ((/= sha) . (.sha)) held.history) base
    inCheckout :: (FakeState es) => FilePath -> GitRead -> (FakeCheckout -> a) -> Eff es (Either GitFailure a)
    inCheckout directory which reply = do
        world :: World <- get
        pure $ case world.checkout of
            Just held | directory == held.root || (held.root <> "/") `isPrefixOf` directory -> Right $ reply held
            _ -> Left $ GitExited GitExitedData {read = which, code = code128, line = notARepository}
    notARepository :: Text
    notARepository = "fatal: not a git repository (or any of the parent directories): .git"
    code128 = fromMaybe (error "128 is nonzero") $ parseNonZeroExit 128


-- | A clock that never waits: it starts at the time given, a wait moves it
-- on, and every wait is returned in order with the result.
runClockFake :: UTCTime -> Eff (Clock : es) a -> Eff es (a, [NominalDiffTime])
runClockFake start =
    fmap (\(result, (_, waits)) -> (result, reverse waits))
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
