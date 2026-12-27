{- | The mutants file: its parse from TOML ('parseMutantsFile', over
toml-parser's @ParseTable@, the library that owns the profile's parse
too) and its text from mutants ('renderMutantsFile', which writes the
survivors file in the same form). Pure. The form, an array of tables:

> [[mutant]]
> name = "guard-dropped"
> file = "src/AgentSessionTools/Mutate/Internal/Apply.hs"
> from = "| T.null from = 0"
> to = "| T.null from = 1"
>
> [[mutant]]
> name = "limit-one-run"
> file = "src/AgentSessionTools/Mutate/Internal/Limit.hs"
> from = '''
> unmutatedMultiple = 3
> '''
> to = '''
> unmutatedMultiple = 1
> '''
> arguments = ["--test-options=-p Limit"]
> repeats = 3

parses to two mutants: @guard-dropped@ over its file with
@| T.null from = 0@ to @| T.null from = 1@ (a code line of that file,
there once), no arguments, one run; and @limit-one-run@ over its file
with the two one-line texts, each the line and one newline, as a
literal multi-line string carries them once the newline after its
opening quotes is trimmed, one argument and three runs.
-}
module AgentSessionTools.Mutate.Internal.File
    ( parseMutantsFile
    , renderMutantsFile
    ) where

import Data.Char (isControl, ord)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Numeric (showHex)
import Toml (Result (..), decode)
import Toml.Schema (FromValue (..), Matcher, ParseTable, Value' (..), listOf, optKeyOf, parseTableFromValue, reqKeyOf)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Mutate.Types
    ( Mutant (..)
    , MutantName (..)
    , MutantsFile (..)
    , Repeats (unRepeats)
    , parseMutantName
    , parseRepeats
    , repeatsOnce
    )


-- | A mutants file from its text: one or more @[[mutant]]@ tables, each
-- with @name@ ('parseMutantName'), @file@ (a path, not empty), @from@
-- and @to@ (any text), and the optional @arguments@ (a list of strings,
-- none when absent) and @repeats@ ('parseRepeats', one when absent). A
-- missing required key, an unknown key and a value that breaks its rule
-- are faults of the parse, each reported with toml-parser's own line
-- naming the key, several joined by @; @; a file with no @[[mutant]]@
-- table at all is a fault reported in the tool's own line.
parseMutantsFile :: Text -> Either Text MutantsFile
parseMutantsFile text = case decode text of
    Failure problems -> Left $ problemsOf problems
    Success [] (held :: MutantsFileToml) ->
        maybe (Left noTable) (Right . MutantsFile) $ NE.nonEmpty held.unMutantsFileToml
    Success warnings _ -> Left $ problemsOf warnings
  where
    noTable = "give one [[mutant]] table or more, not none"
    problemsOf = fromMaybe "the file does not parse" . nonEmptyJoined . map T.pack
    nonEmptyJoined [] = Nothing
    nonEmptyJoined lines' = Just $ T.intercalate "; " lines'


-- | The file's decoder, holding the mutants in the file's order; the
-- domain types stay free of TOML instances.
newtype MutantsFileToml = MutantsFileToml {unMutantsFileToml :: [Mutant]}


-- | The whole file: the @mutant@ array of tables.
instance FromValue MutantsFileToml where
    fromValue = parseTableFromValue $ MutantsFileToml <$> reqKeyOf "mutant" tables
      where
        tables = listOf $ \_ -> parseTableFromValue mutantTable


-- | One @[[mutant]]@ table.
mutantTable :: ParseTable l Mutant
mutantTable = do
    name <- reqKeyOf "name" $ validated "name" parseMutantName
    file <- reqKeyOf "file" $ validated "file" path
    from <- reqKeyOf "from" fromValue
    to <- reqKeyOf "to" fromValue
    arguments <- fromMaybe [] <$> optKeyOf "arguments" fromValue
    repeats <- fromMaybe repeatsOnce <$> optKeyOf "repeats" (whole "repeats" parseRepeats)
    pure Mutant {name, file, from, to, arguments, repeats}


-- | A text value through a validating parser; the error names the key.
validated :: Text -> (Text -> Either Text a) -> Value' l -> Matcher l a
validated key parse value = fromValue value >>= refusing key . parse


-- | A whole number through a validating parser; the error names the key.
whole :: Text -> (Integer -> Either Text a) -> Value' l -> Matcher l a
whole key parse value = fromValue value >>= refusing key . parse


-- | Fail the match with the key named.
refusing :: Text -> Either Text a -> Matcher l a
refusing key = either (fail . T.unpack . ((key <> ": ") <>)) pure


-- | A path as written, checked non-empty.
path :: Text -> Either Text FilePath
path raw
    | T.null raw = Left "give a path, not an empty one"
    | otherwise = Right $ T.unpack raw


-- | The mutants file as text: one @[[mutant]]@ table per mutant, in
-- order, every text a TOML basic string (its backslashes and quotes
-- escaped, a control character as its escape, so any text round-trips
-- through 'parseMutantsFile'), @arguments@ written when there are any
-- and @repeats@ when it is more than one. From one mutant @m@ over @f@
-- with @a@ to @b@ the text is @[[mutant]]@, @name = "m"@, @file = "f"@,
-- @from = "a"@ and @to = "b"@, each on its line.
renderMutantsFile :: MutantsFile -> Text
renderMutantsFile held = T.intercalate "\n" $ map table $ NE.toList held.unMutantsFile
  where
    table mutant =
        T.unlines $
            [ "[[mutant]]"
            , "name = " <> basicString mutant.name.unMutantName
            , "file = " <> basicString (T.pack mutant.file)
            , "from = " <> basicString mutant.from
            , "to = " <> basicString mutant.to
            ]
                <> ["arguments = [" <> arguments <> "]" | not (null mutant.arguments)]
                <> ["repeats = " <> T.pack (show mutant.repeats.unRepeats) | mutant.repeats.unRepeats > 1]
      where
        arguments = T.intercalate ", " $ map basicString mutant.arguments


-- | A text as a TOML basic string (the TOML specification, "String",
-- basic strings): in double quotes, a backslash and a double quote each
-- escaped, a tab, a line feed and a carriage return as @\\t@, @\\n@ and
-- @\\r@, any other control character as @\\uXXXX@. From @a"b\\c@ it is
-- @"a\\"b\\\\c"@.
basicString :: Text -> Text
basicString text = "\"" <> T.concatMap escaped text <> "\""
  where
    escaped = \case
        '\\' -> "\\\\"
        '"' -> "\\\""
        '\t' -> "\\t"
        '\n' -> "\\n"
        '\r' -> "\\r"
        character
            | isControl character -> T.pack $ "\\u" <> replicate (4 - length hex) '0' <> hex
            | otherwise -> T.singleton character
          where
            hex = showHex (ord character) ""
