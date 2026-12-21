{- | What the allow entries of the profile in use decide: the paths they
name that are not tracked files the scan reads, which stop the scan
('allowPathsNotFiles'), and which hits no entry allows, with the count
each entry allowed ('allowHits'). Pure; the hits and the results are
types of "AgentSessionTools.Scan.Types".
-}
module AgentSessionTools.Scan.Internal.Allow
    ( allowPathsNotFiles
    , allowHits
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (listToMaybe)

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Git (TrackedFile (..), allowEntryMayName)
import AgentSessionTools.Private (isHeld, matchesAlike)
import AgentSessionTools.Profile (AllowEntry (..))
import AgentSessionTools.Scan.Types
    ( AllowPathNotAFile (..)
    , AllowedHits (..)
    , PrivateTermHit (..)
    , matchableFile
    )


-- | Every path of the allow entries that is not a tracked file the scan
-- reads, with its entry's term and what git tracks there, in the
-- entries' order, as the Left; Right when every path is such a file. A
-- path is one only when it is spelled as git names it, relative to the
-- checkout root: no glob, no @./@, and no directory. A tracked symbolic
-- link's path is one ('allowEntryMayName'): a commit that adds a link
-- puts the link's target in an added line under the link's path, which
-- the scan reports, so an entry naming the link allows that hit; the
-- link's content on disk is not scanned. A submodule's path is not one:
-- git tracks a submodule as one gitlink entry at its directory path
-- (@gitsubmodules(7)@), its only added line is @Subproject commit
-- <sha>@, and the scan reads no file in it, so an entry naming one
-- could allow nothing. From one entry naming @a.cabal@ and @gone.txt@,
-- with only @a.cabal@ tracked, the Left holds @gone.txt@ alone, with
-- that entry's term and Nothing tracked there.
allowPathsNotFiles :: [AllowEntry] -> [TrackedFile] -> Either (NonEmpty AllowPathNotAFile) ()
allowPathsNotFiles entries files = maybe (Right ()) Left $ NE.nonEmpty notFiles
  where
    kinds = Map.fromList [(file.path, file.kind) | file <- files]
    notFiles =
        [ AllowPathNotAFile {term = entry.term, path, kind}
        | entry <- entries
        , path <- NE.toList entry.paths
        , let kind = Map.lookup path kinds
        , not $ maybe False allowEntryMayName kind
        ]


-- | The hits no allow entry allows, in their order, and each entry with
-- the count it allowed. An entry allows a hit when the hit's term
-- matches the entry's term alike ('matchesAlike': the same case-folded
-- text, and both or neither matching only at a word's end) and the hit
-- sits in a file the entry names ('matchableFile'). The match is alike
-- because the hit's term may be another profile's spelling. A hit two
-- entries allow counts for the first. A hit of a term built into the
-- tool, read from no profile ('isHeld'), is never allowed, whatever the
-- entries. The tool has two such terms, and it refuses them everywhere:
-- in a posted text and in the tree. Nor is a hit in a line whose file
-- git quoted in the @+++@ header (a name holding a double quote, a
-- backslash or an ASCII control character; 'matchableFile'). The hit's
-- @file@ field then holds git's quoted spelling, a leading double quote
-- and escapes; that is not the tracked path, so no entry can name it.
-- From the hits of @me@ in @a.cabal@ and in a commit message, with one
-- entry allowing @me@ in @a.cabal@, it is the commit message's hit, and
-- that entry with 1.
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
