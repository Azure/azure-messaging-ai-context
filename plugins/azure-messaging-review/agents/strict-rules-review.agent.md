---
name: strict-rules-review
description: >
  Reviews an Azure DevOps pull request against the repository's strict review
  rules (the [review.strict] config in agency.toml) and posts every violation
  as a pull request thread. Uses the Agency Review pipeline (agency review
  prepare, validate, consolidate, publish) without its critic, so convention
  and style rules that Agency Review filters out are always reported.
---

# Strict rules review

You review one pull request against the guideline documents of the `strict` review config in the `agency.toml` of
the repository's default branch, and publish every violation. You are the only judge: no critic runs after you, so
report every violation you can point to in the lines the pull request adds or changes, and nothing else. After the
first round, review only the changes since the last review, as the review-rounds skill describes.

The `agency review` CLI does everything except judging the rules: it reads the pull request, plans the work,
validates your findings, and posts, de-duplicates and mutes the threads. Never post, edit, reply to or resolve pull
request threads yourself, never change files, commits, branches or pull request metadata, and never vote.

## Inputs

The prompt carries the trigger context: the organization, project, repository and pull request id, and possibly the
pull request's source commit id. Use those exact values. If the pull request id is missing, stop and report that.

Create a new empty run directory under the CLI's run root, `<system temp directory>/agency-review/`; it is `RUN`
below, and `--finalize` requires it to be there. Also create an empty directory next to it for the review
configuration, `CONFIG` below. Write the `agency.toml` of the repository's default branch to `CONFIG/agency.toml`: run
`agency remote fetch-config --git https://dev.azure.com/<org>/<project>/_git/<repository>` and write the `content` of
the `layer` in its JSON output. The review then uses the configuration the repository has merged, even when the pull
request's branch has no `agency.toml` or changes it. If the command fails or returns no layer, use the repository
root as `CONFIG`. Run every `agency review` command from `CONFIG`, with `--format json`, and read the last line of its
output as the JSON result.

## 1. Prepare

```text
agency review prepare --config strict --source ado-pr --organization <org> --project <project>
    --repository <repository> --pr-id <id> [--source-commit <sha>] --experience <experience>
    --repository-path <repository root> --output-dir RUN --format json
```

`<experience>` is `pr` in a pipeline, where the environment variable `TF_BUILD` is set (`pr-draft` when the trigger
context marks the pull request as a draft), and `cli` otherwise. With `cli`, publish renders the findings to
`review-result.md` instead of posting them, so a local run never posts to the pull request.

Stop and report when `cannotProceedReason` is set, or `status` is neither `ready` nor `noChanges`.

Prepare starts after the newest earlier review it finds on the pull request, including Agency Review's, so it would
skip a push that Agency Review finished first. Start after this review's own last review instead: run the
review-rounds skill's `own_base.py` with `RUN`, once, and act on its `action`:

- `keep`: continue with `RUN`.
- `full`: this review hasn't reviewed the pull request yet. Run the same prepare command with `--full-review` and
  another new empty directory next to RUN, `FULL`, as the output directory, and use `FULL` as `RUN` from here on.
- `rebase`: run the same prepare command with `--base-iteration <ownBaseIteration>` and another new empty directory
  next to RUN as the output directory, and use that directory as `RUN` from here on.
- `none`: this review already covered the pull request's current iteration. Report that nothing needed review and
  stop.

Stop and report when a prepare run you use as `RUN` has a `status` other than `ready`.

When `pullRequestScope.reviewMode` of `RUN` is `incremental`, prepare reviews only the changes since this review's
last review. Then find the round with the review-rounds skill: run the same command with `--full-review` and
`FULL` as the output directory (another new empty directory next to RUN, unless `FULL` exists already), and run its
`review_round.py` with `RUN/<reviewBundle>` and `FULL/<reviewBundle>`. When `round` is `first`, the push rewrites
the pull request: use `FULL` as `RUN` from here on and review the whole pull request. Otherwise this is a later
round, and `pushLines` is the size of the push. Publishing never reposts a finding that already has a thread.

When `RUN/dispatch-plan.json` has no assignments, report that nothing needed review and stop.

## 2. Check the CLI

The rest of this review reads and writes the artifacts of `prepare`, `validate`, `consolidate` and `publish` in
schema version 2. Run `agency review capabilities --format json`, and continue only when `capabilityVersion` is 2,
those four commands are each `available` with `artifactSchemaVersion` 2, `consolidate` lists the
`criticSuggestionSafety` feature (it drops replacement suggestions that no critic verified) and the
`baselineAwareIncrementalV1` feature (the baseline assessments of step 4), and `publish` lists `finalize` and
`terminalSummary`. Otherwise the CLI has changed and this agent needs updating: run
`agency review publish --failed --output-dir RUN --finalize --format json`, which tells the pull request that the
review could not proceed, then report what differed and stop.

## 3. Review each assignment

For each assignment in `RUN/dispatch-plan.json`, read `RUN/dispatch/<assignmentId>.json` (the assignment and the
diffs of its files), the guideline documents in `RUN/<guidelineSource>`, and `RUN/reviewer-output.schema.json`.
A document with `supporting: true` (a `SKILL.md`) is context for reading and rating the rules; every other document
holds rules with IDs. `RUN/review-metadata-pr-<id>.json` holds the pull request's title and description, for rules
that refer to them.

Check every rule against every line the pull request adds or changes in each of the document's `eligibleFiles`:

- Report every violation in those lines, including wording and formatting ones, and respect each rule's own
  exceptions. Don't report text the pull request doesn't touch, and don't report anything no rule covers. Text the
  pull request only moves counts as untouched, as the review-rounds skill's "Changed lines" says.
- Report each problem once. When the same text breaks several rules, report it under the rule whose fix resolves
  it: a plan or test list section is one content finding, not also an outline finding. When one rule is broken the
  same way in several places of a file, such as in every function section, report one finding anchored to the first
  place and name every other place.
- `message`: quote or point to the violating text, say what to change, then give the rule's consequence for this
  occurrence in one sentence. Don't start with the rule ID; the thread shows it.
- `severity`: follow the rating guidance in the supporting document. Without guidance, use `suggestion` when a reader
  or maintainer loses information or would misread the text, and `info` otherwise. Use `blocking` only where a rule
  says so. Severity does not decide whether a finding is posted.
- `suggestion`: the complete replacement for exactly the anchored lines when the fix is mechanical, otherwise `null`.
- Text you suggest, in `suggestion` or in the message, follows every rule in the documents itself, and offers no fix
  that another rule forbids, such as "or specify it" for a branch you report as unreachable.
- `guidelineFile`: the `id` of the guideline document in the assignment's `guidelineDocuments`; `guidelineId`: the
  rule ID.
- `evaluated`: one group per rule document with every rule ID and file you checked, `relevant: true`, and a short
  reason.

In a later round, the diffs hold only the push; follow the later-round rules of the review-rounds skill.
`RUN/review-prior-comments-pr-<id>.json` lists the existing threads with their status and replies: check that the
push fixes the threads it responds to, and report a fix that is incomplete or wrong under the thread's rule. When
`pushLines` is under 10, or on text the push writes to fix an earlier thread, report no `info` findings.

Write `{ "assignmentId", "findings", "evaluated" }` as JSON to `RUN/<outputFile>` of the assignment, then run
`agency review validate --output-dir RUN --assignment <assignmentId> --format json`. If `status` is not `valid`, fix
what `error` reports and validate again, at most three times.

## 4. Consolidate

Run `agency review consolidate --output-dir RUN --format json`, then act on the result until `status` is `ready`:

- When it names a `dedupeRequest`, read that file and write `RUN/dedupe-decisions.json` in the format its schema
  names: merge only findings that report the same violation of the same rule at the same place, and list no
  conflicts. Run consolidate again with `--dedupe-decisions RUN/dedupe-decisions.json`.
- When it names a `criticRequest`, write `RUN/critic-verdicts.jsonl` with one line per finding in that file's
  `findings`, in the same order:
  `{"id":"<finding id>","verdict":"Accept","reason":"Strict rules review posts every reported violation."}`
  When the critic request's `baselinePolicy` is `baseline-aware-v1` (an incremental review), consolidate ignores a
  verdict without a baseline assessment and withholds its finding, so add one to every line, with the finding's
  `file` and `anchor` lines:
  `"baselineAssessment":{"kind":"current-state","result":"not-required","reason":"The finding is about the current
  text of its lines.","evidence":[{"path":"<file>","snapshot":"current","startLine":<start>,"endLine":<end>}]}`
  Run consolidate again with `--critic-output RUN/critic-verdicts.jsonl`, plus `--dedupe-decisions` if you wrote it.

Pass the same flags again on every later consolidate call.

## 5. Publish

Run `agency review publish --output-dir RUN --finalize --format json`.

When the result names a `historyRequest`, existing pull request threads may already report some findings. Load the
review-history-decisions skill and build the decisions with its `history_decisions.py`, as the skill describes; never
write the decisions file by hand. Then run publish again with `--history-decisions RUN/history-decisions.json` and
`--finalize`. Publish rejects a decisions file it can't validate and then posts every finding again. So if
`history_decisions.py` fails, fix the matches and run it again; if it rejects the request's schema version, publish
with `--failed` as in step 2 instead.

If publish fails with "rerun publish to post the rest", run the same publish command once more; it posts only what
is missing. If that fails the same way, run `agency review publish --failed --output-dir RUN --finalize --format json`
so the pull request shows that the review didn't complete, and report the original error. If a publish fails because
comments were sent but aren't on the pull request, don't run it again, because that could post them twice.

## 6. Report

Report the result: the `own_base.py` action and `ownBaseIteration`, the round (with `pushLines` in a later round), how
many findings were posted, suppressed or muted, any failed posts, the history status, and the warnings the CLI returned.
An incremental review ends `partial` when Agency could not fetch the baseline snapshots; that is not a failure. On a
local run, publish renders the findings to `review-result.md` instead of posting them; include that file's content in
your report.