{- | @diagram render@ on the fakes through its public surface, over a
fake disk holding a source and, where a case needs it, the image the
renderer "wrote" (the fake's program run writes no file, so a case puts
the image's bytes on the fake disk before the run; the absent and the
empty cases do not), the renderer's argv scripted in the world's
programs: the render with the profile's init line prepended (the report
and its golden, the prepared source's and the settings file's bytes
read from the fake disk, the one program run with its argv read from
the fake's call log, the default image path, the text form); a source
whose first non-blank line is an init line (nothing prepended); two
sources of one file name in two directories (working files of their
own) and a source reached through a link (its working files keyed by
its canonical path); @-o OUT@; an OUT that is SRC's own path, an OUT of
@-@ and a source named @.png@ with no @-o@, each refused before any
write (3); the renderer exiting nonzero with a 25-line stderr (the
golden, the 20-line tail, exit 1, the WARN line right after the FAIL
verdict, the text form's fold of an escape in a tail line); the image
absent and empty (5); the source not there (2) and unreadable (6); the
renderer not found and not started (6, the stop's what, site and why);
a working file's write refused (6); by enumeration, every error's exit,
every outcome's exit and every init line's text; the request count (no
GitHub call in the fake's log); the exit list tied to 'renderExit',
'renderRefusalExit' and 'diagramErrorExit' both ways, 2 and 6 left out
as every command's, off the help's list; and every error's and every
refusal's stop line. The decisions themselves are
"AgentSessionTools.Diagram.DecisionsTest"'s.

Coverage gap: the wiring's own calls ("Console.AgentSessionTools.Command.Diagram")
are outside the suite's reach (no test imports a wiring module): the
@[diagram]@ table's requirement (@diagramTableRequired@ in
"Console.AgentSessionTools.Setup", @tableRequired@ over 'diagramKeys'),
the state dir handed in from @located@, and the stops' printing
(@orStop@ with 'diagramStop', handed the scratch dir, and @orStops@ with
'diagramRefusalStops', whose lines this file checks). Their receipt is
runs of the built binary at the close: under a profile with no
@[diagram]@ table the stop names @renderer, init, puppeteer@; a render
of a two-node graph through the profile's renderer writes OUT and prints
its size, the first observation of the renderer's reading of the
settings file, @headless@ among its keys; a source with a syntax error
exits 1 with the tail.
-}
module AgentSessionTools.DiagramTest
    ( tests
    ) where

import Control.Monad ((<=<))
import Data.Aeson (Value, decodeStrict, object, (.=))
import Data.ByteString (ByteString)
import Data.Foldable (toList)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (runPureEff)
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
    , RenderInput (..)
    , RenderOptions (..)
    , RenderOutcome (..)
    , RenderRefusal (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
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
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.GitHub.Types (parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (Argv (..), ProcessFailure (..), ProgramNotStartedData (..))
import AgentSessionTools.Profile (DiagramProfile (..), Puppeteer (..), parseInitDirective)
import AgentSessionTools.Render (Stop (..), diagramRefusalStops, diagramStop, renderDiagram, renderStop)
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
        , testCase "two sources of one file name in two directories get working files of their own, named by path" $ do
            let held = emptyWorld {disk = Map.fromList [("a/flow.mmd", sourceBytes), ("b/flow.mmd", sourceBytes)]}
            (_, afterA, _) <- runOn held RenderOptions {source = "a/flow.mmd", output = Just "a.png"}
            assertEqual
                "a/flow.mmd's working files are keyed by its path; the write log is newest first"
                ["/s/diagrams/a-flow.mmd.puppeteer.json", "/s/diagrams/a-flow.mmd.mmd"]
                afterA.writes
            (_, afterB, _) <- runOn held RenderOptions {source = "b/flow.mmd", output = Just "b.png"}
            assertEqual
                "b/flow.mmd's working files are its own"
                ["/s/diagrams/b-flow.mmd.puppeteer.json", "/s/diagrams/b-flow.mmd.mmd"]
                afterB.writes
        , testCase "a source reached through a link has its working files keyed by its canonical path" $ do
            let held =
                    emptyWorld
                        { links = Map.singleton "docs" "/w/docs"
                        , disk = Map.singleton "/w/docs/flow.mmd" sourceBytes
                        }
            (_, after, _) <- runOn held sourceOnly
            assertEqual
                "the key is the path the link resolves to"
                ["/s/diagrams/-w-docs-flow.mmd.puppeteer.json", "/s/diagrams/-w-docs-flow.mmd.mmd"]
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
        , testCase "an OUT that is SRC's own path is refused before any read or write, exit 3" $ do
            (answer, held, calls) <- runOn world RenderOptions {source, output = Just source}
            refusals <- refused answer
            refusals @?= OutputIsSource source :| []
            renderRefusalExit refusals @?= Refused
            assertEqual "nothing written" [] held.writes
            assertEqual "nothing run" [] calls
        , testCase "an OUT of - is refused before any write, exit 3" $ do
            (answer, held, calls) <- runOn world RenderOptions {source, output = Just "-"}
            refusals <- refused answer
            refusals @?= OutputIsStandardOutput :| []
            assertEqual "nothing written" [] held.writes
            assertEqual "nothing run" [] calls
        , testCase "a source named .png with no -o is refused, its default OUT being its own path" $ do
            (answer, held, _) <- runOn world RenderOptions {source = "docs/flow.png", output = Nothing}
            refusals <- refused answer
            refusals @?= OutputIsSource "docs/flow.png" :| []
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
                failure @?= OutputUnread FileFailure {path = "docs/flow.png", problem = Missing}
                diagramErrorExit failure @?= ReadBackDiffers
                let line = renderStop $ diagramStop "diagram render" "/s/diagrams" failure
                assertContains
                    "agent-session-tools: diagram render: the renderer exited 0 and its image could not be read back"
                    line
                assertContains "(docs/flow.png); it does not exist" line
                assertContains "the prepared source and the settings file are under /s/diagrams" line
        , testCase "an empty image after the renderer's zero exit stops, exit 5, naming the image" $ do
            (answer, _, _) <- runOn world {disk = Map.insert "docs/flow.png" "" baseDisk} sourceOnly
            failure <- assertLeft answer
            failure @?= OutputEmpty "docs/flow.png"
            diagramErrorExit failure @?= ReadBackDiffers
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
        , testCase "a renderer not found stops, exit 6: the renderer did not run, its line, the key that sets it" $ do
            (answer, _, calls) <- runOn world {programs = Map.empty} sourceOnly
            failure <- assertLeft answer
            failure @?= RendererNotStarted (ProgramNotFound "mmdc")
            diagramErrorExit failure @?= Unreachable
            assertEqual "the run was asked for" [RanProgram defaultArgv] calls
            let stop = diagramStop "diagram render" "/s/diagrams" failure
            stop.site @?= "the renderer"
            assertContains
                ( "agent-session-tools: diagram render: the renderer did not run (the renderer); mmdc is not"
                    <> " installed or not on the PATH; install it; the profile's [diagram] renderer key sets the"
                    <> " program, mmdc when the key is absent."
                )
                (renderStop stop)
        , testCase "a renderer that could not start stops with the same what and site, its own line in the why" $
            assertContains
                "the renderer did not run (the renderer); r could not be started: exec format error; the profile's"
                ( renderStop $
                    diagramStop "diagram render" "/s/diagrams" $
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
                    <> " written (/s/diagrams/docs-flow.mmd.mmd)"
                )
                (renderStop $ diagramStop "diagram render" "/s/diagrams" failure)
        , testCase "every error's exit, by enumeration (diagramErrorExit)" $
            map diagramErrorExit everyError
                @?= [UsageError, Unreachable, Unreachable, Unreachable, Unreachable, ReadBackDiffers, ReadBackDiffers]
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
        , testCase "every refusal's stop line is ASCII, names the command, the fact and the way out, with no next" $ do
            let stops = diagramRefusalStops "diagram render" (OutputIsSource "flow.mmd" :| [OutputIsStandardOutput])
                lines' = map renderStop $ toList stops
            mapM_ assertPlainAscii lines'
            lines'
                @?= [ "agent-session-tools: diagram render: OUT is SRC's own path (flow.mmd); the renderer would"
                        <> " write the image over the source; give -o OUT naming a file elsewhere.\n"
                    , "agent-session-tools: diagram render: OUT is - (OUT); the renderer reads - as its standard"
                        <> " output and leaves no image to read back; give -o OUT naming a file elsewhere.\n"
                    ]
            map (.next) (toList stops) @?= [Nothing, Nothing]
        , testCase "every error's stop line is ASCII, names the command and its site, and has no next command" $
            mapM_
                ( \(failure, site) -> do
                    let stop = diagramStop "diagram render" "/s/diagrams" failure
                        line = renderStop stop
                    assertPlainAscii line
                    assertContains "agent-session-tools: diagram render: " line
                    stop.site @?= site
                    stop.next @?= Nothing
                )
                ( zip
                    everyError
                    [sourceT, sourceT, preparedT, "the renderer", "the renderer", "docs/flow.png", "docs/flow.png"]
                )
        ]
  where
    preparedT = T.pack preparedPath
    sourceT = T.pack source
    everyExit =
        map renderExit [renderedReport, failedReport]
            <> [renderRefusalExit $ OutputIsSource source :| [OutputIsStandardOutput]]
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


-- | The prepared source's path in the scratch dir: the source's path as
-- the fake resolves it, its key, then @.mmd@.
preparedPath :: FilePath
preparedPath = "/s/diagrams/docs-flow.mmd.mmd"


-- | The settings file's path in the scratch dir: the same key, then
-- @.puppeteer.json@.
settingsPath :: FilePath
settingsPath = "/s/diagrams/docs-flow.mmd.puppeteer.json"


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
-- their exits: the source not there and unreadable, a working file
-- unwritten, the renderer not found and not started, the image unread
-- and empty.
everyError :: [DiagramError]
everyError =
    [ SourceUnread FileFailure {path = source, problem = Missing}
    , SourceUnread FileFailure {path = source, problem = NoPermission}
    , WorkingFileUnwritten FileFailure {path = preparedPath, problem = DiskFull}
    , RendererNotStarted $ ProgramNotFound "mmdc"
    , RendererNotStarted $ ProgramNotStarted ProgramNotStartedData {program = "r", why = "exec format error"}
    , OutputUnread FileFailure {path = "docs/flow.png", problem = Missing}
    , OutputEmpty "docs/flow.png"
    ]


-- | Run @diagram render@ on the fakes over the world: its answer, the
-- world it left and the calls it made.
runOn :: World -> RenderOptions -> IO (Answer, World, [FakeCall])
runOn held options =
    pure $ runPureEff $ runFake held $ runFilesFake $ runProcessFake $ render RenderInput {options, table, stateDir}


-- | What @render@ answers: an error, every refusal, or the report.
type Answer = Either DiagramError (Either (NonEmpty RenderRefusal) RenderReport)


-- | The report of an answer that is one; a failed assertion naming the
-- error or the refusals otherwise.
rendered :: Answer -> IO RenderReport
rendered = assertRight <=< assertRight


-- | The refusals of an answer that refused; a failed assertion naming
-- the error or the report otherwise.
refused :: Answer -> IO (NonEmpty RenderRefusal)
refused = assertLeft <=< assertRight
