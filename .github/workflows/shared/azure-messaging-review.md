---
# Shared by azure-messaging-review.md and azure-messaging-strict-review.md: the tools, the rules checkout and the
# instructions both reviews follow. Not a workflow on its own.
tools:
  github:
    toolsets: [pull_requests, repos]
    # On public repositories gh-aw hides pull request content below "approved" integrity, which includes the changes
    # under review. Only users with write access start the reviews, and the agent can only post review comments.
    min-integrity: none
  bash: ["cat", "head", "tail", "grep", "ls", "find", "wc", "sort", "git diff:*", "git show:*", "git log:*"]
pre-agent-steps:
  # The rules from the same commit of Azure/azure-messaging-ai-context as this workflow, so a repository that pins
  # the workflow to a commit also pins the rules.
  - name: Check out the review rules
    uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
    with:
      repository: Azure/azure-messaging-ai-context
      ref: ${{ job.workflow_sha }}
      path: .azure-messaging-review
      sparse-checkout: plugins/azure-messaging-review
      persist-credentials: false
  # The review round, as skills/review-rounds describes: from this workflow's last review on the pull request.
  - name: Decide the review round
    env:
      GH_TOKEN: ${{ github.token }}
      PR_NUMBER: ${{ github.event.pull_request.number }}
      HEAD_SHA: ${{ github.event.pull_request.head.sha }}
    run: >-
      python3 .azure-messaging-review/plugins/azure-messaging-review/skills/review-rounds/github_review_round.py
      > .azure-messaging-review/round.json
---

## The pull request

Review pull request #${{ github.event.pull_request.number }} in ${{ github.repository }}. The workspace is a
checkout of the pull request's changes. Get the pull request, its changed files and its diff with the GitHub tools
(`pull_request_read`), and read whole files from the workspace when you need more context than the diff.

Skip files under `deps/` (submodules of other repositories), generated files, and the `.azure-messaging-review`
folder, which holds the rules, not the pull request's changes.

## The rules

The rules are in `.azure-messaging-review/plugins/azure-messaging-review/`:

- `review.toml` lists the guidelines of each review. A guideline source `azure-messaging-review:<name>` is the skill
  in `skills/<name>/`.
- Each skill's `SKILL.md` gives the background a reviewer needs and how to rate a violation. Read it before you apply
  the skill's rules.
- Each file in a skill's `reference/` folder holds rules: a frontmatter `applyTo` list of globs, then one section per
  rule with an ID, a title, the rule text and a `Why:` line. A file applies only to changed files that match one of
  its `applyTo` globs; in these globs `**` also matches no folder at all.

If the repository has an `agency.toml` on its default branch, read it from there with `get_file_contents` (not from
the pull request): its `[[review.<name>.guidelines]]` add to the ones in `review.toml`, and its
`additionalInstructions` add to the instructions below. Read the repository's `.github/copilot-instructions.md` too,
when it has one; where it disagrees with the rules, follow the rules.

The guidelines are mandatory team rules, not preferences, and the team wants every violation reported. Each rule's
text, and its `Why:` line, states the consequence of a violation: treat it as the impact of every occurrence the pull
request adds or changes. Check only text and code the pull request adds or changes, unless a rule says otherwise; text
it only moves counts as unchanged, as the review-rounds skill's "Changed lines" says.

## The review round

Read `.azure-messaging-review/plugins/azure-messaging-review/skills/review-rounds/SKILL.md`, then
`.azure-messaging-review/round.json`, which gives this review's `round`:

- `first`: review everything the pull request changes, as the rest of these instructions say.
- `later`: review the push, the changes from `lastReviewCommit` to `headCommit` (`git diff <lastReviewCommit>
  <headCommit> -- <file>` for each file the pull request changes), in the context of the whole pull request, as the
  skill's "Later rounds" says. Wherever these instructions say what the pull request adds or changes, read what the
  push adds or changes. With `pushLines` under 10, or on text the push writes to fix an earlier thread, report only
  `blocking` and `suggestion` findings.

Start the review body with the round, for example "Later round: a push of 12 of the pull request's 480 changed lines".

## Threads already on the pull request

Read the review comments already on the pull request (`pull_request_read` with `get_review_comments`). Don't report a
problem that a thread, resolved or not, already reports at the same place, even in other words: a person already fixed
it, or decided not to. Follow the review-rounds skill's "Earlier threads and other findings": don't ask to undo what a
thread asked for, whether a person or a review raised it, and keep your findings on the same text consistent.

## Posting the findings

Each finding becomes one review thread, and the repository requires every thread to be resolved before the pull
request can merge. So report each problem once, and only problems you can point to. When one rule is broken the same
way in several places of a file, such as in every function section, post one finding on the first place and name
every other place.

- Post each finding with `create_pull_request_review_comment` on the line it is about, in the new version of the
  file (`side: RIGHT`). Use `start_line` and `line` for a range. A comment must be on a line inside a hunk of the
  pull request's diff, in a file the pull request changes; any other comment ends up in the review body or is
  dropped, and doesn't block merging. So:
  - for a problem in text of a changed file that the diff doesn't show, use the nearest line inside a hunk of the
    same file and quote the text;
  - for a problem in a file the pull request doesn't change, use the changed line that causes it, and name the
    other file and line.
- Write the body as: the rule ID in bold (or **General** for a finding no rule covers), then ` - <severity>`, a
  blank line, the problem in one or two sentences that quote or point to the text, the consequence for this
  occurrence in one sentence, and the fix. Severity is `blocking`, `suggestion` or `info`, as the skill says. A fix you
  suggest follows every rule itself, and offers no fix another rule forbids, such as "or specify it" for a branch you
  report as unreachable; check its text as the review-rounds skill says, or describe the change instead.
- When you have more findings than you may post, post the most severe ones and list the rest in the review body.
- Then call `submit_pull_request_review` once, with event `COMMENT` and a body that gives the number of findings by
  severity and says that each thread blocks merging until someone fixes the problem or resolves the thread.
- With no findings, still submit the review, with a body that says there are none: the next review starts from the
  commit of this one. (The strict review's `noop` for a pull request that changes no file it covers is the one
  exception.)
