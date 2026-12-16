{- | What the command line says, as types: the command, and the options
every command shares. "AgentSessionTools.Cli" parses into them; the
wiring modules read them.
-}
module AgentSessionTools.Cli.Types
    ( Invocation (..)
    , Shared (..)
    , Command (..)
    , Parsed (..)
    , UsageError (..)
    ) where

import AgentSessionTools.Profile (ProfileName)


-- | What to run, and the options every command shares.
data Invocation = Invocation
    { shared :: Shared
    , command :: Command
    }
    deriving stock (Eq, Show)


-- | The options every command takes.
data Shared = Shared
    { profile :: Maybe ProfileName
    -- ^ @--profile NAME@: this profile, instead of the one the
    -- checkout's origin picks.
    , json :: Bool
    -- ^ @--json@: the typed report as JSON instead of text.
    }
    deriving stock (Eq, Show)


-- | The commands.
data Command
    = -- | Whether this machine can run the tool here, one line per check.
      Doctor
    | -- | The private-terms scan over the working tree and the commits
      -- since the merge base.
      Scan
    deriving stock (Eq, Show, Bounded, Enum)


-- | The outcome of parsing: run, or print help or the version and stop.
data Parsed
    = Run Invocation
    | ShowText String
    deriving stock (Eq, Show)


-- | A command line that does not parse: the command's words so far, and
-- the problem, which names the flag or argument at fault.
data UsageError = UsageError
    { commandWords :: [String]
    , problem :: String
    }
    deriving stock (Eq, Show)
