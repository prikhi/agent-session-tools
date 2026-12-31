{- | @diagram render@ on the fakes through its public surface, over a
fake disk holding a source and, where a case needs it, the image the
renderer "wrote" (the fake's program run writes no file, so a case puts
the image's bytes on the fake disk before the run; the absent and the
empty cases do not), the renderer's argv scripted in the world's
programs: the render with the profile's init line prepended (the report
and its golden, the prepared source's and the config's bytes read from
the fake disk, the one program run with its argv read from the fake's
call log, the default image path, the text form); a source whose first
non-blank line is an init line (nothing prepended); @-o OUT@; the
renderer exiting nonzero with a 25-line stderr (the golden, the 20-line
tail, exit 1, the text form's fold of a control in a tail line); the
image absent and empty (5); the source not there (2) and unreadable
(6); the renderer not found (6); a scratch write refused (6); every
error's exit by enumeration, every outcome's exit and every init line's
text by enumeration; the request count (no GitHub call in the fake's
log); the exit list tied to 'renderExit' and 'diagramErrorExit' both
ways; and every error's stop line. The decisions themselves are
"AgentSessionTools.Diagram.DecisionsTest"'s.

Coverage gap: the wiring's own calls ("Console.AgentSessionTools.Command.Diagram")
are outside the suite's reach (no test imports a wiring module): the
@[diagram]@ table's requirement (@diagramTableRequired@ in
"Console.AgentSessionTools.Setup", @tableRequired@ over 'diagramKeys'),
the state dir handed in from @located@, and the stop's printing
(@orStop@ with 'diagramStop', handed the scratch dir, whose lines this
file checks). Their receipt is runs of the built binary at the close:
under a profile with no @[diagram]@ table the stop names @renderer, init,
puppeteer@; a render of a two-node graph through the profile's renderer
writes OUT and prints its size; a source with a syntax error exits 1 with
the tail.
-}
module AgentSessionTools.DiagramTest
    ( tests
    ) where

import Data.Aeson (Value, decodeStrict, object, (.=))
import Data.ByteString (ByteString)
import Data.List (nub)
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
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , diagramErrorExit
    , render
    , renderExit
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
import AgentSessionTools.Profile (DiagramProfile (..), Puppeteer (..))
import AgentSessionTools.Render (Stop (..), diagramStop, renderDiagram, renderStop)
import AgentSessionTools.State (StateDir (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Diagram"
        [ testCase
            ( "a source with no init line is rendered with the profile's prepended: the report, the scratch files,"
                <> " the one program run, the default image path and the text form"
            )
            $ do
                (answer, held, calls) <- runOn world sourceOnly
                report <- assertRight answer
                report @?= renderedReport
                assertGolden "diagram-render.json" report
                assertEqual
                    "the prepared source is the profile's init line, a newline, then the source as read"
                    (Just $ TE.encodeUtf8 (initText <> "\n") <> sourceBytes)
                    (Map.lookup preparedPath held.disk)
                assertEqual
                    "the puppeteer config holds puppeteer's own keys from the profile"
                    (Just configValue)
                    (decodeStrict =<< Map.lookup configPath held.disk)
                assertEqual "the scratch files are the run's writes, the config last" [configPath, preparedPath] $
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
            report <- assertRight answer
            report.initLine @?= InSource
            assertEqual "the prepared source is the source as read" (Just own) (Map.lookup preparedPath held.disk)
            renderDiagram report @?= "OK: rendered docs/flow.png 8 B\n"
        , testCase "-o OUT names the image: the renderer writes there and the read-back reads there" $ do
            let out = "out/chart.svg"
                argv = rendererArgvFor out
                held =
                    world {programs = Map.singleton argv (exitedWith 0 "" ""), disk = Map.insert out "<svg/>" baseDisk}
            (answer, _, calls) <- runOn held RenderOptions {source, output = Just out}
            report <- assertRight answer
            report.outcome @?= Rendered RenderedData {output = out, bytes = 6}
            assertEqual "the renderer ran with -o OUT" [RanProgram argv] calls
        , testCase
            ( "a renderer exiting nonzero is the report's failure: its exit, the last 20 of its 25 stderr lines,"
                <> " exit 1, and the text form folding a control in a tail line"
            )
            $ do
                let held = world {programs = Map.singleton defaultArgv (exitedWith 1 "" failedStderr)}
                (answer, _, _) <- runOn held sourceOnly
                report <- assertRight answer
                report @?= failedReport
                assertGolden "diagram-render-failed.json" report
                renderExit report @?= SubjectFailed
                let text = renderDiagram report
                assertVerdictAscii text
                -- The WARN line after the verdict, since the profile's line was prepended before the renderer
                -- read the source; then the tail's lines indented, the escape folded to ? and the tab kept.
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
                assertContains "the prepared source and the puppeteer config are under /s/diagrams" line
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
        , testCase "a renderer not found stops, exit 6, its program the stop line's site" $ do
            (answer, _, calls) <- runOn world {programs = Map.empty} sourceOnly
            failure <- assertLeft answer
            failure @?= RendererNotStarted (ProgramNotFound "mmdc")
            diagramErrorExit failure @?= Unreachable
            assertEqual "the run was asked for" [RanProgram defaultArgv] calls
            let stop = diagramStop "diagram render" "/s/diagrams" failure
            stop.site @?= "mmdc"
            assertContains "the profile's [diagram] renderer names it" $ renderStop stop
        , testCase "a scratch write refused stops, exit 6, before the renderer runs" $ do
            let held = world {writeRefused = \path -> if path == preparedPath then Just DiskFull else Nothing}
            (answer, _, calls) <- runOn held sourceOnly
            failure <- assertLeft answer
            failure @?= ScratchUnwritten FileFailure {path = preparedPath, problem = DiskFull}
            diagramErrorExit failure @?= Unreachable
            assertEqual "nothing run" [] calls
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
        , testCase "the exit list of render's help is the one its reports and errors end with, both ways, but 2 and 6" $
            filter (`notElem` [UsageError, Unreachable]) (nub everyExit) @?= map fst renderExitHelp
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
                (zip everyError [sourceT, sourceT, preparedT, "mmdc", "r", "docs/flow.png", "docs/flow.png"])
        ]
  where
    preparedT = T.pack preparedPath
    sourceT = T.pack source
    everyExit = map renderExit [renderedReport, failedReport] <> map diagramErrorExit everyError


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
        , initLine = initText
        , puppeteer = Puppeteer {headless = "new", args = ["--no-sandbox"]}
        }


-- | The config's JSON as puppeteer reads it.
configValue :: Value
configValue = object ["headless" .= ("new" :: Text), "args" .= (["--no-sandbox"] :: [Text])]


-- | The checkout's state dir.
stateDir :: StateDir
stateDir = StateDir "/s"


-- | The prepared source's path under the scratch dir.
preparedPath :: FilePath
preparedPath = "/s/diagrams/prepared/flow.mmd"


-- | The puppeteer config's path under the scratch dir.
configPath :: FilePath
configPath = "/s/diagrams/puppeteer.json"


-- | The renderer's argv for an image path.
rendererArgvFor :: FilePath -> Argv
rendererArgvFor out = Argv "mmdc" ["-i", T.pack preparedPath, "-o", T.pack out, "-p", T.pack configPath]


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


-- | The failing renderer's stderr: 25 lines, the 23rd holding a tab and
-- a control.
failedStderr :: ByteString
failedStderr = TE.encodeUtf8 $ T.unlines $ map stderrLine [1 .. 5] <> failedTail


-- | The last 20 lines of the failing renderer's stderr: its lines 6 to
-- 25, the 23rd holding a tab and an escape.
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


-- | The failed report with its init line's source changed.
failedWith :: InitLine -> RenderReport
failedWith initLine = RenderReport {source, initLine, outcome = failedReport.outcome}


-- | The failed report's verdict line.
failedVerdict :: Text
failedVerdict = "FAIL: the renderer exited 1 on docs/flow.mmd"


-- | One error of each kind, in the order the enumeration case states
-- their exits: the source not there and unreadable, a scratch file
-- unwritten, the renderer not found and not started, the image unread
-- and empty.
everyError :: [DiagramError]
everyError =
    [ SourceUnread FileFailure {path = source, problem = Missing}
    , SourceUnread FileFailure {path = source, problem = NoPermission}
    , ScratchUnwritten FileFailure {path = preparedPath, problem = DiskFull}
    , RendererNotStarted $ ProgramNotFound "mmdc"
    , RendererNotStarted $ ProgramNotStarted ProgramNotStartedData {program = "r", why = "exec format error"}
    , OutputUnread FileFailure {path = "docs/flow.png", problem = Missing}
    , OutputEmpty "docs/flow.png"
    ]


-- | Run @diagram render@ on the fakes over the world: its answer, the
-- world it left and the calls it made.
runOn :: World -> RenderOptions -> IO (Either DiagramError RenderReport, World, [FakeCall])
runOn held options =
    pure $ runPureEff $ runFake held $ runFilesFake $ runProcessFake $ render RenderInput {options, table, stateDir}
