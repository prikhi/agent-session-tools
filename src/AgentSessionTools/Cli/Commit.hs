{- | The @commit@ spec: its help, its exit list, its request count (none)
and the command's text a stop line prints ('commitCommand'). The
choices here: @--message-file FILE@ is required, a path not empty;
@PATH...@ takes the rest of the line, one or more, each a path not
empty; a path that begins with @-@ goes after @--@, which ends the
flags.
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
            , help =
                "Run it in place of git commit, to commit the named paths and nothing else: what is staged for "
                    <> "other paths stays staged and out of the commit. Each PATH names a file (or a link, or a "
                    <> "submodule), never a directory or a glob, read from the current directory as git reads a "
                    <> "path, inside the checkout; a path that begins with - goes after --. A named path is "
                    <> "committed as it is on disk, its staged and unstaged changes alike; after a plain mv or rm, "
                    <> "name the old path too: git sees a deletion. FILE holds the message, as UTF-8. Before any "
                    <> "write it refuses, every refusal at once: a message that is not UTF-8, empty, or holds a "
                    <> "private term (every profile's, and the attribution trailer and line built into the tool); "
                    <> "a merge or a cherry-pick in progress; a path that is absolute or climbs out of the checkout, "
                    <> "a directory, one git does not track that has no change, an unmerged one, one whose removal "
                    <> "is staged while a file is at its path (after git rm --cached), and one half of a rename "
                    <> "whose other half is not named. A named path whose work tree equals HEAD is listed as "
                    <> "unchanged; when every one is, nothing is written. Then it stages the untracked named "
                    <> "paths, commits the named paths alone (git commit --only, each path taken as itself, the "
                    <> "repository's hooks run) and reads the commit back: the paths it changes, its message "
                    <> "checked for the terms again, and the paths still staged for other paths, listed under a "
                    <> "WARN line. Prints OK with the commit's sha, its path count and its subject, then the paths, "
                    <> "each from the checkout root (the rename stop's other half prints as typed from here). When "
                    <> "git declines (a hook failed, or git refused), it prints git's output, which says why, and "
                    <> "the paths it staged, which stay staged. No profile is needed: the terms come from every "
                    <> "profile on the machine, and --profile selects nothing here."
            , exits = commitExitHelp
            , requests = commitRequests
            , stateFiles = "none"
            , start = CommitLine {messageFile = Nothing, paths = []}
            , flags =
                [ valued
                    ["message-file"]
                    "FILE"
                    ( "The file holding the commit message, as UTF-8, at the path given (relative to the current "
                        <> "directory)"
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
-- 'AgentSessionTools.Commit.Types.commitRefusalExit' range over. Exit 5
-- is also 'AgentSessionTools.Commit.Types.commitErrorExit's for a commit
-- that landed and could not be read back; 2 is a message file not there,
-- and 6 a read git could not make.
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
        , "committed, but the commit does not hold exactly the named paths with a change, a committed path is "
            <> "staged again, or its message holds a private term; or git made the commit and it could not be "
            <> "read back"
        )
    ]
