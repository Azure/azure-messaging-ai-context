# azure-messaging-review

Review rules for the Azure Messaging C repositories, and the agent that enforces
the strict ones. Two reviews run on every pull request in the repositories that
opt in, and both post findings as pull request threads:

- **Agency Review** ([docs](https://eng.ms/docs/agency/partners/agencyreview/agency-review))
  runs its general review plus the rules that need judgment, such as whether a
  design is complete and matches the code. Its critic re-checks every finding
  against the code and drops the ones it judges immaterial or wrong. The critic
  can't be configured.
- **The strict rules review** (`agents/strict-rules-review.agent.md`) runs the
  convention rules. It uses the same `agency review` CLI pipeline with every
  finding accepted, so every violation is posted, including wording and
  formatting ones that the critic would drop. It depends on that pipeline's
  file formats, so it checks their versions first and, when they change, tells
  the pull request that the review could not proceed.

Both reviews check everything the pull request changes when it is published.
After each push, they review only the push, in the context of the whole pull
request: whether it fixes the threads it responds to and whether its own lines
are right, with fewer nits on a small push. The strict rules review runs as its
own service principal, so Agency Review doesn't take its posts for its own
earlier reviews (see [Using the plugin](#using-the-plugin)). A push that
changes more than a quarter of the pull request gets a first-round review: the
strict rules review checks the whole pull request again, and Agency Review
checks the push as strictly as a first review. `skills/review-rounds`
describes the rounds. In every round, neither review asks to undo what a
thread of the pull request asked for, whether a person or a review raised
it, and the findings of one review on the same text agree.

Agency Review runs only in Azure DevOps. GitHub repositories run the same rules
with two GitHub Agentic Workflows instead; see
[GitHub repositories](#github-repositories).

The plugin also has three authoring skills that make an agent write
requirements docs, code and unit tests that pass these reviews; see
[Authoring skills](#authoring-skills).

## Layout

```
plugins/azure-messaging-review/
├── plugin.json                    # Plugin manifest
├── agency.json                    # Agency metadata (pluginId, engines)
├── review.toml                    # Shared Agency Review config, imported by each repository
├── agents/
│   └── strict-rules-review.agent.md
└── skills/                        # One skill per rule family, plus the authoring skills
    ├── ctest-guidelines/
    │   ├── SKILL.md               # Context for reviewers
    │   └── reference/
    │       └── parameterized-tests.guidelines.md
    ├── design-doc-conventions/
    │   ├── SKILL.md
    │   └── reference/
    │       └── design_doc_conventions.md
    ├── design-doc-guidelines/
    │   ├── SKILL.md
    │   └── reference/
    │       └── design_doc_guidelines.md
    ├── existing-design-conventions/
    │   ├── SKILL.md
    │   └── reference/
    │       └── existing_design_conventions.md
    ├── existing-design-guidelines/
    │   ├── SKILL.md
    │   └── reference/
    │       └── existing_design_guidelines.md
    ├── srs-conventions/
    │   ├── SKILL.md
    │   └── reference/
    │       └── srs_conventions.md
    ├── srs-guidelines/
    │   ├── SKILL.md
    │   └── reference/
    │       └── srs_guidelines.md
    ├── srs-traceability/
    │   ├── SKILL.md
    │   └── reference/
    │       └── srs_traceability.md
    ├── review-history-decisions/  # Used by strict-rules-review, not a rule family
    │   ├── SKILL.md
    │   └── history_decisions.py
    ├── review-rounds/             # Used by strict-rules-review and the GitHub workflows, not a rule family
    │   ├── SKILL.md
    │   ├── github_review_round.py
    │   └── review_round.py
    ├── write-requirements/        # Authoring skills, not rule families
    │   └── SKILL.md
    ├── implement-requirements/
    │   └── SKILL.md
    └── write-unit-tests/
        └── SKILL.md
```

Each rule skill is one family of rules. Its `SKILL.md` gives reviewers background,
and each file in `reference/` holds rules in the
[guideline format](https://eng.ms/docs/agency/partners/agencyreview/agency-review#guidelines):
a frontmatter `applyTo` glob that limits which changed files the file applies
to, then one section per rule with a stable ID.

## Rules

| Skill                         | Rules                                                           | Review        |
|-------------------------------|-----------------------------------------------------------------|---------------|
| `ctest-guidelines`            | `CTEST-PARAM-001` and `CTEST-PARAM-002`                         | Strict rules  |
| `design-doc-conventions`      | `DD-OUTLINE`, `DD-ORDER`, `DD-CONTENT`, `DD-WORDS`, `DD-FORMAT` | Strict rules  |
| `design-doc-guidelines`       | `DD-TYPE`, `DD-DESIGN`, `DD-DEPTH`                              | Agency Review |
| `existing-design-conventions` | `ED-SHAPE`, `ED-LINKS`, `ED-DIAGRAMS`                           | Strict rules  |
| `existing-design-guidelines`  | `ED-CODE`, `ED-DEPTH`                                           | Agency Review |
| `srs-conventions`             | 44 `SRS-*` conventions for requirements docs                    | Strict rules  |
| `srs-guidelines`              | 36 `SRS-*` rules for requirements docs                          | Both          |
| `srs-traceability`            | 4 `SRS-*` rules for the code of specified modules               | Agency Review |

The ctest rules apply to `**/tests/**/*.c` and `**/tests/**/*.cpp`, and the
design doc rules to `**/doc/design/**/*.md`, `**/*design*.md` and
`**/*Design*.md`. The SRS rules apply to `**/devdoc/**/*_requirements.md`,
and the SRS traceability rules to C, C++, Rust and C# source files.

The design doc rules and conventions are also what the
[write-design-doc](../../.github/skills/write-design-doc/SKILL.md),
[document-existing-design](../../.github/skills/document-existing-design/SKILL.md) and
[review-design-doc](../../.github/skills/review-design-doc/SKILL.md) skills
follow, so a change to a rule changes those skills too. The existing-design rules
apply only to docs that describe how the system works today, which have a
`Verified against code at` line under their title; the DD-TYPE, DD-OUTLINE,
DD-DESIGN and DD-DEPTH rules apply only to docs that propose a change.

The SRS rules come from the review threads on requirements docs in the Azure
Messaging repositories between May and November 2026, and the SRS sections of
`.github/general_coding_instructions.md` follow them. The deterministic ones,
such as the Exposed API matching the header, move to `repo_validation` in
c-build-tools as checks are added there.

## Adding a rule

- Add a rule to an existing file in a skill's `reference/` folder, or add a new
  file there with its own `applyTo`.
- Pick the review by the rule:
  - A rule whose every violation must be fixed or resolved by a person, such
    as a naming, formatting, structure or marker syntax convention, goes in a
    skill of the strict rules review.
  - A rule that needs judgment against the code, where a reviewer can be wrong,
    goes in a skill of Agency Review, whose critic filters out wrong findings.
    The SRS traceability rules, which compare the code with its requirements,
    are of this kind.
- Add a new skill for a new family of rules, then add it to the
  `[[review.strict.guidelines]]` or `[[review.default.guidelines]]` list in
  `review.toml`, or in the `agency.toml` of a repository that alone should use
  it. A skill can be in both when one pass misses too many violations, as
  `srs-guidelines` is: each review skips findings that an existing thread
  already reports, so the second pass mostly adds what the first missed.
- A skill in the strict rules review also needs the `applyTo` globs of its
  files in `[review.strict]` `filePatterns`, plus each without `**/`, since
  `**` there can't match zero folders; the review skips any other file.
- Give each rule a new, unique ID and never reuse a retired one.
- End each rule with a `Why:` line that states the consequence of a violation.
  Reviewers quote it as the impact of a finding.
- When the rule is one that reviews flag often, add it to the checks of the
  matching authoring skill.

## Authoring skills

| Skill                    | Use                                                          |
|--------------------------|--------------------------------------------------------------|
| `write-requirements`     | Write or change a requirements doc                           |
| `implement-requirements` | Write or change the code of a module with a requirements doc |
| `write-unit-tests`       | Write or change the unit tests of such a module              |

They cover C, C# and Rust. Each points the agent at the rule files the reviews
use, orders the work, and ends with a check against the rules the reviews flag
most. Review configs don't list them, so they don't change what the reviews
check.

The skills load in every `agency copilot` session in a repository whose
`agency.toml` loads the plugin, and the agent picks the matching one when a task
writes a requirements doc, code or unit tests, without being asked to. A plain
`copilot` session loads them with `--plugin-dir <path to this folder>`.

## Using the plugin

Azure DevOps repositories load the plugin from the Azure DevOps mirror of this
repository,
[msazure/One/Azure-Messaging-AI-Context](https://dev.azure.com/msazure/One/_git/Azure-Messaging-AI-Context),
whose `upstream/master` branch follows this repository's `master`. Agency jobs
can't load plugins from the `Azure` GitHub organization yet. Pin the plugin and
`review.toml` to the same reviewed commit of that branch, so a pull request
can't change the agent or the rules that review it. Taking a newer version means
changing that commit everywhere it appears.

`.azuredevops/policies/agency-triggers.yml`, with the plugin spec
`ado-git:msazure/One/Azure-Messaging-AI-Context:plugins/azure-messaging-review@<commit>`:

```yaml
configuration:
  agencyTriggers:
  - name: agency-review
    eventTypes:
    - "PullRequestPublished"
    selfTriggering: allow
    job:
      prompt: "Run a full review of this pull request: review every change in the pull request."
      agent:
        name: "agency-code-review"
        pluginName: "agency-review"
        type: Company
      plugins:
      - name: "agency-review"
        type: Company
      - name: "<plugin spec>"
        type: Spec
      modelConfiguration:
        model: claude-opus-5.5
        reasoningEffort: xhigh
  - name: agency-review-push
    eventTypes:
    - "PullRequestCommitPublished"
    selfTriggering: allow
    job:
      agent:
        name: "agency-code-review"
        pluginName: "agency-review"
        type: Company
      plugins:
      - name: "agency-review"
        type: Company
      - name: "<plugin spec>"
        type: Spec
      modelConfiguration:
        model: claude-opus-5.5
        reasoningEffort: xhigh
  - name: strict-rules-review
    eventTypes:
    - "PullRequestPublished"
    - "PullRequestCommitPublished"
    selfTriggering: allow
    identity:
      clientId: "<service principal client ID>"
    job:
      agent:
        name: "ado-git:msazure/One/Azure-Messaging-AI-Context:plugins/azure-messaging-review/agents/strict-rules-review@<commit>"
        type: Spec
      plugins:
      - name: "<plugin spec>"
        type: Spec
      modelConfiguration:
        model: gpt-6.1-sol
```

Agency Review reviews the whole pull request when it's published
(`agency-review`), then on each later push the changes since the newest
iteration in its earlier reviews (`agency-review-push`). Agency runs the
built-in Agency Review, bundled with the Agency CLI, for triggers that don't pin
a plugin version; it can't read the pull request's threads itself, so the push
trigger has no prompt and Agency Review chooses where to start. It counts the
threads and run summaries that Agency's own app posted as its earlier reviews,
so a strict rules review posting as that app could make it skip a push the strict
review finished first. The strict rules review therefore runs as its own service
principal (`identity.clientId`), and its posts have their own author. As that
principal, the strict rules review starts after its own last review and doesn't
count Agency Review's, so neither review skips a push the other finished first.
A local run as a user does count the posts of Agency's app, so it can start
later than the triggered review would. The publish trigger asks for a full
review, so a pull request set back to draft and published again gets one too.

The service principal (ours is `azure-messaging-strict-review`) needs, as
[Onboarding a service principal for triggers and schedules](https://eng.ms/docs/agency/azuredevops/agency-byo-service-principal-onboarding)
describes:

- an Entra app registration in the Microsoft corporate tenant, with Agency's
  repository-consent credential for each repository and its token-consent
  credential;
- in Azure DevOps, project-level information on the project, Read and Contribute
  to pull requests on each reviewed repository, and the Basic access level;
- Read on
  [Azure-Messaging-AI-Context](https://dev.azure.com/msazure/One/_git/Azure-Messaging-AI-Context):
  Agency loads the pinned plugin and agent from it as the principal, and without
  it the trigger never starts.

Each job sets its model, which its reviewers inherit. On four past pull requests,
Agency Review on `claude-opus-5.5` at `xhigh` found about 20% more real problems
than on the default `gpt-5.6-sol`, at about 1.7 times its cost. The strict rules
review on `gpt-6.1-sol` found nearly as much as on `claude-opus-5.5`, at a fifth
of the cost.

`selfTriggering: allow` also reviews pull requests that a bot or an agent
publishes or pushes to, such as those of the AI Agent Pool: by default a trigger
ignores events from an automated identity, whoever authored the pull request.
The reviews only post comments, so they never trigger themselves.

`agency.toml` imports `review.toml` and loads the plugin, both at the same
commit, and adds what only this repository needs:

```toml
[[remote_config]]
git = "https://dev.azure.com/msazure/One/_git/Azure-Messaging-AI-Context"
rev = "<commit>"
path = "plugins/azure-messaging-review/review.toml"

[plugins]
default = ["<plugin spec>"]
```

`review.toml` sets `mergeStrategy = "merge"`, so a repository's own
`[[review.<name>.guidelines]]` and `guidelinesReviewer.additionalInstructions`
are added to the shared ones; its other settings replace the shared values. Run
`agency config list --show-source` to see where each value comes from. In a
pull request review, a failure to fetch `review.toml` is only a warning, and the
review runs without the shared settings. The strict rules review reads
`agency.toml` from the default branch, not from the pull request's branch, so it
also reviews branches created before the repository added the file.

`muteBelowSeverity = "info"` posts every finding as an active thread, so the
Comment requirements branch policy blocks completion until someone fixes or
resolves it.

A local run in the repository uses the same plugin and configuration, and prints
its findings without posting them:

```powershell
agency copilot --plugin market:agency-review@agency-microsoft/.github-private --allow-all `
    --model claude-opus-5.5 --reasoning-effort xhigh -p "/agency-review Review ADO pull request <id>"
agency copilot --agent azure-messaging-review:strict-rules-review --allow-all --model gpt-6.1-sol `
    -p "Review pull request <id> in <org>/<project>/<repository>."
```

## GitHub repositories

GitHub repositories run the two reviews as
[GitHub Agentic Workflows](https://github.github.com/gh-aw/) from this
repository:

- `.github/workflows/azure-messaging-review.md` runs a general review plus the
  `[review.default]` guidelines, and checks each finding against the code before
  posting it, as Agency Review's critic does.
- `.github/workflows/azure-messaging-strict-review.md` runs the
  `[review.strict]` guidelines on the files that match its `filePatterns`, and
  posts every violation.

Both read `review.toml` and the rules from the same commit of this repository as
the workflow, and add the guidelines of the repository's own `agency.toml` when
its default branch has one. They run Copilot with the GitHub Actions token
(`copilot-requests: write`), so they need no secret. Each finding is an inline
review comment, which blocks the pull request until someone fixes the problem or
resolves the thread, when the repository turns on "Require conversation
resolution before merging" in its branch protection or ruleset. Turn it on in
each repository that adopts the reviews. Findings over a review's limit (50 for
the general review, 100 for the strict one), and any comment GitHub can't place
on a line of the diff, go into the review's summary instead, which doesn't
block.

The Actions token can't use `claude-opus-5.5`, so the general review runs on
`claude-sonnet-5.5` at `xhigh`. On the four past pull requests of the Azure
DevOps comparison, it found at least as many real problems as Opus and caught 75
to 90% of the human review threads that Opus caught, at half its cost.
`gpt-6.2-sol` posted more findings, but more of them were debatable, and it
caught fewer of those threads. The strict rules review runs on `gpt-6.1-sol`, as
in Azure DevOps.

A repository calls both from `.github/workflows/pr-review.yml`, pinned to a
reviewed commit of this repository's `master`:

```yaml
name: PR review
on:
  pull_request:
    types: [opened, reopened, synchronize, ready_for_review]
concurrency:
  group: pr-review-${{ github.event.pull_request.number }}
  cancel-in-progress: true
permissions:
  actions: read
  checks: read
  contents: read
  copilot-requests: write
  id-token: write
  issues: write
  pull-requests: write
jobs:
  review:
    if: ${{ !github.event.pull_request.draft && github.event.pull_request.head.repo.full_name == github.repository }}
    uses: Azure/azure-messaging-ai-context/.github/workflows/azure-messaging-review.lock.yml@<commit>
  strict-review:
    needs: review
    if: ${{ !cancelled() && !github.event.pull_request.draft && github.event.pull_request.head.repo.full_name == github.repository }}
    uses: Azure/azure-messaging-ai-context/.github/workflows/azure-messaging-strict-review.lock.yml@<commit>
```

The reviews skip drafts, as Agency Review does, and run when the pull request
is published and on each push after that. After the first review, each review
covers only the push, unless the push changes more than a quarter of the pull
request (see `skills/review-rounds`). Each run submits a review, even with no
findings, so that the next run knows which commit it reviewed. The exception is
a strict review of a pull request that changes no file it covers: it submits
none, and a later push that adds such a file gets a first round. The reviews
don't run on pull requests from forks or from users without write access to the
repository. The strict rules review runs after the general review, so that it
skips what the general review's threads already report, as each review does in
Azure DevOps.

After changing a workflow's `.md` file or `shared/azure-messaging-review.md`,
recompile the workflows with the [gh-aw](https://github.com/github/gh-aw)
extension of the GitHub CLI and commit the `.lock.yml` files with them:

```powershell
gh extension install github/gh-aw
gh aw compile
```

A pinned commit can stop working: each run checks the gh-aw version that
compiled its lock files against the minimum and blocked versions gh-aw
publishes, and fails when that version is below the minimum or blocked. Every
calling repository then has to move its pin to a commit whose lock files were
recompiled with a newer gh-aw.