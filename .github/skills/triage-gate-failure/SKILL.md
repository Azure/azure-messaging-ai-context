---
name: triage-gate-failure
description: Triage a failed or stuck Azure DevOps gate build on a pull request. Finds the failing job and its root cause (logs, ETL traces, history across other PRs), decides whether the PR caused it, files or updates a "Build issues <Month> <Year>" task for the AI Agent Pool when it did not, and reruns only the failed jobs. Use when a PR gate fails or hangs, when asked whether a build failure is real or interesting for a build-issues task, or to file a build-issues task.
---

# Triage a gate failure

Scripts are in `scripts/` next to this file. They get an ADO token with `az account get-access-token` and
call REST directly.

## 1. Find what failed

`Get-GateFailure.ps1 -BuildId <id> -HistoryDays 14` prints:

- each failed job, with its agent and a log link for a task description;
- the error issues and log tail of each failed task;
- the ETL, SF log and hang dump artifacts;
- earlier failed builds of the same pipeline in which a job with the same name failed.

Sharded jobs ("Run non SF int tests ... (part_N)") run many tests. Add `-Match <test name>` so the history
only counts failures of that test. A rerun job shows the failed attempt and marks the rerun's result.

When the log only says a test failed, for example `Wrapped executable exited with 57005` or `***Failed`, find
the cause in the job's ETL traces:

- `Get-TestTrace.ps1 -BuildId <id> -JobName <part of job name>` searches the last 5 minutes before the task
  ended for `Assert failed`.
- Widen with `-From`/`-To` (UTC) and change `-Match` to follow the cause back in time. Useful strings:
  `report_fault_if_necessary`, `sm_fault`, `Critical`, `Invalid state`, or the failing function.
- It downloads one trace file at a time (a job can publish 20 GB) and deletes each when done.
- On first use it builds the `etldecode` decoder in `scripts/etldecode` with the .NET 8 SDK, outside the skill
  folder.
- A hang has a `test_hang_dumps` artifact; open the dump with the windbg tools if the stack matters.

## 2. Decide whose failure it is

- **Caused by the PR:** the failing test exercises code the PR changed; it fails again on rerun or on several
  configurations; it does not fail on other PRs; earlier gate runs of the same change passed only if the
  code changed since. Fix it on the PR (the calling workflow decides), and do not file a task.
- **Flaky or broken elsewhere:** the history shows the same job or test failing on other PRs, or the cause
  is in code the PR did not touch. File or update a task (step 3), then rerun (step 4).
- **Infrastructure, no tests ran:** AzureCLI/WIF errors such as `ECONNRESET`, artifact download failures, feed
  errors, or a task host that exits before its script runs. File or update a task when it is a step the repo
  owns, such as missing retries in a pipeline template. Then rerun.
- **Pool outage:** jobs cancelled with "The agent did not connect within the alloted time", or pending for
  hours. Check the pool's online agents and job requests (`_apis/distributedtask/pools/{id}/agents` and
  `/jobrequests`). Tell the user, since it needs whoever owns the pool; do not file a code task.

When unsure whether the PR is at fault, say so and leave the decision to the user.

## 3. File or update the Build issues task

Each team has a monthly PBI named "Build issues <Month> <Year>" (some are spelled "Build Issues"):

| Repository | Area path |
|---|---|
| `Azure-MessagingStore` (EBS), and the default | `One\Azure Messaging Store` |
| `Azure-Messaging-ElasticLog` | `One\AzureMessaging\Azure Messaging ElasticLog` |
| `Azure-Messaging-GeoReplication` | `One\AzureMessaging\Azure Messaging GeoReplication` |

Find the PBI with WIQL scoped to the area: `[System.AreaPath] UNDER '<area>' AND [System.WorkItemType] =
'Product Backlog Item' AND [System.Title] CONTAINS 'Build issues' AND [System.Title] CONTAINS '<Month>
<Year>'`. WIQL without an area filter times out. At month end the open tasks are moved to next month's PBI;
once that has happened, file there. If this month's PBI does not exist, use the latest open one and say so.

Look for an existing item first:

- Read the titles of the tasks under last month's, this month's and next month's PBI.
- Run an area-scoped WIQL for the test or step name in the title or description over the last 120 days, any
  type. A root-cause PBI may already track it.
- **If an open item matches:** add a `🤖 MrBot:` comment with the occurrence: date and time in UTC, build link,
  PR, agent, and the key evidence (assert line, numbers). Do not file a duplicate.
- **If only a Done item matches:** file a new task with a Related link to it.

A new task:

- **Title:** `<test or step>: <symptom> (<configuration>)`, for example `bs2sf_chaos_int (ARM64 Debug):
  parallel appends do not finish within CHAOS_TIME`.
- **Description (HTML):**
  - The first line is the failing job's log link. The agent pool starts from it.
  - Then a `🤖 MrBot findings (<date>)` section: the symptom and error lines, root-cause evidence, the
    occurrences (build, date and time in UTC, PR, agent), why it is not the PR, and a proposed fix or next steps.
- **Fields:** area and iteration copied from the PBI, a parent link (`System.LinkTypes.Hierarchy-Reverse`) to
  the PBI, no assignee and no tags.
- **Create it with:** `POST _apis/wit/workitems/$Task` with a JSON-patch body.

The AI Agent Pool (`aiagentpool-identity`) picks up new tasks under these PBIs within minutes. It tags them
`mrbot:investigating`, then `mrbot:awaiting-go`, and asks for `/proceed` on the task. The user drives it from
there.

## 4. Rerun

- **Policy still current:** rerun only the failed jobs with `Set-Pr.ps1 -PullRequest <pr> -RetryBuild <id>`
  (from the complete-pr skill), or `PATCH _apis/build/builds/{id}?retry=true` with `{}`.
- **Policy expired** (the target branch moved): requeue the whole policy with `Set-Pr.ps1 -QueueGate`.

If the same job fails again on the same commit, look at it as possibly caused by the PR before rerunning a
second time.
