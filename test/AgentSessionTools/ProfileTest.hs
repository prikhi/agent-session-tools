{- | The profile file: the example parses to every key's typed value, the
smallest profile parses, and each rule refuses what it should with the
file otherwise valid (the positive control); the @[census]@ table's
optional keys and its absolute root; the @[diagram]@ table's optional
renderer and its key list; the origin match in the three
spellings; the profiles directory read through the fake disk.
-}
module AgentSessionTools.ProfileTest
    ( tests
    ) where

import Data.Foldable (for_)
import Data.Text (Text)
import Effectful (runPureEff)
import GHC.Stack (HasCallStack)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii, assertRight)
import AgentSessionTools.Build (branch, login, repository)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Fake (World (..), emptyWorld, runFake, runFilesFake)
import AgentSessionTools.Files (FileProblem (..))
import AgentSessionTools.GitHub.Types (Repository (..), RepositoryName (..), Seconds (..))
import AgentSessionTools.Private (heldTerms, renderTerm)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile
    ( AllowEntry (..)
    , CensusProfile (..)
    , ChecksProfile (..)
    , Definition (..)
    , DiagramProfile (..)
    , EvalProfile (..)
    , GateProfile (..)
    , LogDir (..)
    , ModelName (..)
    , ModelPrices (..)
    , MutateProfile (..)
    , NotesRoot (..)
    , OriginHasNoProfileData (..)
    , Price (unPrice)
    , PrivateProfile (..)
    , Procedure (..)
    , ProcedureName (..)
    , Profile (..)
    , ProfileEntry (..)
    , ProfileError (..)
    , ProfileInvalidData (..)
    , ProfileName (..)
    , ProfileNotFoundData (..)
    , ProfileTableAbsentData (..)
    , ProfileUnreadableData (..)
    , ProfilesUnlistedData (..)
    , ProjectsDir (..)
    , Puppeteer (..)
    , RecentRuns (..)
    , RepositoryProfile (..)
    , ScratchProfile (..)
    , TranscriptProfile (..)
    , WatchProfile (..)
    , defaultRenderer
    , describeProfileError
    , diagramKeys
    , gateKeys
    , groupedPattern
    , initDirectiveText
    , literalPattern
    , mutateKeys
    , originRepository
    , parseGroupedPattern
    , parseLogDir
    , parseNotesRoot
    , parsePattern
    , parsePrice
    , parseProfile
    , patternGroup
    , patternMatchStart
    , patternMatches
    , patternSource
    , profileErrorExit
    , profileForOrigin
    , profileNamed
    , readProfiles
    )
import AgentSessionTools.RulePaths (parseRulePath, renderRulePath)
import AgentSessionTools.ScratchFiles (parseScratchPattern, renderScratchPattern)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Profile"
        [ testCase "the example profile parses to every key's value" $ do
            profile <- assertRight . parseProfile =<< T.readFile "profiles/example.toml"
            (profile.repository.origin, profile.repository.defaultBase) @?= (repository, Just $ branch "master")
            fmap (map renderRulePath) profile.repository.rulePaths @?= Just ["AGENTS.md", "docs/agents/"]
            fmap (map definitionSources) profile.repository.definitions @?= Just [("\\.hs$", "^[a-z][A-Za-z0-9_']* ::")]
            profile.watch
                @?= Just
                    WatchProfile
                        { bots = [login "example-bot[bot]"]
                        , pollSeconds = Seconds 60
                        , boundSeconds = Seconds 540
                        }
            fmap (.recentRuns) profile.checks @?= Just (RecentRuns 5)
            fmap (.setupSteps) profile.checks @?= Just []
            profile.gate
                @?= Just GateProfile {logDir = LogDir "/tmp", pollSeconds = Seconds 15, boundSeconds = Seconds 540}
            fmap (.projectsDir) profile.transcript @?= Just (ProjectsDir "/srv/example/.claude/projects")
            fmap (Map.toList . (.prices)) profile.transcript
                @?= Just [(ModelName "claude-fable-5-1", ModelPrices zero zero zero zero)]
            fmap (.notesRoot) profile.census @?= Just (NotesRoot "/srv/example/notes")
            fmap
                (map (\(key, row) -> (key, patternSource row.commandPattern, row.logic)) . Map.toList . (.procedures))
                profile.census
                @?= Just [(ProcedureName "make-check", "(^|[;&| ])make check", "Makefile")]
            fmap (map patternSource . (.skipDirs)) profile.census @?= Just ["^node_modules$", "snapshot"]
            fmap (.suite) profile.mutate @?= Just (Argv "cabal" ["test"])
            fmap (patternSource . groupedPattern . (.failedTest)) profile.mutate
                @?= Just "^[[:space:]]+(.*[^[:space:]]):[[:space:]]+FAIL( \\([0-9.]+s\\))?$"
            fmap (.marker) profile.eval @?= Just "-- $> hspec spec"
            fmap (.wait) profile.eval @?= Just (Argv "cabal" ["test"])
            fmap (.firstPath) profile.eval @?= Just "cabal test"
            fmap (.renderer) profile.diagram @?= Just (Argv "nix" ["shell", "nixpkgs#mermaid-cli", "-c", "mmdc"])
            fmap (initDirectiveText . (.initLine)) profile.diagram @?= Just "%%{init: {\"theme\": \"neutral\"}}%%"
            fmap (.puppeteer) profile.diagram
                @?= Just
                    Puppeteer
                        { headless = "new"
                        , args = ["--no-sandbox", "--password-store=basic", "--use-mock-keychain"]
                        }
            fmap (map renderTerm . (.terms)) profile.private @?= Just []
            fmap (length . (.allow)) profile.private @?= Just 0
            fmap (map renderScratchPattern . (.patterns)) profile.scratch
                @?= Just ["msg*.txt", "*.patch", "review.diff"]
        , testCase "the smallest profile is [repository] with origin; every other table is absent, the default base too" $ do
            profile <- assertRight $ parseProfile minimal
            profile.repository
                @?= RepositoryProfile
                    { origin = repository
                    , defaultBase = Nothing
                    , rulePaths = Nothing
                    , definitions = Nothing
                    }
            (profile.watch, profile.checks, profile.gate, profile.transcript) @?= (Nothing, Nothing, Nothing, Nothing)
            (profile.census, profile.eval, profile.diagram, profile.private) @?= (Nothing, Nothing, Nothing, Nothing)
            (profile.scratch, profile.mutate) @?= (Nothing, Nothing)
        , testCase
            ( "[scratch] requires patterns, a list that may be empty; an empty pattern, one holding /, and an"
                <> " unclosed bracket are refused by key, and the pattern parser names each fault, the unclosed"
                <> " bracket in the glob library's words"
            )
            $ do
                empty <- assertRight $ parseProfile $ withTable "[scratch]\npatterns = []\n"
                fmap (.patterns) empty.scratch @?= Just []
                refusedWith "patterns" $ withTable "[scratch]\n"
                refusedWith "patterns" $ withTable "[scratch]\npatterns = [\"\"]\n"
                refusedWith "patterns" $ withTable "[scratch]\npatterns = [\"docs/msg.txt\"]\n"
                refusedWith "patterns" $ withTable "[scratch]\npatterns = [\"msg[0-9.txt\"]\n"
                assertContains "unclosed [] in pattern" =<< assertLeft (parseScratchPattern "[")
                assertContains "holds no /" =<< assertLeft (parseScratchPattern "a/b")
                assertContains "not an empty one" =<< assertLeft (parseScratchPattern "")
        , testCase
            ( "[repository] rule-paths: a path or a directory (a closing /); empty, absolute, ./x, a//b, a/./b and"
                <> " ../x refused by key; definitions: files and pattern regexes, both required"
            )
            $ do
                listed <- assertRight $ parseProfile $ minimal <> "rule-paths = [\"AGENTS.md\", \"docs/\", \"a/b\"]\n"
                assertEqual
                    "each entry kept as written, a directory with its slash"
                    (Just ["AGENTS.md", "docs/", "a/b"])
                    (fmap (map renderRulePath) listed.repository.rulePaths)
                none <- assertRight $ parseProfile $ minimal <> "rule-paths = []\n"
                assertEqual "an empty list: a check naming nothing" (Just 0) (fmap length none.repository.rulePaths)
                for_ ["", "/abs", "./x", "a//b", "a/./b", "../x", "a/..", "docs//"] $ \bad ->
                    refusedWith "rule-paths" $ minimal <> "rule-paths = [\"" <> bad <> "\"]\n"
                assertContains "no leading /" =<< assertLeft (parseRulePath "/abs")
                assertContains "no empty, . or .. component" =<< assertLeft (parseRulePath "a//b")
                assertContains "not an empty one" =<< assertLeft (parseRulePath "")
                entries <-
                    assertRight $ parseProfile $ minimal <> "definitions = [{ files = \"[.]hs$\", pattern = \"::\" }]\n"
                assertEqual
                    "an entry's two regexes, as written"
                    (Just [("[.]hs$", "::")])
                    (fmap (map definitionSources) entries.repository.definitions)
                refusedWith "files" $ minimal <> "definitions = [{ pattern = \"::\" }]\n"
                refusedWith "pattern" $ minimal <> "definitions = [{ files = \"x\" }]\n"
                refusedWith "pattern" $ minimal <> "definitions = [{ files = \"x\", pattern = \"(\" }]\n"
        , testCase "a wrong type, an unknown key, an unknown table and a missing required key are refused by name" $ do
            refusedWith "poll-seconds" $ withTable "[watch]\nbots = []\npoll-seconds = \"60\"\nbound-seconds = 540\n"
            refusedWith "typo" $ minimal <> "typo = 1\n"
            refusedWith "extra" $ minimal <> "[extra]\nkey = 1\n"
            refusedWith "bots" $ withTable "[watch]\npoll-seconds = 60\nbound-seconds = 540\n"
            refusedWith "origin" "[repository]\ndefault-base = \"main\"\n"
            refusedWith "repository" "[watch]\nbots = []\npoll-seconds = 60\nbound-seconds = 540\n"
        , testCase
            "each rule refuses its value by key: origin, branch, login, seconds, bound, count, price, regex, term, argv"
            $ do
                refusedWith "origin" "[repository]\norigin = \"nope\"\n"
                refusedWith "default-base" $ minimal <> "default-base = \"two words\"\n"
                refusedWith "bots" $ withTable "[watch]\nbots = [\"a b\"]\npoll-seconds = 60\nbound-seconds = 540\n"
                refusedWith "poll-seconds" $ withTable "[watch]\nbots = []\npoll-seconds = 0\nbound-seconds = 540\n"
                refusedWith "bound-seconds" $ withTable "[watch]\nbots = []\npoll-seconds = 60\nbound-seconds = 600\n"
                refusedWith "recent-runs" $ withTable "[checks]\nrecent-runs = -1\n"
                refusedWith "input" $
                    withTable
                        (transcriptWith "m = { input = -1, cache-write = 0, cache-read = 0, output = 0 }\n")
                refusedWith "setup-steps" $ withTable "[checks]\nrecent-runs = 1\nsetup-steps = [\"(\"]\n"
                refusedWith "terms" $ withTable "[private]\nterms = [\"\"]\n"
                refusedWith "wait" $ withTable "[eval]\nmarker = \"m\"\nwait = []\nfirst-path = \"f\"\n"
                refusedWith "log-dir" $ withTable "[gate]\nlog-dir = \"\"\npoll-seconds = 15\nbound-seconds = 540\n"
                refusedWith "log-dir" $ withTable "[gate]\nlog-dir = \"logs\"\npoll-seconds = 15\nbound-seconds = 540\n"
                refusedWith "bound-seconds" $
                    withTable "[gate]\nlog-dir = \"/tmp\"\npoll-seconds = 15\nbound-seconds = 600\n"
        , testCase "[mutate] requires suite, an argv, and failed-test, a regex with a group; each refused by key" $ do
            table <-
                assertRight $
                    parseProfile $
                        withTable "[mutate]\nsuite = [\"make\", \"check\"]\nfailed-test = \"^ +(.*): FAIL\"\n"
            grouped <- assertRight $ parseGroupedPattern "^ +(.*): FAIL"
            table.mutate @?= Just MutateProfile {suite = Argv "make" ["check"], failedTest = grouped}
            refusedWith "suite" $ withTable "[mutate]\nsuite = []\nfailed-test = \"(x)\"\n"
            refusedWith "suite" $ withTable "[mutate]\nfailed-test = \"(x)\"\n"
            refusedWith "failed-test" $ withTable "[mutate]\nsuite = [\"make\"]\nfailed-test = \"(\"\n"
            refusedWith "failed-test" $ withTable "[mutate]\nsuite = [\"make\"]\n"
            refusedWith "failed-test: give a regex with a group" $
                withTable "[mutate]\nsuite = [\"make\"]\nfailed-test = \"FAIL\"\n"
        , testCase
            ( "mutateKeys and gateKeys are the tables' keys in the example's order, and a missing key's refusal"
                <> " names a key of the list"
            )
            $ do
                mutateKeys @?= ["suite", "failed-test"]
                gateKeys @?= ["log-dir", "poll-seconds", "bound-seconds"]
                for_ mutateKeys $ \key -> refusedWith key $ withTable $ "[mutate]\n" <> mutateWithout key
                for_ gateKeys $ \key -> refusedWith key $ withTable $ "[gate]\n" <> gateWithout key
        , testCase
            ( "diagramKeys are [diagram]'s keys in the example's order; renderer is optional, mmdc with no argument"
                <> " when absent, an empty one refused; init and puppeteer are required, each refused by key when"
                <> " missing"
            )
            $ do
                diagramKeys @?= ["renderer", "init", "puppeteer"]
                let rest = diagramWithout "renderer"
                bare <- assertRight $ parseProfile $ withTable $ "[diagram]\n" <> rest
                assertEqual "the renderer's default is the block's mmdc on the PATH" (Argv "mmdc" []) defaultRenderer
                assertEqual "an absent renderer key reads as defaultRenderer" (Just defaultRenderer) $
                    fmap (.renderer) bare.diagram
                given <- assertRight $ parseProfile $ withTable $ "[diagram]\nrenderer = [\"r\", \"-q\"]\n" <> rest
                assertEqual "a renderer given is kept as given" (Just $ Argv "r" ["-q"]) $ fmap (.renderer) given.diagram
                refusedWith "renderer" $ withTable $ "[diagram]\nrenderer = []\n" <> rest
                for_ ["init", "puppeteer"] $ \key -> refusedWith key $ withTable $ "[diagram]\n" <> diagramWithout key
        , testCase "an init that is no init directive, a text not starting %%{init:, is refused by key" $ do
            refusedWith "init" $
                withTable "[diagram]\ninit = '{\"theme\": \"dark\"}'\npuppeteer = { headless = \"new\", args = [] }\n"
            refusedWith "init" $
                withTable "[diagram]\ninit = ' %%{init: {}}%%'\npuppeteer = { headless = \"new\", args = [] }\n"
        , testCase
            ( "a grouped pattern's first group at its first match, none with no match; a two-group source parses"
                <> " as grouped; a pattern with no group is refused as a grouped one"
            )
            $ do
                held <- assertRight $ parseGroupedPattern "b(c+)"
                patternGroup held "abccd" @?= Just "cc"
                patternGroup held "aaa" @?= Nothing
                let leafSource = "^[[:space:]]+(.*[^[:space:]]):[[:space:]]+FAIL( \\([0-9.]+s\\))?$"
                twoGroups <- assertRight $ parseGroupedPattern leafSource
                patternGroup twoGroups "  a:   FAIL (0.02s)" @?= Just "a"
                assertContains "a regex with a group" =<< assertLeft (parseGroupedPattern "bc+")
                assertContains "a regex with a group" =<< assertLeft (parseGroupedPattern "FAIL")
                assertContains "not a regex" =<< assertLeft (parseGroupedPattern "(")
        , testCase
            ( "[[private.allow]]: a term spelled as [private] lists it and not built into the tool, one path or"
                <> " more; else refused"
            )
            $ do
                -- "host\\\\b" is Haskell for the TOML string "host\\b", the term host\b.
                let privateWith allowTables =
                        withTable $ "[private]\nterms = [\"me@example.org\", \"host\\\\b\"]\n" <> allowTables
                    entryOf term paths = "[[private.allow]]\nterm = \"" <> term <> "\"\npaths = " <> paths <> "\n"
                profile <-
                    assertRight $
                        parseProfile $
                            privateWith $
                                entryOf "me@example.org" "[\"pkg/a.cabal\", \"b.txt\"]"
                                    <> entryOf "host\\\\b" "[\"c.txt\"]"
                fmap (map (\entry -> (renderTerm entry.term, NE.toList entry.paths)) . (.allow)) profile.private
                    @?= Just [("me@example.org", ["pkg/a.cabal", "b.txt"]), ("host\\b", ["c.txt"])]
                -- A refusal reads "<key>: <reason> in <location>", and the location of this table ends
                -- with the key's own name (`in private.allow[0].paths`), so a bare key would match every
                -- refusal of the table; the cases pass the key with its colon.
                refusedWith "term:" $ privateWith $ entryOf "other@example.org" "[\"a\"]"
                -- Only the letter case differs from the listed spelling: refused by key, and the refusal names the
                -- spelling rule. The scan ignores case, but an entry names its listed term letter for letter.
                refusedWith "term:" $ privateWith $ entryOf "ME@example.org" "[\"a\"]"
                refusedWith "as spelled there" $ privateWith $ entryOf "ME@example.org" "[\"a\"]"
                -- host is not host\b: the word end is part of the term.
                refusedWith "term:" $ privateWith $ entryOf "host" "[\"a\"]"
                refusedWith "paths:" $ privateWith $ entryOf "me@example.org" "[]"
                refusedWith "paths:" $ privateWith $ entryOf "me@example.org" "[\"\"]"
                refusedWith "typo" $ privateWith $ entryOf "me@example.org" "[\"a\"]" <> "typo = 1\n"
                refusedWith "paths" $ privateWith "[[private.allow]]\nterm = \"me@example.org\"\n"
                -- A term built into the tool (the attribution trailer and the attribution line, 'heldTerms',
                -- read from no profile) may be listed in [private] terms; no allow entry may name it, in the
                -- tool's spelling or in other letter case: the parser matches a built-in term ignoring case,
                -- as the scan matches every term. The second case lists and names the term with a \b word
                -- end: that is another term, so the entry is accepted. In the third case the entry names its
                -- listed upper-case spelling letter for letter, so only the built-in rule can refuse it.
                for_ heldTerms $ \heldTerm -> do
                    let held = renderTerm heldTerm
                        heldListed = withTable $ "[private]\nterms = [\"" <> held <> "\"]\n"
                    _ <- assertRight $ parseProfile heldListed
                    refusedWith "built into the tool" $ heldListed <> entryOf held "[\"a\"]"
                    let heldEnd = held <> "\\\\b"
                        heldListedEnd = withTable $ "[private]\nterms = [\"" <> heldEnd <> "\"]\n"
                    _ <- assertRight $ parseProfile $ heldListedEnd <> entryOf heldEnd "[\"a\"]"
                    let heldUpper = T.toUpper held
                        heldListedUpper = withTable $ "[private]\nterms = [\"" <> heldUpper <> "\"]\n"
                    refusedWith "built into the tool" $ heldListedUpper <> entryOf heldUpper "[\"a\"]"
        , testCase "recent-runs is 1 to 100 (one page of runs): 100 is accepted; 0 and 101 are refused by key" $ do
            edge <- assertRight $ parseProfile $ withTable "[checks]\nrecent-runs = 100\n"
            fmap (.recentRuns) edge.checks @?= Just (RecentRuns 100)
            refusedWith "recent-runs" $ withTable "[checks]\nrecent-runs = 0\n"
            refusedWith "recent-runs" $ withTable "[checks]\nrecent-runs = 101\n"
        , testCase "a log dir is an absolute path: /tmp is one; logs, ~/logs and the empty text are refused, named" $ do
            parseLogDir "/tmp" @?= Right (LogDir "/tmp")
            assertContains "absolute" =<< assertLeft (parseLogDir "logs")
            assertContains "absolute" =<< assertLeft (parseLogDir "~/logs")
            assertContains "empty" =<< assertLeft (parseLogDir "")
        , testCase "projects-dir is an absolute path, ~ not expanded: ~/.claude/projects and projects are refused" $ do
            refusedWith "projects-dir" $ withTable $ transcriptAt "~/.claude/projects"
            refusedWith "projects-dir" $ withTable $ transcriptAt "projects"
            refusedWith "projects-dir" $ withTable $ transcriptAt ""
        , testCase "a [transcript] table without its prices table is refused by key; an empty prices table: no row" $ do
            refusedWith "prices" $ withTable "[transcript]\nprojects-dir = \"/p\"\n"
            empty <- assertRight $ parseProfile $ withTable "[transcript]\nprojects-dir = \"/p\"\n[transcript.prices]\n"
            fmap (Map.toList . (.prices)) empty.transcript @?= Just []
        , testCase "notes-root is an absolute path, ~ not expanded: ~/notes, notes and the empty text are refused" $ do
            refusedWith "notes-root" $ withTable "[census]\nnotes-root = \"~/notes\"\n"
            refusedWith "notes-root" $ withTable "[census]\nnotes-root = \"notes\"\n"
            refusedWith "notes-root" $ withTable "[census]\nnotes-root = \"\"\n"
            parseNotesRoot "/n" @?= Right (NotesRoot "/n")
            assertContains "absolute" =<< assertLeft (parseNotesRoot "~/n")
        , testCase
            ( "[census] requires only notes-root: no procedures is no row, no skip-dirs no pattern; a missing "
                <> "notes-root, a bad skip-dirs or pattern, and a missing logic are refused by key"
            )
            $ do
                bare <- assertRight $ parseProfile $ withTable "[census]\nnotes-root = \"/n\"\n"
                fmap (Map.toList . (.procedures)) bare.census @?= Just []
                fmap (.skipDirs) bare.census @?= Just []
                refusedWith "notes-root" $ withTable "[census]\n[census.procedures]\n"
                refusedWith "skip-dirs" $ withTable "[census]\nnotes-root = \"/n\"\nskip-dirs = [\"(\"]\n"
                refusedWith "pattern" $
                    withTable $
                        "[census]\nnotes-root = \"/n\"\n[census.procedures]\n"
                            <> "x = { pattern = \"(\", logic = \"f\" }\n"
                refusedWith "logic" $
                    withTable "[census]\nnotes-root = \"/n\"\n[census.procedures]\nx = { pattern = \"a\" }\n"
        , testCase
            "a literal pattern escapes every special character and matches its text alone; a pattern is case-sensitive"
            $ do
                patternSource (literalPattern "/srv/a.b+c") @?= "/srv/a\\.b\\+c"
                patternSource (literalPattern "x[1]{2}(3)|^$*?\\") @?= "x\\[1\\]\\{2\\}\\(3\\)\\|\\^\\$\\*\\?\\\\"
                let literal = literalPattern "/srv/a.b+c"
                patternMatches literal "ls /srv/a.b+c/run" @?= True
                patternMatches literal "ls /srv/aXb+c/run" @?= False
                patternMatches literal "ls /srv/a.bc/run" @?= False
                -- Every special character, each alone, compiles and matches itself.
                mapM_
                    ( \special ->
                        let one = T.singleton special
                         in assertEqual [special] True $ patternMatches (literalPattern one) one
                    )
                    ("\\^$.|?*+()[]{}" :: String)
                exact <- assertRight $ parsePattern "token"
                patternMatches exact "GH_TOKEN=x" @?= False
                patternMatches exact "token" @?= True
        , testCase "a pattern's first match starts at its character offset from 0; none when it matches nowhere" $ do
            held <- assertRight $ parsePattern "b+"
            patternMatchStart held "aabba" @?= Just 2
            patternMatchStart held "bb" @?= Just 0
            patternMatchStart held "aaa" @?= Nothing
        , testCase "a price may be whole or decimal; a pattern compiles once and matches; a term keeps its text" $ do
            profile <-
                assertRight $
                    parseProfile $
                        withTable
                            ( transcriptWith "m = { input = 3, cache-write = 3.75, cache-read = 0.3, output = 15 }\n"
                                <> "[checks]\nrecent-runs = 2\nsetup-steps = [\"^Checkout\"]\n"
                                <> "[private]\nterms = [\"Secret\\\\b\"]\n"
                            )
            fmap (map prices . Map.elems . (.prices)) profile.transcript @?= Just [(3, 3.75, 0.3, 15)]
            case fmap (.setupSteps) profile.checks of
                Just [step] -> do
                    patternMatches step "Checkout the code" @?= True
                    patternMatches step "Run Checkout" @?= False
                other -> assertFailure $ "expected one setup step, got " <> show other
            fmap (map renderTerm . (.terms)) profile.private @?= Just ["Secret\\b"]
            fmap patternSource (parsePattern "a+") @?= Right "a+"
        , testCase
            "the origin match: ssh, https with and without .git, and ssh:// spellings name the repository; others not"
            $ do
                mapM_
                    (\url -> assertEqual (T.unpack url) (Just repository) $ originRepository url)
                    [ "git@github.com:example-org/example-repo.git"
                    , "https://github.com/example-org/example-repo"
                    , "https://github.com/example-org/example-repo.git"
                    , "https://github.com/example-org/example-repo/"
                    , "ssh://git@github.com/example-org/example-repo.git"
                    ]
                originRepository "https://example.com/example-org/example-repo.git" @?= Nothing
                originRepository "git@github.com:example-repo.git" @?= Nothing
        , testCase "the profile for an origin is the one naming its repository; a named profile by its file's stem" $ do
            example <- assertRight $ parseProfile minimal
            other <- assertRight $ parseProfile $ T.replace "example-repo" "other-repo" minimal
            let entries = [ProfileEntry (ProfileName "other") other, ProfileEntry (ProfileName "example") example]
            fmap (.name) (profileForOrigin "git@github.com:example-org/example-repo.git" entries)
                @?= Just (ProfileName "example")
            fmap (.name) (profileForOrigin "git@github.com:example-org/third-repo.git" entries) @?= Nothing
            fmap (.name) (profileNamed (ProfileName "other") entries) @?= Just (ProfileName "other")
            fmap (.name) (profileNamed (ProfileName "none") entries) @?= Nothing
        , testCase "the directory's top-level .toml files are read in name order, named by stem; others ignored" $ do
            let world =
                    emptyWorld
                        { disk =
                            Map.fromList
                                [ (directory <> "/other.toml", TE.encodeUtf8 $ T.replace "example-repo" "other-repo" minimal)
                                , (directory <> "/example.toml", TE.encodeUtf8 minimal)
                                , (directory <> "/notes.txt", "not a profile")
                                , (directory <> "/nested/deep.toml", "[repository]\norigin = \"nope\"\n")
                                ]
                        }
            entries <- assertRight $ runProfiles world
            map (.name) entries @?= [ProfileName "example", ProfileName "other"]
            map (.profile.repository.origin.name) entries @?= [RepositoryName "example-repo", RepositoryName "other-repo"]
        , testCase "a directory that is not there holds no profiles; a file that does not parse stops the read, named" $ do
            runProfiles emptyWorld @?= Right []
            let files = [(directory <> "/bad.toml", "[repository]\n"), (directory <> "/example.toml", TE.encodeUtf8 minimal)]
            failure <- assertLeft $ runProfiles emptyWorld {disk = Map.fromList files}
            case failure of
                ProfileInvalid invalid -> do
                    invalid.file @?= directory <> "/bad.toml"
                    assertContains "origin" $ T.unlines $ NE.toList invalid.problems
                other -> assertFailure $ "expected ProfileInvalid, got " <> show other
        , testCase "each error's line is ASCII and names the file or directory" $
            mapM_
                ( \(failure, about) -> do
                    let line = describeProfileError failure
                    assertPlainAscii line
                    assertContains about line
                )
                [ (ProfilesUnlisted unlisted, directory')
                , (ProfileUnreadable unreadable, "x.toml")
                , (ProfileInvalid notToml, "origin")
                , (ProfileNotFound notFound, "x.toml")
                , (OriginHasNoProfile noProfile, directory')
                , (ProfileTableAbsent absent, "[gate]")
                ]
        , testCase "every profile error exits 2, a usage or profile error, by enumeration" $
            mapM_
                (\failure -> assertEqual (show failure) UsageError $ profileErrorExit failure)
                [ ProfilesUnlisted unlisted
                , ProfileUnreadable unreadable
                , ProfileInvalid notToml
                , ProfileNotFound notFound
                , OriginHasNoProfile noProfile
                , ProfileTableAbsent absent
                ]
        ]
  where
    directory = "/config/agent-session-tools/profiles"
    directory' = T.pack directory
    file = directory <> "/x.toml"
    unlisted = ProfilesUnlistedData {directory, problem = NoPermission}
    unreadable = ProfileUnreadableData {file, problem = NoPermission}
    notToml = ProfileInvalidData {file, problems = pure "origin: not owner/name: nope"}
    notFound = ProfileNotFoundData {name = ProfileName "x", directory}
    noProfile = OriginHasNoProfileData {origin = "git@github.com:example-org/x.git", directory}
    absent = ProfileTableAbsentData {file, table = "gate", keys = ["log-dir"]}
    zero = either (error . T.unpack) id $ parsePrice 0
    prices row = (row.input.unPrice, row.cacheWrite.unPrice, row.cacheRead.unPrice, row.output.unPrice)
    transcriptWith row = "[transcript]\nprojects-dir = \"/p\"\n[transcript.prices]\n" <> row
    transcriptAt dir = "[transcript]\nprojects-dir = \"" <> dir <> "\"\n[transcript.prices]\n"
    runProfiles world = let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ readProfiles directory in got


-- | A valid file with only the required keys.
minimal :: Text
minimal = "[repository]\norigin = \"example-org/example-repo\"\n"


-- | A definitions entry's two regexes, as written: @files@, then
-- @pattern@.
definitionSources :: Definition -> (Text, Text)
definitionSources entry = (patternSource entry.filePattern, patternSource entry.linePattern)


-- | 'minimal' with a table after it.
withTable :: Text -> Text
withTable table = minimal <> table


-- | The @[mutate]@ table's lines with the named key left out.
mutateWithout :: Text -> Text
mutateWithout key =
    T.unlines
        [ line
        | (held, line) <- [("suite", "suite = [\"make\"]"), ("failed-test", "failed-test = \"(x)\"")]
        , held /= key
        ]


-- | The @[gate]@ table's lines with the named key left out.
gateWithout :: Text -> Text
gateWithout key =
    T.unlines
        [ line
        | (held, line) <-
            [ ("log-dir", "log-dir = \"/tmp\"")
            , ("poll-seconds", "poll-seconds = 15")
            , ("bound-seconds", "bound-seconds = 540")
            ]
        , held /= key
        ]


-- | The @[diagram]@ table's lines with the named key left out.
diagramWithout :: Text -> Text
diagramWithout key =
    T.unlines
        [ line
        | (held, line) <-
            [ ("renderer", "renderer = [\"mmdc\"]")
            , ("init", "init = \"%%{init: {}}%%\"")
            , ("puppeteer", "puppeteer = { headless = \"new\", args = [] }")
            ]
        , held /= key
        ]


-- | The text is refused, and the refusal names the fragment; a failure
-- names the calling line.
refusedWith :: (HasCallStack) => Text -> Text -> IO ()
refusedWith fragment text = do
    problems <- assertLeft $ parseProfile text
    assertContains fragment $ T.unlines $ NE.toList problems
