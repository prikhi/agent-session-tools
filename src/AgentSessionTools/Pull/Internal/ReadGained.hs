{- | Reading what the base gained, for a @pr update@ show: the reads in a
pull request's worktree that a show prints ('readGained', from what it
needs, 'GainedInput'), deciding nothing; what they make of the reads is
"AgentSessionTools.Pull.Internal.Update"'s 'baseGained'. In the
commands' layer under the command's Internal tree, as
"AgentSessionTools.Pull.Internal.Read" is for the @pr@ commands' shared
reads.
-}
module AgentSessionTools.Pull.Internal.ReadGained
    ( GainedInput (..)
    , readGained
    ) where

import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import Data.List (nub)
import Data.Maybe (fromMaybe)
import Effectful (Eff, (:>))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Git
    ( Git
    , GitFailure
    , changedNames
    , diffHunks
    , fileAt
    , mergeBaseOf
    , rangeCommits
    , subjectsBeyond
    )
import AgentSessionTools.GitHub.Types (Sha)
import AgentSessionTools.Profile (Definition)
import AgentSessionTools.Pull.Internal.Update (GainedFacts (..), baseGained, definitionFiles)
import AgentSessionTools.Pull.Update.Types (BaseGained)
import AgentSessionTools.RulePaths (RulePath)


-- | What a read of what the base gained needs: the worktree, the
-- commits it reads by and the profile's two keys.
data GainedInput = GainedInput
    { worktree :: FilePath
    -- ^ The worktree the reads run in.
    , since :: Sha
    -- ^ The merge base of @HEAD@ and the base's tip.
    , baseTip :: Sha
    -- ^ @origin/\<base\>@.
    , headTip :: Sha
    -- ^ @origin/\<head\>@.
    , headNow :: Sha
    -- ^ The worktree's @HEAD@.
    , headTipInHead :: Bool
    -- ^ Whether @HEAD@ holds the remote head's tip.
    , rulePaths :: Maybe [RulePath]
    -- ^ The profile's @[repository] rule-paths@, if it has the key.
    , definitions :: Maybe [Definition]
    -- ^ The profile's @[repository] definitions@, if it has the key.
    }


-- | What the base gained, read in the worktree since the merge base: the
-- worktree's commits no @origin/*@ ref holds, every one (a side branch a
-- local merge brought in among them), the remote head's commits
-- @HEAD@ lacks (none when it holds them), the base's, the files each side
-- changed (the branch's in @HEAD@ since the merge base, and in the remote
-- head since its own merge base with the base's tip, so the base's files
-- an update merge on the remote head brought in are not the branch's;
-- since the merge base of @HEAD@ when the remote head has none), and,
-- with definitions, the diff's hunks and the text at the base's tip of
-- each file they read; the first read git could not answer otherwise.
readGained :: (Git :> es) => GainedInput -> Eff es (Either GitFailure BaseGained)
readGained input = runExceptT $ do
    let worktree = input.worktree
    localCommits <- ExceptT $ subjectsBeyond worktree input.headNow
    remoteCommits <-
        if input.headTipInHead
            then pure []
            else ExceptT $ rangeCommits worktree input.headNow input.headTip
    baseCommits <- ExceptT $ rangeCommits worktree input.headNow input.baseTip
    baseFiles <- ExceptT $ changedNames worktree input.since input.baseTip
    localFiles <- ExceptT $ changedNames worktree input.since input.headNow
    remoteFiles <-
        if input.headTipInHead
            then pure []
            else do
                remoteBase <- ExceptT $ mergeBaseOf worktree input.headTip input.baseTip
                ExceptT $ changedNames worktree (fromMaybe input.since remoteBase) input.headTip
    (hunks, texts) <- case input.definitions of
        Nothing -> pure ([], Map.empty)
        Just entries -> do
            hunks <- ExceptT $ diffHunks worktree input.since input.baseTip
            texts <-
                traverse
                    (\path -> (path,) <$> ExceptT (fileAt worktree input.baseTip path))
                    (definitionFiles entries hunks)
            pure (hunks, Map.fromList texts)
    pure $
        baseGained
            GainedFacts
                { localCommits
                , remoteCommits
                , baseCommits
                , baseFiles
                , branchFiles = nub $ localFiles <> remoteFiles
                , rulePaths = input.rulePaths
                , definitions = input.definitions
                , hunks
                , texts
                }
