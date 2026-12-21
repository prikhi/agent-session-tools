{- | What the allow entries of the profile in use decide: the paths they
name that git does not track, which stop the scan
('untrackedAllowPaths'), and which hits no entry lets stand, with the
count each entry let stand ('allowHits'). Pure; the types they read and
return are "AgentSessionTools.Scan.Types".
-}
module AgentSessionTools.Scan.Internal.Allow
    ( untrackedAllowPaths
    , allowHits
    ) where

import Data.List (isPrefixOf)
import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (listToMaybe)

import Data.List.NonEmpty qualified as NE
import Data.Set qualified as Set

import AgentSessionTools.Git (TrackedFile (..))
import AgentSessionTools.Private (heldTerms, matchesAlike)
import AgentSessionTools.Profile (AllowEntry (..))
import AgentSessionTools.Scan.Types
    ( AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , PrivateTermHit (..)
    , UntrackedAllowPath (..)
    , siteFile
    )


-- | Every path of the allow entries that git does not track, with its
-- entry's term, in the entries' order, as the Left; Right when every
-- path is tracked. A path counts as tracked only when it is spelled as
-- git names it, relative to the checkout root: no glob, no @./@, and a
-- directory is no tracked file. From one entry naming @a.cabal@ and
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


-- | The hits no allow entry lets stand, in their order, and each entry
-- with the count it let stand. An entry lets a hit stand when the hit's
-- term matches the entry's term alike ('matchesAlike': the same
-- case-folded text and the same word end, since the hit's term may be
-- another profile's spelling) and the hit sits in a file the entry
-- names; a hit two entries allow counts for the first. A hit of a term
-- held in code ('heldTerms') is never let stand, whatever the entries.
-- Nor is a hit in a line added under a @+++@ header git quoted (the
-- header begins with a double quote): an entry naming that text names
-- another file. From the hits of @me@ in @a.cabal@ and in a commit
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
    -- The position of the first entry that lets the hit stand; none for
    -- a term held in code, whatever the entries say.
    firstAllowing hit
        | any (matchesAlike hit.term) heldTerms = Nothing
        | otherwise = listToMaybe [position | (position, entry) <- numbered, allows entry hit]
    allows entry hit =
        matchesAlike entry.term hit.term
            && maybe False (`elem` entry.paths) (matchableFile hit.site)
    -- The file an entry can name: a tracked file's path, or the file a
    -- commit added the line to unless git quoted its +++ header (the
    -- text begins with a double quote, since git quotes a path holding
    -- one); a commit message is in no file.
    matchableFile = \case
        InAddedLine inLine | "\"" `isPrefixOf` inLine.file -> Nothing
        site -> siteFile site
