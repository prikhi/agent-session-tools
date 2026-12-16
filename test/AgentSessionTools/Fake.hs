{- | In-memory interpreters for every effect: a 'World' the test builds,
answered the way GitHub answers (a missing pull request is 'NotFound'
at the path the real interpreter would ask), a local disk, and a clock
that never waits. The world lives in a state effect, so what a program
writes it can read back, and every GitHub call is logged as a typed
'FakeCall'. A world with 'blockedBy' set fails every GitHub call with
that failure, as a refused token does.
-}
module AgentSessionTools.Fake
    ( World (..)
    , emptyWorld
    , FakeCall (..)
    , FakeState
    , runFake
    , runPullsFake
    , runFilesFake
    , runClockFake
    , runLogCollect
    ) where

import Data.Bifunctor (bimap)
import Data.ByteString (ByteString)
import Data.List (isPrefixOf)
import Data.Map.Strict (Map)
import Data.Time (NominalDiffTime, UTCTime, addUTCTime)
import Effectful (Eff, (:>))
import Effectful.Dispatch.Dynamic (interpret_, reinterpret_)
import Effectful.State.Static.Local (State, get, gets, modify, runState)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Clock (Clock (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files (..))
import AgentSessionTools.GitHub.Effect.Pulls (Pulls (..), pullFilesPath, pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Pull (PullFile, PullRequest (..), PullSummary)
import AgentSessionTools.GitHub.Types (PullNumber, RepoRef)
import AgentSessionTools.Log (Log (..), LogEvent)


-- | What the fake GitHub and the fake disk hold.
data World = World
    { pulls :: Map RepoRef [PullRequest]
    , mine :: Map RepoRef [PullSummary]
    -- ^ What the search answers for the signed-in user's open pull
    -- requests.
    , pullFiles :: Map (RepoRef, PullNumber) [PullFile]
    , disk :: Map FilePath ByteString
    -- ^ The local disk's files, by path.
    , links :: Map FilePath FilePath
    -- ^ The local disk's symbolic links, by path, with their targets.
    , blockedBy :: Maybe ApiFailure
    -- ^ Every GitHub call fails so.
    , failOn :: FakeCall -> Maybe ApiFailure
    -- ^ One kind of call failing while the rest answer.
    }


-- | No pull requests, an empty disk.
emptyWorld :: World
emptyWorld =
    World
        { pulls = Map.empty
        , mine = Map.empty
        , pullFiles = Map.empty
        , disk = Map.empty
        , links = Map.empty
        , blockedBy = Nothing
        , failOn = const Nothing
        }


-- | Which GitHub operation the code under test asked for, in order.
data FakeCall
    = GotPull PullNumber
    | ListedMyOpenPulls
    | GotFiles PullNumber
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


-- | The world's local disk.
runFilesFake :: (FakeState es) => Eff (Files : es) a -> Eff es a
runFilesFake = interpret_ $ \case
    ReadBytes path -> do
        world :: World <- get
        pure $ maybe (Left $ FileFailure path Missing) Right $ Map.lookup path world.disk
    WriteBytes path bytes -> do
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
