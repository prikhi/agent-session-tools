{- | @diagram render@ on the fakes through its public surface, over a
fake disk holding a source and, where a case needs it, the image the
renderer "wrote" (the fake's program run writes no file, so a case puts
the image's bytes on the fake disk before the run; the absent and the
empty cases do not), the renderer's argv scripted in the world's
programs: the render with the profile's init line prepended (the report
and its golden, the prepared source's and the settings file's bytes
read from the fake disk, the one program run with its argv read from
the fake's call log, the default image path, the text form); a source
whose first non-blank line is an init line (nothing prepended); a front
matter holding @title:@ alone (the profile's line after its closing
line) and one holding @config:@ (nothing added); two sources of one file
name in two directories and two whose paths differ only by @-@ against
@/@ (working files of their own, each keyed by a digest of its resolved
path, the fake reading a relative path from @/w@), a source whose file
name passes the bound (the file name is kept before the digest while
the longest working file's name with the temporary suffix of a whole
write, @.new@, is within the file system's 255 bytes, 203 bytes of file
name; past it, keyed by the digest alone, every name within the limit)
and a source reached through a link (its working files keyed by its
canonical path); @-o OUT@ (the image written and read back at OUT); an
OUT that is SRC's own path, an absolute OUT naming a relative SRC's
file, an OUT spelled with @..@, an OUT that is a symbolic link to SRC,
an OUT of @-@ and a source whose name ends in @.png@ with no @-o@, each
refused before any write (3), and the refusal's stop line and its next
line (the call without @-o@, with @--profile NAME@ when the call named
one, none for the @.png@ source); the renderer
exiting nonzero with a 25-line stderr (the golden, the 20-line tail,
exit 1, the WARN line right after the FAIL verdict, the text form's
fold of an escape in a tail line); the image absent and empty (5, the
stop naming the two working files' paths); the source not there (2)
and unreadable (6); a canonical path the disk would not read, SRC's
and OUT's (6); the renderer not found and not started (6, the stop's
what, its site the renderer's program, its why); a working file's write
refused (6); by enumeration, every error's exit, every outcome's exit
and every init line's text; the request count (no GitHub call in the
fake's log); the exit list tied to 'renderExit', 'renderRefusalExit'
and 'diagramErrorExit' both ways, 2 and 6 left out as every command's,
off the help's list; and every error's and every refusal's stop line.
The decisions themselves are "AgentSessionTools.Diagram.DecisionsTest"'s.

Coverage gap: the wiring's own calls ("Console.AgentSessionTools.Command.Diagram")
are outside the suite's reach (no test imports a wiring module): the
@[diagram]@ table's requirement (@diagramTableRequired@ in
"Console.AgentSessionTools.Setup", @tableRequired@ over 'diagramKeys'),
the state dir handed in from @located@, and the stops' printing
(@orStop@ with 'diagramStop', handed the renderer's program and the
scratch dir, and @orStop@ with 'diagramRefusalStop', handed the profile
the call named, whose lines this file checks). Their receipt is runs of
the built binary at the close: under a profile with no @[diagram]@
table the stop names @renderer, init, puppeteer@; a render of a
two-node graph through the profile's renderer writes OUT and prints its
size, which shows the renderer's browser starting under the settings
file's @headless@ (observed at review round three: @OK@ under
@headless \"new\"@); a source with a syntax error exits 1 with the
tail; a Markdown file fails the renderer's parse, @FAIL@ with the tail
(observed at review round three); a source whose front matter holds
@title:@ alone renders @OK@ with the directive after its front matter;
a refusal under @--profile NAME@ whose next line carries it; and a
render under a profile whose renderer names a program not installed,
whose stop names that program as its site.
-}
module AgentSessionTools.DiagramTest
    ( tests
    ) where

import Control.Monad ((<=<))
import Data.Aeson (Value, decodeStrict, object, (.=))
import Data.ByteString (ByteString)
import Data.List (isPrefixOf)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (runPureEff)
import System.FilePath (dropExtension, takeDirectory, takeExtension, takeFileName)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii, assertRight, assertVerdictAscii)
import AgentSessionTools.Cli.Diagram (renderExitHelp, renderRequests)
import AgentSessionTools.Diagram
    ( DiagramError (..)
    , InitLine (..)
    , OutputEmptyData (..)
    , OutputIsSourceData (..)
    , OutputUnreadData (..)
    , RenderInput (..)
    , RenderOptions (..)
    , RenderOutcome (..)
    , RenderRefusal (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , WorkingFiles (..)
    , diagramErrorExit
    , render
    , renderExit
    , renderRefusalExit
    )
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Fake
    ( FakeCall (..)
    , World (..)
    , emptyWorld
    , exitedWith
    , isGitHubCall
    , runFake
    , runFilesFake
    , runProcessFake
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), nameLengthMax, temporarySuffix)
import AgentSessionTools.GitHub.Types (NextCommand (..), parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (Argv (..), ProcessFailure (..), ProgramNotStartedData (..))
import AgentSessionTools.Profile (DiagramProfile (..), ProfileName (..), Puppeteer (..), parseInitDirective)
import AgentSessionTools.Render (Stop (..), diagramRefusalStop, diagramStop, renderDiagram, renderStop)
import AgentSessionTools.State (StateDir (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Diagram"
        [ testCase
            ( "a source with no init line is rendered with the profile's prepended: the report, the working files,"
                <> " the one program run, the default image path and the text form"
            )
            $ do
                (answer, held, calls) <- runOn world sourceOnly
                report <- rendered answer
                report @?= renderedReport
                assertGolden "diagram-render.json" report
                assertEqual
                    "the prepared source is the profile's init line, a newline, then the source as read"
                    (Just $ TE.encodeUtf8 (initText <> "\n") <> sourceBytes)
                    (Map.lookup preparedPath held.disk)
                assertEqual
                    "the settings file holds puppeteer's own keys from the profile"
                    (Just settingsValue)
                    (decodeStrict =<< Map.lookup settingsPath held.disk)
                assertEqual
                    ( "the working files are the run's writes; the write log is newest first, so the settings file,"
                        <> " written last, heads it"
                    )
                    [settingsPath, preparedPath]
                    held.writes
                assertEqual "the renderer ran once, with -i, -o and -p" [RanProgram defaultArgv] calls
                assertEqual "no GitHub call: the request count is 0" [] (filter isGitHubCall calls)
                renderRequests @?= 0
                renderExit report @?= Done
                renderDiagram report @?= "OK: rendered docs/flow.png 8 B\nWARN: init line from the profile\n"
                assertPlainAscii $ renderDiagram report
        , testCase "a source whose first non-blank line is an init line is rendered as it is: nothing prepended" $ do
            let own = "\n  %%{init: {\"theme\": \"dark\"}}%%\ngraph TD\n"
            (answer, held, _) <- runOn (withSource own world) sourceOnly
            report <- rendered answer
            report.initLine @?= InSource
            assertEqual "the prepared source is the source as read" (Just own) (Map.lookup preparedPath held.disk)
            renderDiagram report @?= "OK: rendered docs/flow.png 8 B\n"
        , testCase "a front matter with title alone gets the profile's init line after it; one with config none" $
            do
                let frontMatter = "---\ntitle: Order Pipeline\n---\n"
                    titled = frontMatter <> "graph TD\n"
                (titledAnswer, titledHeld, _) <- runOn (withSource titled world) sourceOnly
                titledReport <- rendered titledAnswer
                titledReport.initLine @?= FromProfile
                assertEqual
                    ( "the prepared source is the front matter through its closing line, the profile's directive,"
                        <> " a newline, then the rest of the source"
                    )
                    (Just $ frontMatter <> TE.encodeUtf8 (initText <> "\n") <> "graph TD\n")
                    (Map.lookup preparedPath titledHeld.disk)
                let configured = "---\nconfig:\n  theme: dark\n---\ngraph TD\n"
                (configuredAnswer, configuredHeld, _) <- runOn (withSource configured world) sourceOnly
                configuredReport <- rendered configuredAnswer
                configuredReport.initLine @?= InSource
                assertEqual
                    "the prepared source is the source as read"
                    (Just configured)
                    (Map.lookup preparedPath configuredHeld.disk)
        , testCase "two sources of one file name in two directories get working files of their own, named by path" $ do
            let held = emptyWorld {disk = Map.fromList [("a/flow.mmd", sourceBytes), ("b/flow.mmd", sourceBytes)]}
            (_, afterA, _) <- runOn held RenderOptions {source = "a/flow.mmd", output = Just "a.png"}
            (_, afterB, _) <- runOn held RenderOptions {source = "b/flow.mmd", output = Just "b.png"}
            assertEqual
                "each run writes two working files in the scratch dir, each named by the source's file name first"
                [True, True, True, True]
                [ takeDirectory path == "/s/diagrams" && "flow.mmd-" `isPrefixOf` takeFileName path
                | path <- afterA.writes <> afterB.writes
                ]
            assertEqual
                "no working file of one is a working file of the other"
                []
                (filter (`elem` afterB.writes) afterA.writes)
        , testCase "two sources whose paths differ only by - against / get working files of their own" $ do
            let held = emptyWorld {disk = Map.fromList [("/x/a-b.mmd", sourceBytes), ("/x/a/b.mmd", sourceBytes)]}
            (_, afterDash, _) <- runOn held RenderOptions {source = "/x/a-b.mmd", output = Just "/x/one.png"}
            (_, afterSlash, _) <- runOn held RenderOptions {source = "/x/a/b.mmd", output = Just "/x/two.png"}
            assertEqual
                "no working file of one is a working file of the other"
                []
                (filter (`elem` afterSlash.writes) afterDash.writes)
        , testCase "a source whose file name is past the bound keys to the digest alone, each name within limit" $ do
            let long = "/w/" <> replicate 204 'a' <> ".mmd"
                held = emptyWorld {disk = Map.singleton long sourceBytes}
            (_, after, _) <- runOn held RenderOptions {source = long, output = Just "/w/long.png"}
            assertEqual
                "each working file's name, with the temporary suffix of a whole write, is within nameLengthMax"
                [True, True]
                [length (takeFileName path <> temporarySuffix) <= nameLengthMax | path <- after.writes]
            assertEqual
                "the prepared source's name is the digest alone, 32 lowercase hex characters, then .mmd"
                [True]
                [ isDigest key
                | path <- after.writes
                , takeExtension path == ".mmd"
                , let key = dropExtension $ takeFileName path
                ]
        , testCase "a source reached through a link has its working files keyed by its canonical path" $ do
            let held =
                    emptyWorld
                        { links = Map.singleton "/w/l" "/w/docs"
                        , disk = Map.singleton "/w/docs/flow.mmd" sourceBytes
                        }
            (_, after, _) <- runOn held RenderOptions {source = "/w/l/flow.mmd", output = Just "out.png"}
            assertEqual
                "the key is the path the link resolves to, the source's own working files"
                [settingsPath, preparedPath]
                after.writes
        , testCase "-o OUT names the image: the renderer writes there and the read-back reads there" $ do
            let out = "out/chart.svg"
                argv = rendererArgvFor out
                held =
                    world {programs = Map.singleton argv (exitedWith 0 "" ""), disk = Map.insert out "<svg/>" baseDisk}
            (answer, _, calls) <- runOn held RenderOptions {source, output = Just out}
            report <- rendered answer
            report.outcome @?= Rendered RenderedData {output = out, bytes = 6}
            assertEqual "the renderer ran with -o OUT" [RanProgram argv] calls
        , testCase "an OUT that is SRC's own path is refused after the reads and before any write, exit 3" $ do
            (answer, held, calls) <- runOn world RenderOptions {source, output = Just source}
            refusal <- refused answer
            refusal @?= sameFile source source "/w/docs/flow.mmd"
            renderRefusalExit refusal @?= Refused
            assertEqual "nothing written" [] held.writes
            assertEqual "nothing run" [] calls
        , testCase "an absolute OUT naming the same file as a relative SRC is refused before any write, exit 3" $ do
            let held = world {disk = Map.singleton "flow.mmd" sourceBytes}
            (answer, after, calls) <- runOn held RenderOptions {source = "flow.mmd", output = Just "/w/flow.mmd"}
            refusal <- refused answer
            assertEqual
                "the two spellings resolve to one canonical path"
                (sameFile "flow.mmd" "/w/flow.mmd" "/w/flow.mmd")
                refusal
            renderRefusalExit refusal @?= Refused
            assertEqual "nothing written" [] after.writes
            assertEqual "nothing run" [] calls
        , testCase "an OUT spelled with .. that reaches SRC is refused before any write, exit 3" $ do
            let out = "docs/../docs/flow.mmd"
            (answer, held, calls) <- runOn world RenderOptions {source, output = Just out}
            refusal <- refused answer
            assertEqual "the .. folds to SRC's canonical path" (sameFile source out "/w/docs/flow.mmd") refusal
            renderRefusalExit refusal @?= Refused
            assertEqual "nothing written" [] held.writes
            assertEqual "nothing run" [] calls
        , testCase "an OUT that is a symbolic link to SRC is refused before any write, exit 3" $ do
            let held = world {links = Map.singleton "/w/out.png" "/w/docs/flow.mmd"}
            (answer, after, calls) <- runOn held RenderOptions {source, output = Just "out.png"}
            refusal <- refused answer
            assertEqual
                "the link at OUT's last name is followed to SRC's canonical path"
                (sameFile source "out.png" "/w/docs/flow.mmd")
                refusal
            renderRefusalExit refusal @?= Refused
            assertEqual "nothing written" [] after.writes
            assertEqual "nothing run" [] calls
        , testCase "an OUT of - is refused before any read or write, exit 3" $ do
            let unreadable = world {readRefused = const $ Just NoPermission}
            (answer, held, calls) <- runOn unreadable RenderOptions {source, output = Just "-"}
            refusal <- refused answer
            refusal @?= OutputIsStandardOutput source
            assertEqual "nothing written" [] held.writes
            assertEqual "nothing run" [] calls
        , testCase "a refusal's next line is the call without -o where SRC's default OUT is elsewhere, else none" $ do
            (dashAnswer, _, _) <- runOn world RenderOptions {source, output = Just "-"}
            dashRefusal <- refused dashAnswer
            assertEqual
                "an OUT of -: the stop line, then the call without -o as the next line"
                ( "agent-session-tools: diagram render: OUT is - (-); the renderer reads - as its standard output"
                    <> " and leaves no image to read back; give -o OUT naming a file elsewhere.\n"
                    <> "next: agent-session-tools diagram render 'docs/flow.mmd'\n"
                )
                (renderStop $ diagramRefusalStop "diagram render" Nothing dashRefusal)
            let namedStop = diagramRefusalStop "diagram render" named dashRefusal
            assertEqual
                "under a profile the call named, the next line carries it bare before the group's word, SRC quoted"
                (Just "agent-session-tools --profile p diagram render 'docs/flow.mmd'")
                ((.unNextCommand) <$> namedStop.next)
            (pngAnswer, _, _) <- runOn world RenderOptions {source = "docs/flow.png", output = Nothing}
            pngRefusal <- refused pngAnswer
            assertEqual
                "a source whose default OUT is itself: no next line"
                Nothing
                (diagramRefusalStop "diagram render" named pngRefusal).next
        , testCase "a source whose name ends in .png, with no -o, is refused, its default OUT being its own path" $ do
            (answer, held, _) <- runOn world RenderOptions {source = "docs/flow.png", output = Nothing}
            refusal <- refused answer
            refusal @?= sameFile "docs/flow.png" "docs/flow.png" "/w/docs/flow.png"
            assertEqual "nothing written" [] held.writes
        , testCase
            ( "a renderer exiting nonzero is the report's failure: its exit, the last 20 of its 25 stderr lines,"
                <> " exit 1, the WARN line right after the FAIL verdict, and the text form folding an escape in a"
                <> " tail line"
            )
            $ do
                let held = world {programs = Map.singleton defaultArgv (exitedWith 1 "" failedStderr)}
                (answer, _, _) <- runOn held sourceOnly
                report <- rendered answer
                report @?= failedReport
                assertGolden "diagram-render-failed.json" report
                renderExit report @?= SubjectFailed
                let text = renderDiagram report
                assertVerdictAscii text
                -- The WARN line right after the verdict, since the profile's line was prepended before the
                -- renderer read the source; then the tail's lines indented, the escape folded to ? and the tab
                -- kept.
                T.lines text
                    @?= "FAIL: the renderer exited 1 on docs/flow.mmd"
                        : "WARN: init line from the profile"
                        : map (("  " <>) . T.replace "\ESC" "?") failedTail
                assertContains "  Parse error:\tbad ?arrow\n" text
        , testCase "the image absent after the renderer's zero exit stops, exit 5, naming it and the scratch dir" $
            do
                (answer, _, _) <- runOn world {disk = baseDisk} sourceOnly
                failure <- assertLeft answer
                let absent = FileFailure {path = "docs/flow.png", problem = Missing}
                failure @?= OutputUnread OutputUnreadData {failure = absent, workingFiles}
                diagramErrorExit failure @?= ReadBackDiffers
                assertEqual
                    "the stop line names the image, the disk's line, the scratch dir and the two working files' paths"
                    ( "agent-session-tools: diagram render: the renderer exited 0 and its image could not be read back"
                        <> " (docs/flow.png); it does not exist; check the path; the prepared source and the settings"
                        <> " file are under /s/diagrams for a run by hand: "
                        <> preparedT
                        <> " and "
                        <> T.pack settingsPath
                        <> ".\n"
                    )
                    (renderStop $ diagramStop "diagram render" "mmdc" "/s/diagrams" failure)
        , testCase "an empty image after the renderer's zero exit stops, exit 5, naming the image and the files" $ do
            (answer, _, _) <- runOn world {disk = Map.insert "docs/flow.png" "" baseDisk} sourceOnly
            failure <- assertLeft answer
            failure @?= OutputEmpty OutputEmptyData {image = "docs/flow.png", workingFiles}
            diagramErrorExit failure @?= ReadBackDiffers
            assertContains
                ("for a run by hand: " <> preparedT <> " and " <> T.pack settingsPath <> ".")
                (renderStop $ diagramStop "diagram render" "mmdc" "/s/diagrams" failure)
        , testCase "a source not there stops, exit 2, before any write or run" $ do
            (answer, held, calls) <- runOn world {disk = Map.empty} sourceOnly
            failure <- assertLeft answer
            failure @?= SourceUnread FileFailure {path = source, problem = Missing}
            diagramErrorExit failure @?= UsageError
            assertEqual "nothing written" [] held.writes
            assertEqual "nothing run" [] calls
        , testCase "a source the disk would not read stops, exit 6, before any write or run" $ do
            let held = world {readRefused = \path -> if path == source then Just NoPermission else Nothing}
            (answer, after, calls) <- runOn held sourceOnly
            failure <- assertLeft answer
            failure @?= SourceUnread FileFailure {path = source, problem = NoPermission}
            diagramErrorExit failure @?= Unreachable
            assertEqual "nothing written" [] after.writes
            assertEqual "nothing run" [] calls
        , testCase "a source whose canonical path the disk would not read stops, exit 6, before any write or run" $ do
            let held = world {canonicalRefused = \path -> if path == source then Just NoPermission else Nothing}
            (answer, after, calls) <- runOn held sourceOnly
            failure <- assertLeft answer
            failure @?= SourceUnread FileFailure {path = source, problem = NoPermission}
            diagramErrorExit failure @?= Unreachable
            assertEqual "nothing written" [] after.writes
            assertEqual "nothing run" [] calls
        , testCase "an OUT whose canonical path the disk would not read stops, exit 6, before any write or run" $ do
            let image = "docs/flow.png"
                held = world {canonicalRefused = \path -> if path == image then Just NoPermission else Nothing}
            (answer, after, calls) <- runOn held sourceOnly
            failure <- assertLeft answer
            failure @?= OutputUnresolved FileFailure {path = "docs/flow.png", problem = NoPermission}
            diagramErrorExit failure @?= Unreachable
            assertEqual "nothing written" [] after.writes
            assertEqual "nothing run" [] calls
        , testCase "a renderer not found stops, exit 6: the renderer did not run, its line, the key that sets it" $ do
            (answer, _, calls) <- runOn world {programs = Map.empty} sourceOnly
            failure <- assertLeft answer
            failure @?= RendererNotStarted (ProgramNotFound "mmdc")
            diagramErrorExit failure @?= Unreachable
            assertEqual "the run was asked for" [RanProgram defaultArgv] calls
            let stop = diagramStop "diagram render" "mmdc" "/s/diagrams" failure
            assertEqual "the site is the renderer's program, the profile argv's first word" "mmdc" stop.site
            assertContains
                ( "agent-session-tools: diagram render: the renderer did not run (mmdc); mmdc is not"
                    <> " installed or not on the PATH; install it; the profile's [diagram] renderer key sets the"
                    <> " program, mmdc when the key is absent."
                )
                (renderStop stop)
        , testCase "a renderer that could not start stops with the same what, its program the site, its own why" $
            assertContains
                "the renderer did not run (r); r could not be started: exec format error; the profile's"
                ( renderStop $
                    diagramStop "diagram render" "r" "/s/diagrams" $
                        RendererNotStarted $
                            ProgramNotStarted ProgramNotStartedData {program = "r", why = "exec format error"}
                )
        , testCase "a working file's write refused stops, exit 6, before the renderer runs, naming the file" $ do
            let held = world {writeRefused = \path -> if path == preparedPath then Just DiskFull else Nothing}
            (answer, _, calls) <- runOn held sourceOnly
            failure <- assertLeft answer
            failure @?= WorkingFileUnwritten FileFailure {path = preparedPath, problem = DiskFull}
            diagramErrorExit failure @?= Unreachable
            assertEqual "nothing run" [] calls
            assertContains
                ( "agent-session-tools: diagram render: the prepared source or the settings file could not be"
                    <> " written ("
                    <> preparedT
                    <> ")"
                )
                (renderStop $ diagramStop "diagram render" "mmdc" "/s/diagrams" failure)
        , testCase "every error's exit, by enumeration (diagramErrorExit)" $
            map diagramErrorExit everyError
                @?= [ UsageError
                    , Unreachable
                    , Unreachable
                    , Unreachable
                    , Unreachable
                    , Unreachable
                    , ReadBackDiffers
                    , ReadBackDiffers
                    ]
        , testCase "every outcome's exit, by enumeration (renderExit): rendered is done, a renderer's failure is 1" $
            map renderExit [renderedReport, failedReport] @?= [Done, SubjectFailed]
        , testCase "every init line through the text form: the profile's alone adds the WARN line" $
            [ (initLine, T.lines $ renderDiagram RenderReport {source, initLine, outcome = renderedReport.outcome})
            | initLine <- [minBound .. maxBound]
            ]
                @?= [ (InSource, ["OK: rendered docs/flow.png 8 B"])
                    , (FromProfile, ["OK: rendered docs/flow.png 8 B", "WARN: init line from the profile"])
                    ]
        , testCase "every init line through the text form of a renderer's failure: the profile's adds the WARN line" $
            [ (initLine, take 2 $ T.lines $ renderDiagram $ failedWith initLine)
            | initLine <- [minBound .. maxBound]
            ]
                @?= [ (InSource, failedVerdict : map ("  " <>) (take 1 failedTail))
                    , (FromProfile, [failedVerdict, "WARN: init line from the profile"])
                    ]
        , testCase
            ( "the exit list of render's help is the one its reports, refusals and errors end with, both ways, 2"
                <> " and 6 left out as every command's (off the help's list)"
            )
            $ [code | code <- [minBound .. maxBound], code `elem` everyExit, code `notElem` [UsageError, Unreachable]]
                @?= map fst renderExitHelp
        , testCase "every refusal's stop line is ASCII, names the command, the fact and the way out, then its next" $ do
            let lines' = map (renderStop . diagramRefusalStop "diagram render" Nothing) everyRefusal
                next = "next: agent-session-tools diagram render 'docs/flow.mmd'\n"
            mapM_ assertPlainAscii lines'
            lines'
                @?= [ "agent-session-tools: diagram render: OUT is SRC's own path (/w/docs/flow.mmd); OUT and SRC"
                        <> " both resolve to /w/docs/flow.mmd, so the renderer would write the image over the source;"
                        <> " give -o OUT naming a file elsewhere.\n"
                        <> next
                    , "agent-session-tools: diagram render: OUT is - (-); the renderer reads - as its standard"
                        <> " output and leaves no image to read back; give -o OUT naming a file elsewhere.\n"
                        <> next
                    ]
        , testCase "every error's stop line is ASCII, names the command and its site, and has no next command" $
            mapM_
                ( \(failure, site) -> do
                    let stop = diagramStop "diagram render" "mmdc" "/s/diagrams" failure
                        line = renderStop stop
                    assertPlainAscii line
                    assertContains "agent-session-tools: diagram render: " line
                    stop.site @?= site
                    stop.next @?= Nothing
                )
                ( zip
                    everyError
                    [ sourceT
                    , sourceT
                    , "docs/flow.png"
                    , preparedT
                    , "mmdc"
                    , "mmdc"
                    , "docs/flow.png"
                    , "docs/flow.png"
                    ]
                )
        ]
  where
    named = Just $ ProfileName "p"
    preparedT = T.pack preparedPath
    sourceT = T.pack source
    everyRefusal = [sameFile source "/w/docs/flow.mmd" "/w/docs/flow.mmd", OutputIsStandardOutput source]
    everyExit =
        map renderExit [renderedReport, failedReport]
            <> map renderRefusalExit everyRefusal
            <> map diagramErrorExit everyError


-- | The source's path, as the call gives it.
source :: FilePath
source = "docs/flow.mmd"


-- | A call naming the source alone.
sourceOnly :: RenderOptions
sourceOnly = RenderOptions {source, output = Nothing}


-- | The source's bytes: a two-node graph with no init line.
sourceBytes :: ByteString
sourceBytes = "graph TD\n  a --> b\n"


-- | The profile's init line.
initText :: Text
initText = "%%{init: {\"theme\": \"neutral\"}}%%"


-- | The profile's @[diagram]@ table.
table :: DiagramProfile
table =
    DiagramProfile
        { renderer = Argv "mmdc" []
        , initLine = either (error . T.unpack) id $ parseInitDirective initText
        , puppeteer = Puppeteer {headless = "new", args = ["--no-sandbox"]}
        }


-- | The settings file's JSON as puppeteer reads it.
settingsValue :: Value
settingsValue = object ["headless" .= ("new" :: Text), "args" .= (["--no-sandbox"] :: [Text])]


-- | The checkout's state dir.
stateDir :: StateDir
stateDir = StateDir "/s"


-- | The prepared source's path in the scratch dir: the key of the
-- source's path as the fake resolves it, @/w/docs/flow.mmd@ (its file
-- name, then the MD5 digest of that path, which
-- @printf %s /w/docs/flow.mmd | md5sum@ prints, the diagram render entry
-- recording the dev shell's spike), then @.mmd@.
preparedPath :: FilePath
preparedPath = "/s/diagrams/flow.mmd-a7d5928cab0e445a286eafae93ceac50.mmd"


-- | The settings file's path in the scratch dir: the same key, then
-- @.puppeteer.json@.
settingsPath :: FilePath
settingsPath = "/s/diagrams/flow.mmd-a7d5928cab0e445a286eafae93ceac50.puppeteer.json"


-- | Whether a key is the digest alone: 32 lowercase hex characters.
isDigest :: FilePath -> Bool
isDigest key = length key == 32 && all (`elem` ("0123456789abcdef" :: String)) key


-- | The source's two working files.
workingFiles :: WorkingFiles
workingFiles = WorkingFiles {preparedSource = preparedPath, settingsFile = settingsPath}


-- | The renderer's argv for an image path.
rendererArgvFor :: FilePath -> Argv
rendererArgvFor out = Argv "mmdc" ["-i", T.pack preparedPath, "-o", T.pack out, "-p", T.pack settingsPath]


-- | The renderer's argv for the default image path.
defaultArgv :: Argv
defaultArgv = rendererArgvFor "docs/flow.png"


-- | The disk with the source alone.
baseDisk :: Map.Map FilePath ByteString
baseDisk = Map.singleton source sourceBytes


-- | The world: the source and the image the renderer "wrote" on the
-- disk, the renderer answering 0 to the default argv.
world :: World
world =
    emptyWorld
        { disk = Map.insert "docs/flow.png" "\137PNG\r\n\SUB\n" baseDisk
        , programs = Map.singleton defaultArgv (exitedWith 0 "" "")
        }


-- | The world with another source.
withSource :: ByteString -> World -> World
withSource bytes held = held {disk = Map.insert source bytes held.disk}


-- | One stderr line of the failing renderer, by its number.
stderrLine :: Int -> Text
stderrLine number = "renderer line " <> T.pack (show number)


-- | The failing renderer's stderr: 25 lines, its 23rd holding a tab and
-- an escape.
failedStderr :: ByteString
failedStderr = TE.encodeUtf8 $ T.unlines $ map stderrLine [1 .. 5] <> failedTail


-- | The last 20 lines of the failing renderer's stderr: its lines 6 to
-- 25, the tail's 18th holding a tab and an escape.
failedTail :: [Text]
failedTail = map stderrLine [6 .. 22] <> ["Parse error:\tbad \ESCarrow"] <> map stderrLine [24, 25]


-- | The report of the render with the profile's line prepended.
renderedReport :: RenderReport
renderedReport =
    RenderReport
        { source
        , initLine = FromProfile
        , outcome = Rendered RenderedData {output = "docs/flow.png", bytes = 8}
        }


-- | The report of the renderer exiting 1.
failedReport :: RenderReport
failedReport =
    RenderReport
        { source
        , initLine = FromProfile
        , outcome =
            RendererFailed
                RendererFailedData
                    { exitCode = fromMaybe (error "1 is a nonzero exit") $ parseNonZeroExit 1
                    , stderrTail = failedTail
                    }
        }


-- | The failed report with where its init line comes from changed.
failedWith :: InitLine -> RenderReport
failedWith initLine = RenderReport {source, initLine, outcome = failedReport.outcome}


-- | The failed report's verdict line.
failedVerdict :: Text
failedVerdict = "FAIL: the renderer exited 1 on docs/flow.mmd"


-- | One error of each kind, in the order the enumeration case states
-- their exits: the source not there and unreadable, OUT's path
-- unresolved, a working file unwritten, the renderer not found and not
-- started, the image unread and empty.
everyError :: [DiagramError]
everyError =
    [ SourceUnread FileFailure {path = source, problem = Missing}
    , SourceUnread FileFailure {path = source, problem = NoPermission}
    , OutputUnresolved FileFailure {path = "docs/flow.png", problem = NoPermission}
    , WorkingFileUnwritten FileFailure {path = preparedPath, problem = DiskFull}
    , RendererNotStarted $ ProgramNotFound "mmdc"
    , RendererNotStarted $ ProgramNotStarted ProgramNotStartedData {program = "r", why = "exec format error"}
    , OutputUnread OutputUnreadData {failure = FileFailure {path = "docs/flow.png", problem = Missing}, workingFiles}
    , OutputEmpty OutputEmptyData {image = "docs/flow.png", workingFiles}
    ]


-- | Run @diagram render@ on the fakes over the world: its answer, the
-- world it left and the calls it made.
runOn :: World -> RenderOptions -> IO (Answer, World, [FakeCall])
runOn held options =
    pure $ runPureEff $ runFake held $ runFilesFake $ runProcessFake $ render RenderInput {options, table, stateDir}


-- | The refusal of an OUT whose canonical path is SRC's: SRC and OUT as
-- given, and the path they share.
sameFile :: FilePath -> FilePath -> FilePath -> RenderRefusal
sameFile given output canonical = OutputIsSource OutputIsSourceData {source = given, output, canonical}


-- | What @render@ answers: an error, its one refusal, or the report.
type Answer = Either DiagramError (Either RenderRefusal RenderReport)


-- | The report of an answer that is one; a failed assertion naming the
-- error or the refusal otherwise.
rendered :: Answer -> IO RenderReport
rendered = assertRight <=< assertRight


-- | The refusal of an answer that refused; a failed assertion naming
-- the error or the report otherwise.
refused :: Answer -> IO RenderRefusal
refused = assertLeft <=< assertRight
