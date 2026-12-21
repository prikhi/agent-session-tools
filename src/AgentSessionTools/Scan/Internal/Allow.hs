{- | What the allow entries of the profile in use decide: the paths they
name that git does not track, which stop the scan
('untrackedAllowPaths'), and which hits no entry allows, with the count
each entry allowed ('allowHits'). Pure; the hits and the results are
types of "AgentSessionTools.Scan.Types".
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
import AgentSessionTools.Private (isHeld, matchesAlike)
import AgentSessionTools.Profile (AllowEntry (..))
import AgentSessionTools.Scan.Types
    ( AllowedHits (..)
    , PrivateTermHit (..)
    , UntrackedAllowPath (..)
    , matchableFile
    )


-- | Every path of the allow entries that git does not track, with its
-- entry's term, in the entries' order, as the Left; Right when every
-- path is tracked. A path counts as tracked only when it is spelled as
-- git names it, relative to the checkout root: no glob, no @./@, and no
-- directory (git tracks files only). From one entry naming @a.cabal@ and
-- @gone.txt@, with only @a.cabal@ tracked, the Left holds @gone.txt@
-- alone, with that entry's term.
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


-- | The hits no allow entry allows, in their order, and each entry with
-- the count it allowed. An entry allows a hit when the hit's term
-- matches the entry's term alike ('matchesAlike': the same case-folded
-- text, and both or neither matching only at a word's end) and the hit
-- sits in a file the entry names ('matchableFile'). Alike, since the
-- hit's term may be another profile's spelling. A hit two entries allow
-- counts for the first. A hit of a term built into the tool ('isHeld':
-- @heldTerms@, not read from any profile) is never allowed, whatever
-- the entries. Nor is a hit in a line whose file git quoted in the
-- @+++@ header: the hit's file then begins with a double quote and holds
-- escapes, so it is not the file's path, and no entry can name it
-- ('matchableFile'). From the hits of @me@ in @a.cabal@ and in a commit
-- message, with one entry allowing @me@ in @a.cabal@, it is the commit
-- message's hit, and that entry with 1.
allowHits :: [AllowEntry] -> [PrivateTermHit] -> ([PrivateTermHit], [AllowedHits])
allowHits entries found =
    ( [hit | (hit, Nothing) <- judged]
    , [ AllowedHits
            { term = entry.term
            , paths = entry.paths
            , hitsAllowed =
                length [() | (_, Just allowingPosition) <- judged, allowingPosition == position]
            }
      | (position, entry) <- numbered
      ]
    )
  where
    numbered = zip [0 :: Int ..] entries
    judged = [(hit, firstAllowing hit) | hit <- found]
    -- The position of the first entry that allows the hit; none for a
    -- term built into the tool, whatever the entries say.
    firstAllowing hit
        | isHeld hit.term = Nothing
        | otherwise = listToMaybe [position | (position, entry) <- numbered, allows entry hit]
    allows entry hit =
        matchesAlike entry.term hit.term
            && maybe False (`elem` entry.paths) (matchableFile hit.site)
