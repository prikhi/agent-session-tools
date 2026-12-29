{- | The @commit@ spec: its summary, its help, its exit list, its request
count (none)
and the command's text a stop line prints ('commitCommand'). The
choices here: @--message-file FILE@ is required, a path not empty;
@PATH...@: each word that is neither a flag nor a flag's value is a
path, one or more, each not empty; after @--@, which ends the flags,
every word is a path, so a path that begins with @-@ goes there.
-}
module AgentSessionTools.Cli.Commit
    ( commit
    , commitRequests
    , commitExitHelp
    , commitCommand
    ) where

import Data.Bifunctor (first)
import Data.List.NonEmpty (nonEmpty)
import Data.Text (Text)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), leaf, nonEmptyText, valued)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Commit.Types (CommitOptions (..))
import AgentSessionTools.Exit (Exit (..))


-- | The @commit@ command line so far: @--message-file FILE@ once read,
-- and the paths in order.
data CommitLine = CommitLine
    { messageFile :: Maybe FilePath
    -- ^ @--message-file FILE@, once read.
    , paths :: [FilePath]
    -- ^ The @PATH@ words, in order.
    }


-- | @commit --message-file FILE PATH...@.
commit :: Node
commit =
    leaf
        Spec
            { name = commitWord
            , summary = "Commit the named paths alone, then read the commit back"
            , help =
                "Run it in place of git commit, to commit the named paths and nothing else: what is staged "
                    <> "outside the named paths stays staged and out of the commit. The one exception: a named new "
                    <> "path where git tracks a file or a link at one of its directories, or entries under it (a "
                    <> "file and a directory swapped), takes those entries out of git's index, and the commit "
                    <> "holds their removal, which the check of the commit afterwards counts as planned, not as a "
                    <> "difference. "
                    <> "--message-file FILE is required: FILE is a file on disk holding the message, as UTF-8 (a "
                    <> "FILE of - is a file named -, never standard input). Each PATH names a file, a link or a "
                    <> "submodule, read from the current directory as git reads a path, inside the checkout; never "
                    <> "a directory or a glob: a directory's files are named one by one, a removed directory's too; "
                    <> "a path that begins with - goes after --. A named path is committed as it is on disk, its "
                    <> "staged and unstaged changes alike. A removed file is named like any other. After a plain "
                    <> "mv, name the old path and the new: git sees a deletion and a new file. The deleted path of "
                    <> "a plain mv or rm is committed only when it is named, and nothing warns when it is left out. "
                    <> "Before any write it refuses, every refusal at once: a message that is not UTF-8, empty, or "
                    <> "holds a term any profile lists as private, or an attribution trailer or attribution line "
                    <> "(built into the tool); a merge or a cherry-pick in progress; a path that is absolute or "
                    <> "climbs out of the checkout, a directory (a path ending in / or /. among them), a path git "
                    <> "does not track and shows no change for (ignored, or not there), an unmerged one, one whose "
                    <> "removal is staged while something is at its path (after git rm --cached), and one half of "
                    <> "a rename git's status shows (after git mv, or a mv then git add -N) whose other half is not "
                    <> "named, unless the named half is the new path, a file or a link on disk, and a named path "
                    <> "on disk lies in the old path or is one of its directories (the new path itself, after a "
                    <> "file moved into a directory at its old path or a directory's one file moved to the "
                    <> "directory's name; or a new file named under the old path). When nothing is refused, a "
                    <> "named path whose file on disk is the same as in HEAD is listed as unchanged: nothing of it "
                    <> "is committed, and whatever of it is staged stays staged, listed under a WARN line. When "
                    <> "every named path is unchanged, nothing is written. Then it stages the untracked named "
                    <> "paths, commits the "
                    <> "named paths alone (git commit --only, each path taken as itself, the repository's hooks "
                    <> "run) and reads the commit back: the paths it changes, its message checked for the terms "
                    <> "again, and every staged path the commit left out (a named unchanged one among them), "
                    <> "listed under a WARN line, at most ten of them (--json lists every one). Prints OK with the "
                    <> "commit's sha, its path count and its subject, then the paths. Each path it prints is from "
                    <> "the checkout root, except: a path refused as outside the checkout or for its closing / or "
                    <> "/., and the message file, each as given; the half a rename refusal names, typed from the "
                    <> "current directory; and a path the disk would not read, the message file among them, "
                    <> "printed whole in its stop line. When git declines the stage or the commit (a hook failed, "
                    <> "or git refused), it prints git's output, which says why, and the paths it staged, which "
                    <> "stay staged. On exit 5 the commit stays: read it (git show --stat HEAD), and check that "
                    <> "HEAD's sha begins with the sha the FAIL line prints, where one prints it; when it does "
                    <> "not, HEAD is another commit, which this does not touch. To redo the commit while it is "
                    <> "unpushed, undo it with "
                    <> "git reset --soft HEAD~1, which leaves every path it held staged and the rest of the index "
                    <> "as it was, mend what made the difference (the repository's hooks run again on the next "
                    <> "commit, so a hook that added a path or a term is mended first), then run commit again with "
                    <> "the paths meant; a first commit has no HEAD~1 and is redone by hand. Never a bare git "
                    <> "commit --amend, which commits everything staged. Take a term in the committed message out "
                    <> "this way before any push, since the pre-push scan reads the messages of the commits about "
                    <> "to leave. No profile is needed: the terms come from every profile on the machine; "
                    <> "--profile NAME must name a profile file, and changes nothing else about the run: the "
                    <> "terms are every profile's either way."
            , exits = commitExitHelp
            , requests = commitRequests
            , stateFiles = "none"
            , start = CommitLine {messageFile = Nothing, paths = []}
            , flags =
                [ valued
                    ["message-file"]
                    "FILE"
                    ( "The file holding the commit message, as UTF-8, at the path given (relative to the current "
                        <> "directory); - is a file named -, never standard input"
                    )
                    parsePath
                    (\file line -> CommitLine {messageFile = Just file, paths = line.paths})
                ]
            , arguments = ([], Just pathsArgument)
            , finish = \_ line -> do
                messageFile <-
                    maybe (Left "give --message-file FILE, the file holding the message") Right line.messageFile
                paths <- maybe (Left "give one or more PATH, the paths to commit") Right $ nonEmpty line.paths
                Right $ CommitPaths CommitOptions {messageFile, paths}
            }


-- | @PATH...@: each word a path, appended to the line in order. Not
-- required at cmdargs' level, so the line's end names what is missing in
-- the tool's words.
pathsArgument :: Arg CommitLine
pathsArgument =
    Arg
        { argValue = \raw line -> (\path -> line `withPath` path) <$> parsePath raw
        , argType = "PATH..."
        , argRequire = False
        }
  where
    withPath line path = CommitLine {messageFile = line.messageFile, paths = line.paths <> [path]}


-- | A path: not empty.
parsePath :: Parse FilePath
parsePath raw = first (const "a path, not an empty name") $ T.unpack <$> nonEmptyText raw


-- | The command's word.
commitWord :: String
commitWord = "commit"


-- | @commit@ as one text, as the stop lines print a command's name.
commitCommand :: Text
commitCommand = T.pack commitWord


-- | The requests one @commit@ run makes: none.
commitRequests :: Int
commitRequests = 0


-- | @commit@'s exits beyond 2 and 6 (which every command shares) with
-- what each means here: the one list, which
-- 'AgentSessionTools.Commit.Types.commitExit' and
-- 'AgentSessionTools.Commit.Types.commitRefusalExit' map a report or a
-- refusal to. Exit 5 is also
-- 'AgentSessionTools.Commit.Types.commitErrorExit's for a commit that
-- landed and could not be read back; 2 is a message file not there; 6 is
-- a git read or write that could not run, a message file the disk would
-- not read, or a named path whose kind the disk would not give.
commitExitHelp :: [(Exit, String)]
commitExitHelp =
    [ (Done, "committed and read back as planned, or nothing to commit")
    ,
        ( SubjectFailed
        , "git declined the stage or the commit (a hook failed, or git refused: its output says why); "
            <> "nothing was committed"
        )
    , (Refused, "refused before any write")
    ,
        ( ReadBackDiffers
        , "committed, but the commit does not hold exactly the named paths with a change and the removals a "
            <> "named new path forces, a committed path is staged again, or its message holds a private term; or "
            <> "git made the commit and it could not be read back"
        )
    ]
