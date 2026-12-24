{- | The @pr@ commands' stop builders: why @open@, @ready@, @body@ and
@files@ could not read, write or read back ('pullStop'), and why
@open@, @ready@ and @body@ refused, each in the one stop-line form of
"AgentSessionTools.Render.Stop". Several refusals at once are one line
each, with one next command on the last: after the refusal of a pull
request already open from the branch, @pr body N FILE@ when its body
was read here, else @pr body N --current@; after a body never read, or
one that moved since it was read, @pr body N --current@. A text
refusal names its site (the body file, with the line for a private
term, or @--title@); a detached @HEAD@ or a branch not pushed names no
next command, since the push is not a command of this tool. A scratch
file the branch adds names its path; the run's next command is then
the one @git rm --cached@ of every such file, in place of the
already-open refusal's. No merge base with @origin/\<base\>@ names
the base, and the run's next command is then the fetch of that base
into @origin/\<base\>@, deepening a shallow clone, in place of the
already-open refusal's.
-}
module AgentSessionTools.Render.Stop.Pull
    ( pullStop
    , pullOpenRefusalStop
    , pullReadyRefusalStop
    , pullBodyRefusalStop
    ) where

import Control.Applicative ((<|>))
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (listToMaybe, mapMaybe)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Git (describeGitFailure)
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , GitHubSaidData (..)
    , RejectedError (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    , WriteFailureClass (..)
    , describeApiFailure
    , rejectedWords
    , writeFailureClass
    )
import AgentSessionTools.GitHub.Types (Branch (unBranch), NextCommand (..), PullNumber, Sha (unSha), numberText)
import AgentSessionTools.Private (Hit (..), renderTerm)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (PullError (..), pullBodyCurrentNext, pullBodyNext)
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , PullAlreadyOpenData (..)
    , ReadyRefusal (..)
    , SavedBodyStanding (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , bodyLimit
    , readBackFieldName
    )
import AgentSessionTools.Render.Stop (Stop (..), doctorNext, gitHubStop, stateStop)
import AgentSessionTools.ScratchFiles (ScratchFile (..), renderScratchPattern)
import AgentSessionTools.Text (count, quoted, showText)


-- | A @pr@ command could not read GitHub, write to it, read its write
-- back, read git, read the body file or use its state file: the stop
-- line for the command (the first argument, as the stop prints it: @pr
-- open@) under the profile (the second), which the next commands carry.
-- A write's stop says in its what what GitHub did with the write
-- ('writeFailureClass') and in its why GitHub's own words. A rejection
-- whose error names the body asks for the count sent, since the size
-- limit's unit is unsettled. The rest of the lines are in the case.
pullStop :: Text -> Maybe ProfileName -> PullError -> Stop
pullStop command profile = \case
    PullReadFailed failure -> gitHubStop command "GitHub could not be read" profile failure
    PullWriteFailed failure ->
        let stop = gitHubStop command (writeWhat failure) profile failure
         in stop {why = writeWhy failure <> bodyNamed failure}
    ReadBackDiffered fields ->
        Stop
            { command
            , what = "the write landed, and the pull request read back differs from the plan"
            , site = "GitHub"
            , why =
                "the fields that differ: "
                    <> T.intercalate ", " (map readBackFieldName $ NE.toList fields)
                    <> "; check it by hand"
            , next = Nothing
            }
    PullGitFailed failure ->
        Stop
            { command
            , what = "git could not answer"
            , site = "the checkout"
            , why = describeGitFailure failure
            , next = Just $ doctorNext profile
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
    -- The what by the failure's class, the reading the exit follows too.
    writeWhat failure = case writeFailureClass failure of
        WriteRefused -> "GitHub refused the write"
        WriteNotTaken -> "GitHub would not take the write; nothing was written"
        WriteUnanswered -> "GitHub did not answer the write; it may have landed"
    -- The why: a rejection's status and GitHub's words, the refusal
    -- being in the what already; any other failure's own line.
    writeWhy = \case
        Rejected rejected -> rejectedWords rejected
        other -> describeApiFailure other
    -- A rejection naming the body: the one live signal for the size
    -- limit's unit, so the agent is asked to report the count beside it.
    bodyNamed = \case
        Rejected rejected
            | GitHubSaid held <- rejected.reason
            , any ((== Just "body") . (.field)) held.errors ->
                "; GitHub named the body: report the body's size in characters beside this message, "
                    <> "since the limit's unit is unsettled"
        _ -> ""


-- | @open@ refused, one line per refusal in the order found, for the
-- command (as the stop prints it: @pr open@), the body file the call
-- gave and the checkout root. The next command is the first that fits.
-- When a scratch file is among the refusals it is
-- @git -C '<root>' --literal-pathspecs rm --cached --ignore-unmatch -f -- '<path>' ...@,
-- naming every scratch file in order. @--literal-pathspecs@ takes each
-- path as itself, no glob and no pathspec magic (@git(1)@).
-- @--ignore-unmatch@ passes over a path already out of the index
-- (@git-rm(1)@). @-f@ removes a path whose staged content differs from
-- both HEAD's and the file's on disk, and @--cached@ keeps the file on
-- disk (@git-rm(1)@). The file leaves the branch first whether or not a
-- pull request is open, so this command takes the place of the
-- already-open refusal's. When there is no merge base with
-- @origin/\<base\>@ it is
-- @git -C '<root>' fetch --deepen=2147483647 origin '+refs/heads/<base>:refs/remotes/origin/<base>'@.
-- The explicit refspec writes @origin/\<base\>@ whatever fetch refspec
-- the clone has, a single-branch clone's included (@git-fetch(1)@,
-- "CONFIGURED REMOTE-TRACKING BRANCHES"). The base reaches git only
-- inside that refspec, which begins with @+@, so a base beginning with
-- @-@ is never read as an option. @--deepen@ deepens a shallow clone by
-- that many commits (@git-fetch(1)@), the depth git's own
-- @--unshallow@ asks for (git 2.56.1, @builtin/fetch.c@); a complete
-- clone took it in the spikes of this change, where git refuses
-- @--unshallow@ there. The fetch mends a base not fetched here and a
-- shallow clone; a mistyped base needs @--base@ or @default-base@ fixed,
-- and unrelated histories have no merge base to find. With neither a
-- scratch file nor a missing merge base, the next command is the
-- already-open refusal's, by its saved-body standing: @pr body N FILE@ (the body file) for a body read here, else
-- @pr body N --current@, under the profile; none without any of these
-- refusals. The text refusals as 'textStop' names them; a detached
-- @HEAD@ names its commit and asks for a branch; a branch not pushed
-- names it and, when origin has the branch at another commit, both
-- commits, else that origin has no such branch here (never pushed, or
-- not fetched since); no merge base names the base; a scratch file
-- names its path and the pattern its name matched.
pullOpenRefusalStop :: Text -> Maybe ProfileName -> FilePath -> FilePath -> NonEmpty OpenRefusal -> NonEmpty Stop
pullOpenRefusalStop command profile file root refusals = withNext next $ fmap stopOf refusals
  where
    next = scratchNext <|> fetchNext <|> listToMaybe (mapMaybe alreadyOpenNext $ NE.toList refusals)
    scratchNext = case [found.path | ScratchFileAdded found <- NE.toList refusals] of
        [] -> Nothing
        paths ->
            Just $
                gitNext ["--literal-pathspecs", "rm", "--cached", "--ignore-unmatch", "-f", "--"] $
                    map T.pack paths
    fetchNext =
        listToMaybe
            [ gitNext
                ["fetch", "--deepen=" <> showText deepestFetch, "origin"]
                ["+refs/heads/" <> base.unBranch <> ":refs/remotes/origin/" <> base.unBranch]
            | NoMergeBase base <- NE.toList refusals
            ]
    -- The depth git's own --unshallow asks for: INFINITE_DEPTH, 0x7fffffff
    -- (git 2.56.1, commit.h:260; builtin/fetch.c:2720 passes it for
    -- --unshallow), so the fetch deepens a shallow clone whole, and a
    -- complete clone accepts it, where --unshallow is refused.
    deepestFetch = 2147483647 :: Int
    -- A git command run in the checkout root: its own words as they are,
    -- then the values it carries, each quoted, so a path or a branch runs
    -- as is whatever it holds.
    gitNext gitWords values =
        NextCommand $ T.unwords $ ["git", "-C", quoted $ T.pack root] <> gitWords <> map quoted values
    alreadyOpenNext = \case
        PullAlreadyOpen open -> Just $ case open.savedBodyStanding of
            BodySaved -> pullBodyNext profile open.number file
            NoBodySaved -> pullBodyCurrentNext profile open.number
        OpenTextRefused _ -> Nothing
        HeadDetached _ -> Nothing
        BranchNotPushed _ -> Nothing
        NoMergeBase _ -> Nothing
        ScratchFileAdded _ -> Nothing
    stopOf = \case
        ScratchFileAdded found ->
            Stop
                { command
                , what = "the branch adds a scratch file"
                , site = T.pack found.path
                , why =
                    "its name matches the profile's scratch pattern "
                        <> renderScratchPattern found.matchedBy
                        <> "; take it out of the branch (the next command keeps it on disk), commit and push"
                , next = Nothing
                }
        NoMergeBase base ->
            Stop
                { command
                , what = "no merge base with origin/" <> base.unBranch <> " here"
                , site = "the checkout"
                , why =
                    "the files the branch adds cannot be told from the base's: the base not fetched here, the clone"
                        <> " shallow, or a mistyped base; the next command fetches the base and deepens the history,"
                        <> " which mends the first two, and a mistyped base needs --base or default-base fixed"
                , next = Nothing
                }
        OpenTextRefused refused -> textStop command file refused
        HeadDetached sha ->
            Stop
                { command
                , what = "HEAD is detached"
                , site = "the checkout"
                , why = "HEAD is at " <> sha.unSha <> "; check out a branch, since a pull request opens from one"
                , next = Nothing
                }
        BranchNotPushed notPushed ->
            Stop
                { command
                , what = notPushed.branch.unBranch <> " is not pushed at HEAD"
                , site = "the checkout"
                , why = pushedWords notPushed
                , next = Nothing
                }
        PullAlreadyOpen open ->
            Stop
                { command
                , what = "a pull request is open from the branch already"
                , site = "GitHub"
                , why = "#" <> numberText open.number <> "; " <> alreadyOpenWords open.savedBodyStanding
                , next = Nothing
                }
    alreadyOpenWords = \case
        BodySaved -> "its body was read here, so replace it instead of opening another"
        NoBodySaved -> "read its body, then replace it instead of opening another"
    pushedWords notPushed = case notPushed.remoteHead of
        Nothing ->
            "origin has no "
                <> notPushed.branch.unBranch
                <> " here (never pushed, or not fetched since); push it first, then open"
        Just remoteSha ->
            "origin/"
                <> notPushed.branch.unBranch
                <> " is at "
                <> remoteSha.unSha
                <> ", HEAD is at "
                <> notPushed.localHead.unSha
                <> "; push it first, then open"


-- | @ready@ refused, for the command (as the stop prints it: @pr
-- ready@): the number is not among the logged-in user's open pull
-- requests (not the user's, not open, or no such pull request: the one
-- request @ready@ makes, the search for the logged-in user's open pull
-- requests, cannot tell), or it is and is not a draft; no next command.
pullReadyRefusalStop :: Text -> PullNumber -> ReadyRefusal -> Stop
pullReadyRefusalStop command number = \case
    NotOurs ->
        Stop
            { command
            , what = "#" <> numberText number <> " is not among the logged-in user's open pull requests"
            , site = "GitHub"
            , why = "not ours, not open, or no such pull request; ready marks a draft of the logged-in user's"
            , next = Nothing
            }
    NotADraft ->
        Stop
            { command
            , what = "#" <> numberText number <> " is not a draft"
            , site = "GitHub"
            , why = "the logged-in user's and open, and ready for review already"
            , next = Nothing
            }


-- | @body@ refused, one line per refusal in the order found, for the
-- command (as the stop prints it: @pr body@), then one next command on
-- the last: @pr body N --current@ under the profile when no body was
-- read yet, or the body of the pull request moved since it was last
-- read; else none. The text refusals as 'textStop' names them, in the
-- body file; an empty body names the file.
pullBodyRefusalStop
    :: Text -> Maybe ProfileName -> PullNumber -> FilePath -> NonEmpty BodyRefusal -> NonEmpty Stop
pullBodyRefusalStop command profile number file refusals = withNext next $ fmap stopOf refusals
  where
    next =
        listToMaybe
            [ pullBodyCurrentNext profile number
            | refusal <- NE.toList refusals
            , refusal `elem` [BodyMovedSinceRead, BodyNeverRead]
            ]
    stopOf = \case
        BodyTextRefused refused -> textStop command file refused
        BodyEmpty ->
            Stop
                { command
                , what = "the body is empty"
                , site = T.pack file
                , why =
                    "nothing but blank lines once normalized; a body is replaced with another, never emptied, "
                        <> "since an empty file is a truncated or mis-redirected one far more often than a wish"
                , next = Nothing
                }
        BodyMovedSinceRead ->
            Stop
                { command
                , what = "the body of #" <> numberText number <> " moved since it was last read"
                , site = "GitHub"
                , why = "another writer changed it; read it again before replacing it"
                , next = Nothing
                }
        BodyNeverRead ->
            Stop
                { command
                , what = "no body of #" <> numberText number <> " was read yet"
                , site = "the state file"
                , why = "the body is replaced only after it was read, so another writer's body is not overwritten"
                , next = Nothing
                }


-- | A text refusal's line, for the command, the body file and the text
-- it sat in: a private term with its line and the term as configured
-- (the line's text is not echoed, since it may hold more than the
-- term); a body over the limit with its count; wrapped paragraphs with
-- the lines that continue the line before; a file that is not UTF-8
-- with the byte offset.
textStop :: Text -> FilePath -> TextRefusedData -> Stop
textStop command file refused = case refused.refusal of
    PrivateTermFound hit ->
        Stop
            { command
            , what = "a private term in the " <> place
            , site = siteText $ Just hit.line
            , why = "the term " <> renderTerm hit.term <> "; remove it"
            , next = Nothing
            }
    BodyTooLong characters ->
        Stop
            { command
            , what = "the body is too long"
            , site = siteText Nothing
            , why = count characters "character" <> ", the limit is " <> showText bodyLimit <> "; shorten it"
            , next = Nothing
            }
    WrappedParagraph numbers ->
        Stop
            { command
            , what = paragraphs numbers <> " of the body " <> wrappedWord numbers
            , site = siteText Nothing
            , why =
                "GitHub keeps line breaks, so write one line per paragraph; "
                    <> "the lines that continue the line before: "
                    <> T.intercalate ", " (map showText $ NE.toList numbers)
            , next = Nothing
            }
    NotUtf8 offset ->
        Stop
            { command
            , what = "the body is not UTF-8"
            , site = siteText Nothing
            , why =
                "the bytes stop being UTF-8 at offset " <> showText offset <> "; write the file as UTF-8"
            , next = Nothing
            }
  where
    place = case refused.location of
        InTitle -> "title"
        InBody -> "body"
    siteText line = case refused.location of
        InTitle -> "--title"
        InBody -> T.pack file <> maybe "" ((":" <>) . showText) line
    -- One continuation line is one wrapped paragraph; several may be
    -- several, so the count is read as plural.
    paragraphs (_ :| []) = "a paragraph"
    paragraphs _ = "paragraphs"
    wrappedWord (_ :| []) = "is wrapped"
    wrappedWord _ = "are wrapped"


-- | The stops with the next command on the last, so every refusal
-- prints, then one next line.
withNext :: Maybe NextCommand -> NonEmpty Stop -> NonEmpty Stop
withNext next stops = case NE.reverse stops of
    lastStop :| earlier -> NE.reverse $ lastStop {next} :| earlier
