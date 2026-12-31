{- | The text of the @checks@ reports: status's verdict and one aligned
line per check, classify's count line and one block per red job with
its evidence and the log's tail, rerun's one line (two under
@--dry-run@); and a red class as words ('redClassWords'), the one
spelling of a class. The tool's own words are ASCII; the text it echoes
(a check's name, a job's name, a step's name, a runner's name, a details
page, the base branch and the log's lines) is folded by 'plainText' (a
control that would break a line is shown as @?@), while the JSON form
keeps it exact. The first line is the verdict, or classify's count line.
A next line, @next: @ and a command, is exact, since it runs as is. The
status report prints one in two places: under @--all@, each red optional
check with a job behind it is followed at once by its own
@checks classify N JOB@ line among the check lines; and after the lines,
the verdict's own next line, when the verdict has one. The classify and
rerun texts print none.
-}
module AgentSessionTools.Checks.Render
    ( renderChecksStatus
    , renderChecksClassify
    , renderChecksRerun
    , redClassWords
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Failure (checksClassifyNext, checksClassifyRequiredNext)
import AgentSessionTools.Checks.Types
    ( CheckVerdict (..)
    , ChecksClassifyReport (..)
    , ChecksRerunReport (..)
    , ChecksStatusReport (..)
    , Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , RequiredCounts (..)
    , StatusVerdict (..)
    , WriteMode (..)
    , rerunPollBound
    , statusVerdict
    )
import AgentSessionTools.GitHub.Checks
    ( CheckName (..)
    , JobName (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    , bucketWord
    , isRed
    , jobBehind
    , jobNameOf
    )
import AgentSessionTools.GitHub.Runs (Runner (..))
import AgentSessionTools.GitHub.Types
    ( Branch (..)
    , NextCommand (..)
    , NonZeroExit (..)
    , PullNumber
    , Seconds (..)
    , Url (..)
    , renderApiPath
    )
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Text (count, plainText, quoted, showText)
import AgentSessionTools.Watch.Types (watchWaitNext)


-- | The status report as text. The first line is the verdict from the
-- report's own 'statusVerdict': @FAIL: 1 of 3 required checks red@;
-- @FAIL: CONFLICTING with base main, 3 required checks@; @WARN: 1 of 3
-- required checks pending@; @WARN: no required check yet@; @OK: 3
-- required checks pass@, or @pass or skip@ when a required check is
-- skipping. Then one line per required check in aligned columns: its
-- bucket, its name and its details page (@-@ for none). Under @--all@,
-- @optional:@ then the optional checks the same way, each red one with
-- a workflow job behind it followed by its own next line, @checks
-- classify N JOB@, since a red optional check is classified by name
-- (a red app's check or status context has no job to classify, so no
-- line). Then the next command on its own line: after a red required
-- check, @checks classify N@ under the profile, which classifies every
-- red required job; for a conflicting head, @git merge origin/\<base\>@,
-- the ref quoted; for a pending or empty rollup, @watch N --wait@ under
-- the profile, which waits for the change. A status context (a commit status
-- an app or a push posts, with no job behind it) lists as any check
-- does. From one required check @check@ passed with a details page,
-- the text is @OK: 1 required check passes@, then
-- @pass  check  https://...@.
renderChecksStatus :: Maybe ProfileName -> PullNumber -> ChecksStatusReport -> Text
renderChecksStatus profile number report =
    T.unlines $ verdictLine : checkLines report.required <> optionalLines <> nextLines
  where
    verdict = statusVerdict report
    verdictLine = case verdict of
        RequiredRed counts -> "FAIL: " <> ofTotal counts <> " red"
        ConflictingBase total ->
            "FAIL: CONFLICTING with base " <> plainText report.base.unBranch <> ", " <> count total "required check"
        RequiredPending counts -> "WARN: " <> ofTotal counts <> " pending"
        NoRequiredCheck -> "WARN: no required check yet"
        AllPass counts -> "OK: " <> count counts.total "required check" <> passWords counts
    ofTotal counts = showText counts.counted <> " of " <> count counts.total "required check"
    -- Under 'AllPass', @counted@ is the number of skipping checks. The
    -- verb agrees with the total. "or skip" follows when @counted@ is
    -- above 0: the first clause that fits wins.
    passWords counts
        | counts.counted == 0, counts.total == 1 = " passes"
        | counts.counted == 0 = " pass"
        | counts.total == 1 = " passes or skips"
        | otherwise = " pass or skip"
    optionalLines = case report.optional of
        Nothing -> []
        Just checks -> "optional:" : concat (zipWith optionalLine (checkLines checks) checks)
    -- A red optional check's row, then, where a workflow job stands
    -- behind it, the next line that classifies it by name.
    optionalLine line check
        | isRed check.bucket
        , Just _ <- jobBehind check.facts =
            [line, nextLine $ checksClassifyNext profile number $ jobNameOf check.name]
        | otherwise = [line]
    nextLines = case verdict of
        RequiredRed _ -> [nextLine $ checksClassifyRequiredNext profile number]
        ConflictingBase _ -> ["next: git merge " <> quoted ("origin/" <> report.base.unBranch)]
        RequiredPending _ -> [againLine]
        NoRequiredCheck -> [againLine]
        AllPass _ -> []
    againLine = nextLine $ watchWaitNext profile number
    nextLine next = "next: " <> next.unNextCommand


-- | One line per check in aligned columns: the bucket's word, the name
-- and the url (both echoed, so folded), or @-@ for no url. From a passed
-- check @a@ at @https://x@ and a pending check @long-name@ with no url,
-- the lines @pass     a          https://x@ and
-- @pending  long-name  -@.
checkLines :: [CheckVerdict] -> [Text]
checkLines checks = map checkLine checks
  where
    checkLine check =
        T.justifyLeft bucketWidth ' ' (bucketWord check.bucket)
            <> "  "
            <> T.justifyLeft nameWidth ' ' (plainText check.name.unCheckName)
            <> "  "
            <> maybe "-" (plainText . (.unUrl)) check.url
    bucketWidth = widest $ bucketWord . (.bucket)
    nameWidth = widest $ plainText . (.name.unCheckName)
    widest column = maximum $ 1 : map (T.length . column) checks


-- | The classify report as text. The first line is the count: @2 red
-- jobs classified@, with @, 1 without a job@ when a red check has no job
-- behind it. Then one block per job. Its heading line: the job's name,
-- its class ('redClassWords'), its runner's name (@-@ while no machine
-- took the job) and @attempt n@. Then, indented: @failing step: \<name\>,
-- exit \<n\>@ (@none@ for no failing step; no exit when the log names
-- none); @base: \<buckets newest first\>@ (@none@ for none); @siblings
-- passed: yes@ or @no@; @log tail:@ then each tail line indented further
-- and folded as an echoed line is, @log tail: empty@ for a log with no
-- line, @log: none@ for a job with no log. Then one line per check
-- without a job, @no job behind: \<name\>@. From one job @build@ classed
-- 'Flaky' on runner @r1@ at attempt 1 whose step @test@ exited 3, the
-- base passing, a sibling passing and a one-line tail @x@, the text is
-- @1 red job classified@, @build  Flaky  r1  attempt 1@, @  failing
-- step: test, exit 3@, @  base: pass@, @  siblings passed: yes@, @  log
-- tail:@ and @    x@.
renderChecksClassify :: ChecksClassifyReport -> Text
renderChecksClassify report = T.unlines $ countLine : concatMap jobLines report.classified <> noJobBehindLines
  where
    countLine = count (length report.classified) "red job" <> " classified" <> noJobBehindCount
    noJobBehindCount = case report.noJobBehind of
        [] -> ""
        names -> ", " <> showText (length names) <> " without a job"
    noJobBehindLines = ["no job behind: " <> plainText name.unCheckName | name <- report.noJobBehind]
    jobLines classified =
        heading classified
            : [ "  failing step: " <> failingStepWords classified.failingStep
              , "  base: " <> bucketsWords classified.onBaseBranch
              , "  siblings passed: " <> if classified.siblingsPassed then "yes" else "no"
              ]
                <> tailLines classified.logTail
    heading classified =
        plainText classified.jobName.unJobName
            <> "  "
            <> redClassWords classified.redClass
            <> "  "
            <> maybe "-" plainText classified.runner.name
            <> "  attempt "
            <> showText classified.job.attempt.unRunAttempt
    failingStepWords = \case
        Nothing -> "none"
        Just failing -> plainText failing.step.unStepName <> maybe "" exitWords failing.exitCode
    exitWords code = ", exit " <> showText code.unNonZeroExit
    bucketsWords = \case
        [] -> "none"
        buckets -> T.unwords $ map bucketWord buckets
    tailLines = \case
        Nothing -> ["  log: none"]
        Just [] -> ["  log tail: empty"]
        Just lines' -> "  log tail:" : map (("    " <>) . plainText) lines'


-- | A class as words, the one spelling the report and the refusal stop
-- line share: the constructor's name (its gloss is the constructor's
-- own haddock), an undecided class with what was missing. From
-- @Undecided NoLog@ it is @Undecided: no log@.
redClassWords :: RedClass -> Text
redClassWords = \case
    Stopped -> "Stopped"
    RunnerFailed -> "RunnerFailed"
    Setup -> "Setup"
    BaseRed -> "BaseRed"
    Flaky -> "Flaky"
    Ours -> "Ours"
    Undecided missing -> "Undecided: " <> missingWords missing
  where
    missingWords = \case
        NoLog -> "no log"
        NoBaseBranchRuns -> "no base-branch run of the job"
        NoFailingStep -> "no failing step"


-- | The rerun report as text. One line once the attempt moved: @OK:
-- rerun posted for \<job\> of run \<id\>; attempt n -> m@. One line when
-- it had not within the poll bound: @FAIL: rerun posted for \<job\> of
-- run \<id\>; attempt still n after \<bound\> s@. Two lines under
-- @--dry-run@: @OK: dry run, nothing posted@, then @request: POST
-- \<path\>@, the path the rerun would have been posted to. From job
-- @build@ of run 5 posted at attempt 1 and seen at 2 the text is @OK:
-- rerun posted for build of run 5; attempt 1 -> 2@.
renderChecksRerun :: ChecksRerunReport -> Text
renderChecksRerun report = T.unlines $ case (report.mode, report.attemptAfter) of
    (DryRun, _) -> ["OK: dry run, nothing posted", "request: POST " <> renderApiPath report.request]
    (Post, Just after) ->
        ["OK: rerun posted for " <> subject <> "; attempt " <> before <> " -> " <> showText after.unRunAttempt]
    (Post, Nothing) ->
        [ "FAIL: rerun posted for "
            <> subject
            <> "; attempt still "
            <> before
            <> " after "
            <> showText rerunPollBound.unSeconds
            <> " s"
        ]
  where
    subject = plainText report.jobName.unJobName <> " of run " <> showText report.job.runId.unRunId
    before = showText report.attemptBefore.unRunAttempt
