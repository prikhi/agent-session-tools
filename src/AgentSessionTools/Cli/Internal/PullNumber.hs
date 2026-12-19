{- | The @N@ argument every pull request command takes: a pull number
from the command line through 'readDecimal' (which refuses a sign, a
space, a letter and a number past 'Int'), then 'parsePullNumber' (1 or
more); the argument that reads it into a command's line, and the check
that it was given, in the parser's words, which name @N@. A dash-led @N@
such as @-1@ reaches them only after @--@, since cmdargs reads a
dash-led word as a flag first. Shared by @threads@ and the @checks@
commands.
-}
module AgentSessionTools.Cli.Internal.PullNumber
    ( parsePullNumberRaw
    , numberArgument
    , numberOf
    ) where

import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Parse)
import AgentSessionTools.GitHub.Types (PullNumber, parsePullNumber)
import AgentSessionTools.Text (readDecimal)


-- | A pull number from the command line: decimal digits through
-- 'readDecimal', then 'parsePullNumber'; refused in the parser's words,
-- which name @N@ and carry the value. From @7@ it is pull request 7;
-- @0@, @x@ and @-1@ after @--@ are refused.
parsePullNumberRaw :: Parse PullNumber
parsePullNumberRaw raw = case readDecimal (T.pack raw) >>= parsePullNumber of
    Just number -> Right number
    Nothing -> Left $ "N is a pull request's number, 1 or more, not " <> raw


-- | @N@, through 'parsePullNumberRaw', set into the command's line by
-- the function given. Not required at cmdargs' level: cmdargs checks a
-- required argument before it honours @--help@, and in its own words;
-- 'numberOf' requires it at the line's end instead.
numberArgument :: (PullNumber -> b -> b) -> Arg b
numberArgument set =
    Arg
        { argValue = \raw line -> (`set` line) <$> parsePullNumberRaw raw
        , argType = "N"
        , argRequire = False
        }


-- | The number once read, which every pull request command needs.
numberOf :: Maybe PullNumber -> Either String PullNumber
numberOf = maybe (Left "give N, the pull request's number") Right
