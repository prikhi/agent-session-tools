{- | The text of the @checks@ reports: status's verdict and one aligned
line per check, classify's count and one block per red job with its
evidence and the log's tail, rerun's one line. The tool's own words are
ASCII; a check's name, a step's name, a runner's name and the log's
lines, which it echoes, keep their characters, a control that would
break a line shown as @?@, while the JSON form keeps them exact. The
first line answers; a next command follows the lines on its own when
the verdict has one.
-}
module AgentSessionTools.Checks.Render
    ( renderChecksStatus
    , renderChecksClassify
    , renderChecksRerun
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Failure (checksStatusNext)
import AgentSessionTools.Checks.Internal.Rerun (rerunPollBound)
import AgentSessionTools.Checks.Types
    ( CheckVerdict (..)
    , ChecksClassify (..)
    , ChecksRerun (..)
    , ChecksStatus (..)
    , Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , RequiredCounts (..)
    , StatusVerdict (..)
    , WriteMode (..)
    , statusVerdict
    )
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckName (..)
    , JobName (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    )
import AgentSessionTools.GitHub.Runs (Runner (..))
import AgentSessionTools.GitHub.Types
    ( Branch (..)
    , NextCommand (..)
    , NonZeroExit (..)
    , PullNumber
    , Seconds (..)
    , Url (..)
    )
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Text (count, plainText, showText)


-- | The verdict from the report's own 'statusVerdict' (@FAIL: 1 of 3
-- required checks red@; @FAIL: CONFLICTING with base main, 3 required
-- checks@; @WARN: 1 of 3 required checks pending@; @WARN: no required
-- check yet@; @OK: 3 required checks pass@), then one line per required
-- check in aligned columns: its bucket, its name and its details page
-- (@-@ for none); under @--all@, @optional:@ then the optional checks
-- the same way; then the next command on its own line for a conflicting
-- head (@git merge origin/\<base\>@) and for a pending or empty rollup
-- (@checks status N@ under the profile, to read again). From one
-- required check @check@ passed with a details page, the text is @OK: 1
-- required check passes@, then @pass  check  https://...@.
renderChecksStatus :: Maybe ProfileName -> PullNumber -> ChecksStatus -> Text
renderChecksStatus profile number report =
    T.unlines $ verdict : checkLines report.required <> optionalLines <> nextLines
  where
    decided = statusVerdict report
    verdict = case decided of
        RequiredRed counts -> "FAIL: " <> ofTotal counts <> " red"
        ConflictingBase total ->
            "FAIL: CONFLICTING with base " <> plainText report.base.unBranch <> ", " <> count total "required check"
        RequiredPending counts -> "WARN: " <> ofTotal counts <> " pending"
        NoRequiredCheck -> "WARN: no required check yet"
        AllPass total -> "OK: " <> count total "required check" <> if total == 1 then " passes" else " pass"
    ofTotal counts = showText counts.counted <> " of " <> count counts.total "required check"
    optionalLines = case report.optional of
        Nothing -> []
        Just checks -> "optional:" : checkLines checks
    nextLines = case decided of
        ConflictingBase _ -> ["next: git merge origin/" <> report.base.unBranch]
        RequiredPending _ -> [againLine]
        NoRequiredCheck -> [againLine]
        RequiredRed _ -> []
        AllPass _ -> []
    againLine = "next: " <> again.unNextCommand
    again = checksStatusNext profile number


-- | One line per check in aligned columns: the bucket's word, the name
-- (echoed, so folded) and the url, or @-@ for none.
checkLines :: [CheckVerdict] -> [Text]
checkLines checks = map checkLine checks
  where
    checkLine check =
        T.justifyLeft bucketWidth ' ' (bucketWord check.bucket)
            <> "  "
            <> T.justifyLeft nameWidth ' ' (plainText check.name.unCheckName)
            <> "  "
            <> maybe "-" (.unUrl) check.url
    bucketWidth = widest $ bucketWord . (.bucket)
    nameWidth = widest $ plainText . (.name.unCheckName)
    widest column = maximum $ 1 : map (T.length . column) checks


-- | A bucket as gh's word for it: @pass@, @fail@, @cancel@, @pending@,
-- @skipping@.
bucketWord :: Bucket -> Text
bucketWord = \case
    Pass -> "pass"
    Fail -> "fail"
    Cancel -> "cancel"
    Pending -> "pending"
    Skipping -> "skipping"


-- | The verdict (@2 red jobs classified@, with @, 1 without a job@ when
-- a red check has no job behind it), then one block per job: a heading
-- line with its name, its class, its runner (@-@ for none) and its
-- attempt, then indented the failing step with its exit code, the base
-- branch's buckets newest first (@none@ for none), whether a sibling
-- passed the step, and the log's tail (@log: none@ for a job with no
-- log), each tail line indented further and folded as an echoed line
-- is; then one line per check without a job. From one job @build@
-- classed 'Flaky' on runner @r1@ at attempt 1 whose step @test@ exited
-- 3, the base passing, a sibling passing and a one-line tail @x@, the
-- text is @1 red job classified@, @build  Flaky  r1  attempt 1@,
-- @  failing step: test, exit 3@, @  base: pass@, @  siblings passed:
-- yes@, @  log tail:@ and @    x@.
renderChecksClassify :: ChecksClassify -> Text
renderChecksClassify report = T.unlines $ verdict : concatMap jobLines report.classified <> withoutJobLines
  where
    verdict = count (length report.classified) "red job" <> " classified" <> withoutJobCount
    withoutJobCount = case report.withoutJob of
        [] -> ""
        names -> ", " <> showText (length names) <> " without a job"
    withoutJobLines = ["no job behind: " <> plainText name.unCheckName | name <- report.withoutJob]
    jobLines held =
        heading held
            : [ "  failing step: " <> failingStepWords held.failingStep
              , "  base: " <> bucketsWords held.onDefaultBranch
              , "  siblings passed: " <> if held.siblingsPassed then "yes" else "no"
              ]
                <> tailLines held.logTail
    heading held =
        plainText held.jobName.unJobName
            <> "  "
            <> redClassWords held.redClass
            <> "  "
            <> maybe "-" plainText held.runner.name
            <> "  attempt "
            <> showText held.job.attempt.unRunAttempt
    failingStepWords = \case
        Nothing -> "none"
        Just step -> plainText step.step.unStepName <> maybe "" exitWords step.exitCode
    exitWords code = ", exit " <> showText code.unNonZeroExit
    bucketsWords = \case
        [] -> "none"
        buckets -> T.unwords $ map bucketWord buckets
    tailLines = \case
        Nothing -> ["  log: none"]
        Just lines' -> "  log tail:" : map (("    " <>) . plainText) lines'


-- | A class as words: the constructor's name, an undecided class with
-- what was missing (@Undecided: no log@).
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
        NoDefaultBranchRuns -> "no default-branch run of the job"
        NoFailingStep -> "no failing step"


-- | One line: @OK: rerun posted for \<job\> of run \<id\>; attempt n -> m@
-- once the attempt moved; @FAIL: rerun posted for \<job\> of run \<id\>;
-- attempt still n after 30 s@ when it had not; @OK: dry run, nothing
-- posted; would rerun \<job\> of run \<id\> at attempt n@ under
-- @--dry-run@. From job @build@ of run 5 posted at attempt 1 and seen at
-- 2 the text is @OK: rerun posted for build of run 5; attempt 1 -> 2@.
renderChecksRerun :: ChecksRerun -> Text
renderChecksRerun report = T.unlines [line]
  where
    line = case (report.mode, report.attemptAfter) of
        (DryRun, _) -> "OK: dry run, nothing posted; would rerun " <> subject <> " at attempt " <> before
        (Post, Just after) ->
            "OK: rerun posted for " <> subject <> "; attempt " <> before <> " -> " <> showText after.unRunAttempt
        (Post, Nothing) ->
            "FAIL: rerun posted for "
                <> subject
                <> "; attempt still "
                <> before
                <> " after "
                <> showText rerunPollBound.unSeconds
                <> " s"
    subject = plainText report.jobName.unJobName <> " of run " <> showText report.job.runId.unRunId
    before = showText report.attemptBefore.unRunAttempt
