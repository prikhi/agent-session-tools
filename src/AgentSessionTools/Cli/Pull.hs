{- | The @pr@ group's specs: @open@, @ready@, @body@ and @files@, each
with its help, its exit list and its request count. The suite ties each
exit list to the report's exit function and to the exits the report
produces, each request count to the fakes' call count, and the help's
state file to the path rule. The choices here: @--title@ parses at the
command line (one line, trimmed, not empty: the parser is the rule);
@N@ goes through the shared pull number argument; @FILE@ is @body@'s
second positional, and @--current@ its other form, which posts nothing,
so with @--dry-run@ it is a usage error.
-}
module AgentSessionTools.Cli.Pull
    ( pr
    , openRequests
    , readyRequests
    , bodyRequests
    , bodyCurrentRequests
    , filesRequests
    , pullStateFileHelp
    , openExitHelp
    , readyExitHelp
    , bodyExitHelp
    , filesExitHelp
    ) where

import Data.Bifunctor (first)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.PullNumber (numberArgument, numberOf)
import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), group, leaf, nonEmptyText, switch, valued)
import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , Command (..)
    , FilesOptions (..)
    , OpenOptions (..)
    , ReadyOptions (..)
    )
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Effect.PullWrites (createPullRequests, editBodyRequests, markReadyRequests)
import AgentSessionTools.GitHub.Effect.Pulls
    ( getFilesRequests
    , getPullRequests
    , listMyOpenPullsRequests
    , listOpenPullsFromRequests
    )
import AgentSessionTools.GitHub.Pull (Title, parseTitle)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Readiness (..), parseBranch)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Types (BodyFile (..), BodySource (..), bodyLimit)


-- | @pr@: the four commands.
pr :: Node
pr =
    group
        "pr"
        ( "A pull request opened, marked ready or given a new body only after the pre-checks (the private "
            <> "terms, the attribution terms, the body's size and its wrapped paragraphs, the branch pushed) and "
            <> "read back after the write; the file list without the 100-file cut. Typical use: pr open --title "
            <> "T --body FILE after the push; pr ready N when a draft is ready for review; pr body N --current "
            <> "then pr body N FILE to replace a body; pr files N before writing a body that lists the files. "
            <> "One command's flags: pr COMMAND --help."
        )
        "give a command (open, ready, body, files)"
        [open, ready, body, files]


-- | An @open@ line so far.
data OpenLine = OpenLine
    { title :: Maybe Title
    -- ^ @--title T@, once read.
    , bodyFile :: Maybe FilePath
    -- ^ @--body FILE@, once read.
    , base :: Maybe Branch
    -- ^ @--base B@, once read.
    , readiness :: Readiness
    -- ^ Ready, or a draft once @--draft@ is read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | A @ready@ line so far.
data ReadyLine = ReadyLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | A @body@ line so far.
data BodyLine = BodyLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , file :: Maybe FilePath
    -- ^ @FILE@, once read.
    , current :: Bool
    -- ^ Whether @--current@ was read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | A @files@ line so far.
newtype FilesLine = FilesLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    }


-- | @pr open --title T --body FILE [--base B] [--draft] [--dry-run]@.
open :: Node
open =
    leaf
        Spec
            { name = "open"
            , help =
                "Run it after the push, with the body in a file, to open a pull request from the current branch "
                    <> "into B (the profile's [repository] default-base without --base). Before anything is sent: "
                    <> "the title and the body are scanned for every profile's private terms and the attribution "
                    <> "terms held in code, the body as sent is checked against the limit of "
                    <> show bodyLimit
                    <> " characters and its paragraphs must be one line each (GitHub keeps line breaks); HEAD must "
                    <> "be on a branch that origin has at HEAD's commit; and no pull request may be open from that "
                    <> "branch into B. Every refusal prints at once, then the next command when one exists. Then "
                    <> "the pull request is opened, read back and compared with the plan (open; the head, the base, "
                    <> "the title, the body, the readiness), and the body GitHub holds is saved in the state file "
                    <> "for pr body. Prints OK with the number, draft or ready, the head's commit, the base and the "
                    <> "url. The body's line ends become newlines, its trailing spaces and the blank lines at its "
                    <> "ends go before it is sent; an empty body is allowed. --dry-run runs every pre-check, sends "
                    <> "nothing and reports the request (the text form on the line after the verdict, the JSON "
                    <> "form in its request field). The request count per run below is the listing of open pull "
                    <> "requests from the branch, the post and the read-back."
            , exits = openExitHelp
            , requests = openRequests
            , stateFiles = pullStateFileHelp
            , start = OpenLine {title = Nothing, bodyFile = Nothing, base = Nothing, readiness = Ready, mode = Post}
            , flags =
                [ valued
                    ["title"]
                    "T"
                    "The title: one line, not empty; the space around it is dropped"
                    parseTitleFlag
                    withTitle
                , valued
                    ["body"]
                    "FILE"
                    "The file holding the body, as UTF-8; an empty body is allowed"
                    parseFileFlag
                    withBodyFile
                , valued
                    ["base"]
                    "B"
                    "The branch to merge into; the profile's [repository] default-base without it"
                    parseBranchFlag
                    withBase
                , switch ["draft"] "Open it as a draft" withDraft
                , switch ["dry-run"] "Run the pre-checks and report the request instead of posting it" withOpenDryRun
                ]
            , arguments = ([], Nothing)
            , finish = \_ line -> do
                title <- maybe (Left "give --title T, the pull request's title") Right line.title
                bodyFile <- maybe (Left "give --body FILE, the file holding the body") Right line.bodyFile
                Right $
                    PullOpen
                        OpenOptions {title, bodyFile, base = line.base, readiness = line.readiness, mode = line.mode}
            }


-- | An open line with @--title@ read.
withTitle :: Title -> OpenLine -> OpenLine
withTitle title line =
    OpenLine
        { title = Just title
        , bodyFile = line.bodyFile
        , base = line.base
        , readiness = line.readiness
        , mode = line.mode
        }


-- | An open line with @--body@ read.
withBodyFile :: FilePath -> OpenLine -> OpenLine
withBodyFile bodyFile line =
    OpenLine
        { title = line.title
        , bodyFile = Just bodyFile
        , base = line.base
        , readiness = line.readiness
        , mode = line.mode
        }


-- | An open line with @--base@ read.
withBase :: Branch -> OpenLine -> OpenLine
withBase base line =
    OpenLine
        { title = line.title
        , bodyFile = line.bodyFile
        , base = Just base
        , readiness = line.readiness
        , mode = line.mode
        }


-- | An open line with @--draft@ read.
withDraft :: Bool -> OpenLine -> OpenLine
withDraft on line =
    OpenLine
        { title = line.title
        , bodyFile = line.bodyFile
        , base = line.base
        , readiness = if on then Draft else Ready
        , mode = line.mode
        }


-- | An open line with @--dry-run@ read.
withOpenDryRun :: Bool -> OpenLine -> OpenLine
withOpenDryRun on line =
    OpenLine
        { title = line.title
        , bodyFile = line.bodyFile
        , base = line.base
        , readiness = line.readiness
        , mode = if on then DryRun else Post
        }


-- | @pr ready N [--dry-run]@.
ready :: Node
ready =
    leaf
        Spec
            { name = "ready"
            , help =
                "Run it when a draft of yours is ready for review, on pull request N. N must be among the "
                    <> "signed-in user's open pull requests (one search) and a draft; then the draft flag is cleared "
                    <> "(GraphQL's markPullRequestReadyForReview) and the pull request is read back as open and ready. "
                    <> "Prints OK with the number, the head's commit, the base and the url. --dry-run runs the "
                    <> "pre-checks, sends nothing and reports the mutation (the text form on the line after the "
                    <> "verdict, the JSON form in its request field). The request count per run below is the search "
                    <> "(one page of 100 open pull requests of yours; each further 100 adds one), the mutation and the "
                    <> "read-back."
            , exits = readyExitHelp
            , requests = readyRequests
            , stateFiles = "none"
            , start = ReadyLine {number = Nothing, mode = Post}
            , flags =
                [ switch ["dry-run"] "Run the pre-checks and report the mutation instead of posting it" $ \on line ->
                    ReadyLine {number = line.number, mode = if on then DryRun else Post}
                ]
            , arguments = ([numberArgument readyNumbered], Nothing)
            , finish = \_ line ->
                (\number -> PullReady ReadyOptions {number, mode = line.mode}) <$> numberOf line.number
            }


-- | A ready line with @N@ read.
readyNumbered :: PullNumber -> ReadyLine -> ReadyLine
readyNumbered number line = ReadyLine {number = Just number, mode = line.mode}


-- | @pr body N (FILE | --current) [--dry-run]@.
body :: Node
body =
    leaf
        Spec
            { name = "body"
            , help =
                "Run it to replace the body of pull request N with FILE's, after pr body N --current has read the "
                    <> "body GitHub holds: no body read yet, or GitHub's body not the one last read (another writer "
                    <> "changed it), refuses with --current as the next command, so nothing is overwritten under "
                    <> "another writer. FILE is scanned and checked as pr open's body is (the private terms, the "
                    <> "attribution terms, the size, the wrapped paragraphs); its body is normalised as pr open's "
                    <> "is; a body equal to GitHub's after that is reported unchanged and nothing is sent. Else the "
                    <> "body is posted, read back and compared with the plan, and GitHub's body is saved. Prints OK "
                    <> "with the number, the head's commit, the base and the url. --current reads GitHub's body, "
                    <> "prints it as an indented block (exact under --json) and saves it, posting nothing. "
                    <> "--dry-run runs every pre-check, sends nothing and reports the request (the text form on the "
                    <> "line after the verdict, the JSON form in its request field). The request count per run "
                    <> "below is the read, the edit and the read-back; 1 when the body is unchanged, and under "
                    <> "--current."
            , exits = bodyExitHelp
            , requests = bodyRequests
            , stateFiles = pullStateFileHelp
            , start = BodyLine {number = Nothing, file = Nothing, current = False, mode = Post}
            , flags =
                [ switch
                    ["current"]
                    "Read the body GitHub holds, print it and save it, instead of replacing it"
                    withCurrent
                , switch ["dry-run"] "Run the pre-checks and report the request instead of posting it" withBodyDryRun
                ]
            , arguments =
                (
                    [ numberArgument $ \number line ->
                        BodyLine {number = Just number, file = line.file, current = line.current, mode = line.mode}
                    , fileArgument $ \file line ->
                        BodyLine {number = line.number, file = Just file, current = line.current, mode = line.mode}
                    ]
                , Nothing
                )
            , finish = \_ line -> do
                number <- numberOf line.number
                source <- bodySource line
                Right $ PullBody BodyOptions {number, source}
            }


-- | @pr files N@.
files :: Node
files =
    leaf
        Spec
            { name = "files"
            , help =
                "Run it before writing a body that lists the files of pull request N: every file it changes, past "
                    <> "the 100-file cut of gh pr view --json files, one line each with its status (added, removed, "
                    <> "modified, renamed, copied, changed, unchanged), the lines it added and deleted, and its "
                    <> "path; the verdict counts the files and sums the lines. One request per 100 files."
            , exits = filesExitHelp
            , requests = filesRequests
            , stateFiles = "none"
            , start = FilesLine {number = Nothing}
            , flags = []
            , arguments = ([numberArgument $ \number _ -> FilesLine {number = Just number}], Nothing)
            , finish = \_ line -> (\number -> PullFiles FilesOptions {number}) <$> numberOf line.number
            }


-- | A body line with @--current@ read.
withCurrent :: Bool -> BodyLine -> BodyLine
withCurrent on line = BodyLine {number = line.number, file = line.file, current = on, mode = line.mode}


-- | A body line with @--dry-run@ read.
withBodyDryRun :: Bool -> BodyLine -> BodyLine
withBodyDryRun on line =
    BodyLine {number = line.number, file = line.file, current = line.current, mode = if on then DryRun else Post}


-- | Where @body@ takes the body from, by its line: @FILE@ alone replaces
-- from the file; @--current@ alone reads; both, neither, and @--current@
-- with @--dry-run@ (which posts nothing to run dry) are refused, naming
-- them.
bodySource :: BodyLine -> Either String BodySource
bodySource line = case (line.file, line.current, line.mode) of
    (Just path, False, mode) -> Right $ FromFile BodyFile {path, mode}
    (Nothing, True, Post) -> Right CurrentBody
    (Nothing, True, DryRun) -> Left "--current posts nothing: drop --dry-run"
    (Just _, True, _) -> Left "give FILE or --current, not both"
    (Nothing, False, _) -> Left "give FILE, the file holding the new body, or --current"


-- | The state file @open@ and @body@ keep, as the help names it; the
-- suite ties it to the path rule 'AgentSessionTools.Pull.State.pullStateFile'.
pullStateFileHelp :: String
pullStateFileHelp = "pulls/<pr>.json"


-- | @T@ through 'parseTitle'; refused in the parser's words.
parseTitleFlag :: Parse Title
parseTitleFlag = first T.unpack . parseTitle . T.pack


-- | @B@ through 'parseBranch'; refused in the parser's words.
parseBranchFlag :: Parse Branch
parseBranchFlag = first T.unpack . parseBranch . T.pack


-- | @FILE@: a path, not empty.
parseFileFlag :: Parse FilePath
parseFileFlag = fmap T.unpack . nonEmptyText


-- | @FILE@: the file holding the new body, not empty, set into the
-- command's line by the function given; shown as @[FILE]@, since
-- @--current@ is the other form; refused in the parser's words, which
-- name @FILE@.
fileArgument :: (FilePath -> b -> b) -> Arg b
fileArgument set =
    Arg
        { argValue = \raw line -> (`set` line) <$> parseFileRaw raw
        , argType = "[FILE]"
        , argRequire = False
        }
  where
    parseFileRaw raw = case nonEmptyText raw of
        Right file -> Right $ T.unpack file
        Left _ -> Left "FILE is the file holding the new body, not an empty name"


-- | The requests one @open@ run makes: the listing of open pull
-- requests from the branch, the post and the read-back.
openRequests :: Int
openRequests = listOpenPullsFromRequests + createPullRequests + getPullRequests


-- | The requests one @ready@ run makes: the search (one page of 100 open
-- pull requests of the user's), the mutation and the read-back.
readyRequests :: Int
readyRequests = listMyOpenPullsRequests 1 + markReadyRequests + getPullRequests


-- | The requests one @body N FILE@ run makes when it posts: the read,
-- the edit and the read-back; the read alone when the body is
-- unchanged.
bodyRequests :: Int
bodyRequests = getPullRequests + editBodyRequests + getPullRequests


-- | The requests one @body N --current@ run makes: the read.
bodyCurrentRequests :: Int
bodyCurrentRequests = getPullRequests


-- | The requests one @files@ run makes on a pull request of up to 100
-- files: one page; each further 100 adds one.
filesRequests :: Int
filesRequests = getFilesRequests 1


-- | @open@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Pull.Types.pullOpenExit',
-- 'AgentSessionTools.Pull.Failure.pullOpenRefusalExit' and, for a write
-- GitHub refused or a read-back that differs,
-- 'AgentSessionTools.Pull.Failure.pullErrorExit' range over.
openExitHelp :: [(Exit, String)]
openExitHelp = writeExitHelp "the pull request opened and read back as planned, or a dry run reported the request"


-- | @ready@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Pull.Types.pullReadyExit',
-- 'AgentSessionTools.Pull.Failure.pullReadyRefusalExit' and
-- 'AgentSessionTools.Pull.Failure.pullErrorExit' range over.
readyExitHelp :: [(Exit, String)]
readyExitHelp = writeExitHelp "the draft marked ready and read back as ready, or a dry run reported the mutation"


-- | @body@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Pull.Types.pullBodyExit',
-- 'AgentSessionTools.Pull.Types.pullBodyCurrentExit',
-- 'AgentSessionTools.Pull.Failure.pullBodyRefusalExit' and
-- 'AgentSessionTools.Pull.Failure.pullErrorExit' range over.
bodyExitHelp :: [(Exit, String)]
bodyExitHelp =
    writeExitHelp $
        "the body replaced and read back as planned, unchanged with nothing sent, read under --current, or a dry "
            <> "run reported the request"


-- | @files@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Pull.Types.pullFilesExit' ranges over.
filesExitHelp :: [(Exit, String)]
filesExitHelp = [(Done, "the files printed")]


-- | The exits a writing command shares, with what done means for it.
writeExitHelp :: String -> [(Exit, String)]
writeExitHelp done =
    [ (Done, done)
    ,
        ( Refused
        , "a pre-check refused before any write (the stop line names each), or GitHub refused the write; the stop "
            <> "line names the next command when one exists"
        )
    ,
        ( ReadBackDiffers
        , "written, but the read-back differs from the plan in the fields named: check the pull request by hand"
        )
    ]
