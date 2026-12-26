{- | What git answered a write: a write it took or declined
('GitWriteExit', read from git's exit by 'writeAnswer'), a push it took
or declined ('PushAnswer', read from git's exit and its @--porcelain@
line for the ref by 'pushAnswer'), and the environment of a run that
reaches the remote ('unpromptedEnvironment'). Pure.
-}
module AgentSessionTools.Git.Internal.Answer
    ( GitWriteExit (..)
    , GitDeclinedData (..)
    , writeAnswer
    , PushAnswer (..)
    , PushDeclinedData (..)
    , pushAnswer
    , unpromptedEnvironment
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Branch (..), NonZeroExit)
import AgentSessionTools.Process (EnvironmentEdit (..), Finished (..), ProgramExit (..))
import AgentSessionTools.Text (decodeLenient)


-- | What git answered a write it ran: it took the write, or it declined
-- it (it exited nonzero: a hook failed, or git refused).
data GitWriteExit
    = -- | git exited zero: the write landed.
      WriteTaken
    | -- | git exited nonzero. A declined stage may have staged some of its
      -- paths and a declined commit made no commit; a declined merge may
      -- leave the merge in progress (@MERGE_HEAD@).
      WriteDeclined GitDeclinedData
    deriving stock (Eq, Show, Generic)


instance ToJSON GitWriteExit


-- | A write git declined.
data GitDeclinedData = GitDeclinedData
    { code :: NonZeroExit
    -- ^ git's exit code.
    , stderr :: Text
    -- ^ What git wrote to stderr, whole, decoded leniently: its own
    -- lines, and those of the hooks a commit or a merge ran, whose stdout
    -- git sends there too.
    , stdout :: Text
    -- ^ What git wrote to stdout, whole, decoded leniently: its reason
    -- when it finds nothing to commit.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GitDeclinedData


-- | git's answer to a write from how it exited: taken at exit 0, else
-- declined with its exit code and its output. From exit 1 it is
-- 'WriteDeclined' with code 1.
writeAnswer :: Finished -> GitWriteExit
writeAnswer finished = case finished.exit of
    ExitedZero -> WriteTaken
    ExitedNonZero code ->
        WriteDeclined
            GitDeclinedData {code, stderr = decodeLenient finished.stderr, stdout = decodeLenient finished.stdout}


-- | What git answered a push of one branch: the remote holds the branch
-- at the pushed head, or the push did not land as read.
data PushAnswer
    = -- | git exited zero and its @--porcelain@ line for the ref says the
      -- ref was pushed, or was up to date already.
      PushTaken
    | -- | git exited nonzero, or its line for the ref is missing or says
      -- otherwise: the remote left as it was, as far as git said.
      PushDeclined PushDeclinedData
    deriving stock (Eq, Show, Generic)


instance ToJSON PushAnswer


-- | A push git declined, or did not report as landed.
data PushDeclinedData = PushDeclinedData
    { code :: Maybe NonZeroExit
    -- ^ git's exit code; 'Nothing' when git exited zero with no line for
    -- the ref that reads as pushed.
    , stderr :: Text
    -- ^ What git wrote to stderr, whole, decoded leniently: its refusal,
    -- and the lines of the remote's hooks.
    , stdout :: Text
    -- ^ What git wrote to stdout, whole, decoded leniently: the
    -- @--porcelain@ lines, and a pre-push hook's output.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PushDeclinedData


-- | git's answer to @git push --porcelain origin
-- refs\/heads\/\<b\>:refs\/heads\/\<b\>@ for the branch. git prints one
-- line per ref on stdout, @\<flag\>\\t\<from\>:\<to\>\\t\<summary\>@
-- (@git-push(1)@, OUTPUT, the form under @--porcelain@); the flag is a
-- space for a pushed fast-forward, @*@ for a pushed new ref and @=@ for
-- a ref already up to date, each read as taken, and @!@ for a ref
-- rejected or failed, with @+@ (a forced update) and @-@ (a deleted
-- ref), which this push never asks for, read as declined. From exit 0
-- and the line @ \\trefs\/heads\/topic:refs\/heads\/topic\\ta..b@ it is
-- 'PushTaken'; from exit 1 it is 'PushDeclined' with code 1.
pushAnswer :: Branch -> Finished -> PushAnswer
pushAnswer branch finished = case finished.exit of
    ExitedNonZero code -> PushDeclined $ declined (Just code)
    ExitedZero
        | any taken $ T.lines standardOutput -> PushTaken
        | otherwise -> PushDeclined $ declined Nothing
  where
    standardOutput = decodeLenient finished.stdout
    ref = "refs/heads/" <> branch.unBranch
    taken line = case T.splitOn "\t" line of
        flag : refs : _ -> flag `elem` [" ", "*", "="] && refs == ref <> ":" <> ref
        _ -> False
    declined code = PushDeclinedData {code, stderr = decodeLenient finished.stderr, stdout = standardOutput}


-- | A git run that reaches the remote: git's own prompt off
-- (@GIT_TERMINAL_PROMPT=0@, @git(1)@, ENVIRONMENT); ssh, or an askpass
-- program git runs, may still prompt.
unpromptedEnvironment :: EnvironmentEdit
unpromptedEnvironment = EnvironmentEdit {removed = [], set = [("GIT_TERMINAL_PROMPT", "0")]}
