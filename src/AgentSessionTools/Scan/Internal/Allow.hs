{- | What the allow entries of the profile in use decide: the paths they
name that git does not track, which stop the scan
('untrackedAllowPaths'), and which hits an entry lets stand, with each
entry's count ('allowHits'). Pure; the scan that calls both is
"AgentSessionTools.Scan".
-}
module AgentSessionTools.Scan.Internal.Allow
    ( untrackedAllowPaths
    , allowHits
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (listToMaybe)

import Data.List.NonEmpty qualified as NE
import Data.Set qualified as Set

import AgentSessionTools.Git (TrackedFile (..))
import AgentSessionTools.Private (matchesAlike)
import AgentSessionTools.Profile (AllowEntry (..))
import AgentSessionTools.Scan.Types (AllowedHits (..), PrivateTermHit (..), UntrackedAllowPath (..), siteFile)


-- | Every path of the allow entries that git does not track, with its
-- entry's term, in the entries' order, as the Left; Right when every
-- path is tracked. From one entry naming @a.cabal@ and @gone.txt@ over
-- the tracked @a.cabal@ it is @gone.txt@ with that entry's term.
untrackedAllowPaths :: [AllowEntry] -> [TrackedFile] -> Either (NonEmpty UntrackedAllowPath) ()
untrackedAllowPaths entries files = maybe (Right ()) Left $ NE.nonEmpty untracked
  where
    tracked = Set.fromList $ map (.path) files
    untracked =
        [ UntrackedAllowPath {term = entry.term, path}
        | entry <- entries
        , path <- NE.toList entry.paths
        , not $ Set.member path tracked
        ]


-- | The hits no allow entry lets stand, in their order, and each entry
-- with the count it let stand. An entry lets a hit stand when the hit's
-- term matches the entry's alike ('matchesAlike': another profile may
-- spell it in another case) and the hit sits in a file the entry names;
-- a hit two entries allow counts for the first. From the hits of @me@ in
-- @a.cabal@ and in a commit message, with one entry allowing @me@ in
-- @a.cabal@, it is the commit message's hit, and that entry with 1.
allowHits :: [AllowEntry] -> [PrivateTermHit] -> ([PrivateTermHit], [AllowedHits])
allowHits entries found =
    ( [hit | (hit, Nothing) <- judged]
    , [ AllowedHits
            { term = entry.term
            , paths = entry.paths
            , hitsAllowed = length [() | (_, Just allowing) <- judged, allowing == position]
            }
      | (position, entry) <- numbered
      ]
    )
  where
    numbered = zip [0 :: Int ..] entries
    judged = [(hit, listToMaybe [position | (position, entry) <- numbered, allows entry hit]) | hit <- found]
    allows entry hit = matchesAlike entry.term hit.term && maybe False (`elem` entry.paths) (siteFile hit.site)
