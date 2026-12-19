---
description: >-
  Reviews a pull request the way the strict rules review does on Azure DevOps: the convention rules of
  [review.strict] in plugins/azure-messaging-review/review.toml, with every violation posted. Each finding is a
  review thread that blocks merging until it is fixed or resolved.
on:
  workflow_call:
  # A run that gh-aw blocks for its compiler version fails without opening an issue in the reviewed repository.
  report-blocked-version: false
permissions:
  contents: read
  pull-requests: read
  copilot-requests: write
engine:
  id: copilot
  # One review at a time per pull request, not per repository. (github.workflow is the caller's name here.)
  concurrency:
    group: "gh-aw-copilot-azure-messaging-strict-review-${{ github.event.pull_request.number }}"
  model: gpt-6.1-sol
# Embed the instructions in the lock file: a repository that calls this workflow has no copy of them.
inlined-imports: true
imports:
  - shared/azure-messaging-review.md
safe-outputs:
  # Failures show in the workflow run; don't open issues in the reviewed repository.
  report-issues: false
  create-pull-request-review-comment:
    max: 100
  submit-pull-request-review:
    max: 1
    allowed-events: [COMMENT]
timeout-minutes: 50
max-ai-credits: 1000
max-daily-ai-credits: 20000
---

# Azure Messaging strict rules review

You check a pull request in an Azure Messaging repository against the team's convention rules: naming, formatting,
structure and marker syntax. Every violation must be fixed or explicitly resolved by a person, so report every one.

## What to review

- Only the changed files that match `[review.strict]` `filePatterns` in `review.toml`; a pattern starting with `!`
  excludes files. When the pull request changes none, call `noop` and submit no review: with no review to start
  from, a later push that adds such files gets a first round, which reviews them all.
- Only the guidelines of `[review.strict]` in `review.toml` (see "The rules" below), each on the changed files it
  applies to. Don't do a general code review.

## Report every violation

- Report each violation in what the pull request adds or changes, however minor, and respect each rule's own
  exceptions.
- Drop a finding only when the rule doesn't apply to that text, the text doesn't break it, the pull request didn't
  add or change the text, or the review-rounds skill's "Earlier threads and other findings" says not to report it.
- Report each problem once. When the same text breaks several rules, report it under the rule whose fix resolves it:
  a plan or test list section is one content finding, not also an outline finding. When one rule is broken the same
  way in several places of a file, such as in every function section, report one finding on the first place and name
  every other place.
- Rate each finding as the skill says. Without guidance, use `suggestion` when a reader or maintainer loses
  information or would misread the text, and `info` otherwise. Use `blocking` only where a rule says so.
