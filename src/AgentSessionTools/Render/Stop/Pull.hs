{- | The @pr@ commands' stop builders: why @open@, @ready@, @body@ and
@files@ could not read, write or read back ('pullStop'), and why
@open@, @ready@ and @body@ refused, each in the one stop-line form of
"AgentSessionTools.Render.Stop". A command that refuses on several
pre-checks prints every refusal as its own line, then one next command
(@pr body N FILE@ after a pull request already open from the branch;
@pr body N --current@ after a body never read or moved); the text
refusals name the line, the term and the file; a detached @HEAD@ or a
branch not pushed names no next command, since the push is not a
command of this tool. "AgentSessionTools.Render" re-exports them.
-}
module AgentSessionTools.Render.Stop.Pull
    ( pullStop
    , pullOpenRefusalStop
    , pullReadyRefusalStop
    , pullBodyRefusalStop
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (listToMaybe)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Git (describeGitFailure)
import AgentSessionTools.GitHub.Types (Branch (unBranch), NextCommand (..), PullNumber (..), Sha (unSha))
import AgentSessionTools.Private (Hit (..), renderTerm)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (PullError (..), pullBodyCurrentNext, pullBodyNext)
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , ReadBackField (..)
    , ReadyRefusal (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , bodyLimit
    )
import AgentSessionTools.Render.Stop (Stop (..), gitHubStop, stateStop)
import AgentSessionTools.Text (count, showText)


-- | A @pr@ command could not read GitHub, write to it, read its write
-- back, read git, read the body file or use its state file, for the
-- command named. A GitHub read's or write's failure is in its own words
-- ('gitHubStop': a write GitHub refused carries GitHub's message;
-- @doctor@ next for a refused token). A read-back that differs names
-- every field that does and asks for a look by hand. git's failure is
-- in its own line, @doctor@ next. A body file that could not be read
-- names the file. A state file that does not decode names @rm -f@ on
-- it ('stateStop').
pullStop :: Text -> Maybe ProfileName -> PullError -> Stop
pullStop command profile = \case
    PullRead failure -> gitHubStop command "GitHub could not be read" profile failure
    PullWrite failure -> gitHubStop command "the write did not land" profile failure
    ReadBackMismatch fields ->
        Stop
            { command
            , what = "the write landed, and the pull request read back differs from the plan"
            , site = "GitHub"
            , why =
                "the fields that differ: "
                    <> T.intercalate ", " (map fieldWord $ NE.toList fields)
                    <> "; check it by hand"
            , next = Nothing
            }
    PullGitFailed failure ->
        Stop
            { command
            , what = "git could not answer"
            , site = "the checkout"
            , why = describeGitFailure failure
            , next = Just doctorNext
            }
    PullFileUnread failure ->
        Stop
            { command
            , what = "the body file could not be read"
            , site = T.pack failure.path
            , why = describeFileProblem failure.problem
            , next = Nothing
            }
    PullStateUnusable failure -> stateStop command failure
  where
    doctorNext = NextCommand "agent-session-tools doctor"
    fieldWord = \case
        ReadBackState -> "state"
        ReadBackHead -> "head"
        ReadBackBase -> "base"
        ReadBackTitle -> "title"
        ReadBackBody -> "body"
        ReadBackReadiness -> "readiness"


-- | @open@ refused, one line per refusal in the order found, then one
-- next command on the last: @pr body N FILE@ under the profile when a
-- pull request is open from the branch already (the body file the call
-- gave), else none. The text refusals as 'textStop' names them; a
-- detached @HEAD@ names its commit and asks for a branch; a branch not
-- pushed names it and, when the remote has it elsewhere, both commits.
pullOpenRefusalStop :: Maybe ProfileName -> FilePath -> NonEmpty OpenRefusal -> NonEmpty Stop
pullOpenRefusalStop profile file refusals = withNext next $ fmap stopOf refusals
  where
    command = "pr open"
    next = listToMaybe [pullBodyNext profile number file | PullAlreadyOpen number <- NE.toList refusals]
    stopOf = \case
        TextRefused refused -> textStop command file refused.location refused.refusal
        NoCurrentBranch sha ->
            Stop
                { command
                , what = "HEAD is detached"
                , site = "the checkout"
                , why = "HEAD is at " <> sha.unSha <> "; check out a branch, since a pull request opens from one"
                , next = Nothing
                }
        BranchNotPushed held ->
            Stop
                { command
                , what = held.branch.unBranch <> " is not pushed at HEAD"
                , site = "the checkout"
                , why = pushedWords held
                , next = Nothing
                }
        PullAlreadyOpen number ->
            Stop
                { command
                , what = "a pull request is open from the branch already"
                , site = "GitHub"
                , why = "#" <> showText number.unPullNumber <> "; edit its body instead of opening another"
                , next = Nothing
                }
    pushedWords held = case held.remoteHead of
        Nothing -> "origin has no " <> held.branch.unBranch <> "; push it first, then open"
        Just remote ->
            "origin/"
                <> held.branch.unBranch
                <> " is at "
                <> remote.unSha
                <> ", HEAD is at "
                <> held.localHead.unSha
                <> "; push it first, then open"


-- | @ready@ refused: the number is not among the signed-in user's open
-- pull requests, or it is and is not a draft; no next command.
pullReadyRefusalStop :: PullNumber -> ReadyRefusal -> Stop
pullReadyRefusalStop number = \case
    NotOurs ->
        Stop
            { command
            , what = "#" <> numberText <> " is not among the signed-in user's open pull requests"
            , site = "GitHub"
            , why = "not ours, or not open; ready marks a draft of yours"
            , next = Nothing
            }
    NotADraft ->
        Stop
            { command
            , what = "#" <> numberText <> " is not a draft"
            , site = "GitHub"
            , why = "ours and open, and ready for review already"
            , next = Nothing
            }
  where
    command = "pr ready"
    numberText = showText number.unPullNumber


-- | @body@ refused, one line per refusal in the order found, then one
-- next command on the last: @pr body N --current@ under the profile
-- when no body was read yet or GitHub's moved since, else none. The
-- text refusals as 'textStop' names them, in the body file.
pullBodyRefusalStop :: Maybe ProfileName -> PullNumber -> FilePath -> NonEmpty BodyRefusal -> NonEmpty Stop
pullBodyRefusalStop profile number file refusals = withNext next $ fmap stopOf refusals
  where
    command = "pr body"
    next = listToMaybe [pullBodyCurrentNext profile number | refusal <- NE.toList refusals, readsFirst refusal]
    readsFirst = \case
        BodyTextRefused _ -> False
        BodyMovedSinceRead -> True
        BodyNeverRead -> True
    numberText = showText number.unPullNumber
    stopOf = \case
        BodyTextRefused refusal -> textStop command file InBody refusal
        BodyMovedSinceRead ->
            Stop
                { command
                , what = "the body of #" <> numberText <> " moved since it was last read"
                , site = "GitHub"
                , why = "another writer changed it; read it again before replacing it"
                , next = Nothing
                }
        BodyNeverRead ->
            Stop
                { command
                , what = "no body of #" <> numberText <> " was read yet"
                , site = "the state file"
                , why = "the body is replaced only after it was read, so another writer's body is not overwritten"
                , next = Nothing
                }


-- | A text refusal's line, for the command, the body file and where the
-- text sat: a private term with its line, the term as configured and
-- the line's text; a body over the limit with its count; a wrapped
-- paragraph with the lines that continue the line before; a file that
-- is not UTF-8 with the byte offset.
textStop :: Text -> FilePath -> TextLocation -> TextRefusal -> Stop
textStop command file location = \case
    PrivateTermFound hit ->
        Stop
            { command
            , what = "a private term in the " <> place
            , site = site $ Just hit.line
            , why = "the term " <> renderTerm hit.term <> " on the line " <> hit.text <> "; remove it"
            , next = Nothing
            }
    BodyTooLong characters ->
        Stop
            { command
            , what = "the body is too long"
            , site = site Nothing
            , why = count characters "character" <> ", the limit is " <> showText bodyLimit <> "; shorten it"
            , next = Nothing
            }
    WrappedParagraph numbers ->
        Stop
            { command
            , what = "a paragraph of the body is wrapped"
            , site = site Nothing
            , why =
                "GitHub keeps line breaks, so write one line per paragraph; the lines that continue the line before: "
                    <> T.intercalate ", " (map showText $ NE.toList numbers)
            , next = Nothing
            }
    NotUtf8 offset ->
        Stop
            { command
            , what = "the body is not UTF-8"
            , site = site Nothing
            , why = "the bytes stop being UTF-8 at offset " <> showText offset <> "; write the file as UTF-8"
            , next = Nothing
            }
  where
    place = case location of
        InTitle -> "title"
        InBody -> "body"
    site line = case location of
        InTitle -> "--title"
        InBody -> T.pack file <> maybe "" ((":" <>) . showText) line


-- | The stops with the next command on the last, so every refusal
-- prints, then one next line.
withNext :: Maybe NextCommand -> NonEmpty Stop -> NonEmpty Stop
withNext next stops = case NE.reverse stops of
    lastStop :| earlier -> NE.reverse $ lastStop {next} :| earlier
