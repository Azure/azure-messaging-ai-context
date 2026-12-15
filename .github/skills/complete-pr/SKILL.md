---
name: complete-pr
description: Take the user's self-reviewed Azure DevOps or GitHub pull request from draft to merged. Publishes it, sets auto-complete, watches the gate and triages failures, adds [Ready] when the build is green, and posts the review ask in the team chat. Then it waits for reviewers, hands review comments back to the user, and optionally starts the next task of the PBI after the merge. Comes back to the user only for decisions. Use when the user says publish, ship, complete, finish, watch or drive a PR, "take it from here", or that their self-review of a draft is done.
---

# Complete a PR

The user's loop: an agent produces a draft PR, the user reviews it with address-pr-comments rounds, and then
hands it here. From then on, run on your own and come back only when the user must decide. Each time, hand off
(see "Hand-offs") with the exact ask, then end the turn.

Scripts are in `scripts/` next to this file. Both take an Azure DevOps PR id or URL, or a GitHub PR URL:

- `Watch-Pr.ps1` waits for the next event and requeues expired build policies when they block: one that failed
  right away, one that passed only once reviewers are done and it is all that holds up the merge.
- `Set-Pr.ps1` publishes the PR, sets auto-complete, adds `[Ready]`, requeues or reruns builds, and sets task
  state.

Related skills: **team-chat** (where and how to post), **triage-gate-failure** (failed builds),
**address-pr-comments** (fixing review comments), and **worktrack** when the user has it.

## Personal settings

Some settings are personal, so they are not in this repository: the gh account for GitHub PRs, the team chats
and the user's personas. Each user keeps them in a personal skill named `my-team-settings` (team-chat explains
it and has a template). Load it when it is available. Without it, the scripts use the active gh account and
team-chat asks the user for the chat.

## Rules

- **Messages:** start everything posted under the user's name with the MrBot tag: `🤖 MrBot:` on PR
  threads, `🤖 [MrBot]` in Teams (or the persona's prefix when the user picked a persona; see team-chat).
- **ADO tasks:** linked Tasks are assigned to the user and sit in the current iteration. They are
  In Progress while work happens and In Review once the PR is `[Ready]`. Move one back to In Progress when a
  review asks for big changes. Never set Done (the user closes Tasks), and keep `transitionWorkItems=false`
  (`Set-Pr.ps1` refuses otherwise).
- **One watcher per PR.** Do not also run the Agency finish-pr watch on it.
- **Picking up the target branch:** rebase onto the latest target and push with `--force-with-lease` (this
  restarts the gate). Never amend commits that are already pushed.
- **Branch deletion:** check after the merge that the source branch is gone (`sourceBranchDeleted`).
- **Fixes:** follow the repository's build and test rules (for C code, build the unit tests and check that VLD
  reports no leaks).
- **Reports:** give times with the date and UTC, for example `2026-11-27 10:11 UTC`.

## Start

1. Resolve the PR (URL or id; default: the current branch's active PR). It must be an active Azure DevOps or
   GitHub PR.
2. Load `my-team-settings` if it is available.
3. With worktrack: find the item and step for the PR or its Task, link this session, link the PR, and mark the
   step active.
4. Note the options the user gave:
   - "and start the next task": after the merge, continue with the next task (see "After the merge").
   - A chat to use other than the default one in the settings.
   - A persona for the Teams posts (team-chat "Personas"). Record it where later turns see it (a worktrack note
     on the step, or the session plan) so every later post for the PR uses it.

## GitHub pull requests

The flow is the same, with these differences:

- The scripts act as the gh account `-GhUser`, by default the active one. Pass the account from the settings
  when the active one cannot write to the repository (for example, only a personal GitHub account is a member
  of the `Azure` organization).
- A GitHub PR links no Tasks. In the publish step, add `-CreateTask <PBI id>` (the PBI of the work): it
  creates a Task for the PR under the PBI, or reuses the one that already links it. With worktrack, link the
  Task to the step. Pass `-Task <id>` in later `-TaskState` calls.
- Checks replace build policies: `GREEN` means every check passed, or there are none (`noChecks`). For `FAILED`,
  rerun the failed jobs with `-RetryBuild <workflow run id>`; `-QueueGate` does nothing.
- Auto-complete is auto-merge with squash. `Set-Pr.ps1` says whether the repository deletes merged branches; if
  not, run `-DeleteBranch` after the merge.
- `VOTES` is an approval, a change request or a dismissal; comment-only reviews and PR comments are `THREADS`.

## Flow

1. **Publish:** `Set-Pr.ps1 -PullRequest <pr> -Publish -AutoComplete -TaskState 'In Progress' -Claim`.
   Check that its output shows `deleteSourceBranch=True` and `transitionWorkItems=False`.
   Publishing queues the gate. If the PR was already published and the gate never ran, add `-QueueGate`. Don't
   requeue a gate that passed and then expired. Then hand off `build`, unless no build policy applies (below).
2. **Watch:** run `Watch-Pr.ps1 -PullRequest <pr> -StopWhenGreen` in an async (attached) shell and end the
   turn. Do not poll; act on the completion notification. The last output line is `RESULT: <EVENT> <json>`.
   The watcher records the threads and votes it sees when it starts, so restart it after each event you handle.
   A build policy counts as passed when its build succeeded on the PR's current commit, even if it has since
   expired because the target branch moved (`expired/passed` in the status line): a rerun only waits for the
   review ask, and review fixes need another one anyway. Builds of a superseded commit, which a newer push
   cancelled, are ignored rather than reported as `FAILED`.
   A PR whose changes the gate's path filters skip (for example only `agency.toml` or `.azuredevops/`) has no
   build policy: its status line says `no build policies apply`, and the watcher returns `GREEN` with
   `noBuildPolicies: true` on its first poll. Go straight to the `GREEN` step; never hand off `build` for it.
   On Azure DevOps the watcher also follows the PR's Agency review sessions (its "Agency Sessions" tab) on the
   current source commit: the status line shows `agency: <trigger>=<state>/<result>`. Agency reviews every push
   again, so expect new Agency threads after each push. While a session runs (`Queued`, `ComputeInvoked` or
   `InProgress`), threads that only Agency posted don't end the watch, so `THREADS` brings a review's threads
   together, and `-StopWhenGreen` holds `GREEN` until the sessions finish. `-Once` lists them under
   `agencySessions`. They come from
   `GET https://copilotswe.app.prod.gitops.startclean.microsoft.com/api/agency/jobs?organization=<org>&project=<project id>&repository=<repo id>&pullRequestId=<id>`,
   with a token from `az account get-access-token --scope api://81bbac67-d541-4a6d-a48b-b1c0f9a57888/.default`; a
   session belongs to the commit its trigger prompt names. When that API can't be reached (`agency: unavailable`,
   `agencySessions: null`), nothing waits for the sessions: before handing off Agency threads, wait until no
   thread has changed for 15 minutes.
3. **Act on the event:**

| Event | Do |
|---|---|
| `FAILED` | Follow triage-gate-failure: file or update the task when the PR is not at fault, rerun the failed jobs, and restart the watcher a minute later, once the policy shows the rerun. When the PR is at fault and the fix is clear and small, fix it, push and restart. Otherwise hand it to the user. |
| `THREADS` before `[Ready]` | Usually Agency review threads. The watcher reports them once Agency's sessions on the current commit have finished, so the set is complete. Hand them to the user (see "Handing off comments"). |
| `GREEN` | Every build policy passed (an expired pass counts), or none applies (`noBuildPolicies: true`), and no Agency session on the current commit is still running. If an Agency session in `agencySessions` did not end with result `Success`, tell the user. Run `Set-Pr.ps1 -Ready -TaskState 'In Review'`, post the review ask (team-chat; for a PR with no build policy, don't say the gate is green), save the message id (a worktrack note, or the session plan), hand off `review`, and restart the watcher without `-StopWhenGreen`. |
| `THREADS` after `[Ready]` | A reviewer may still be reviewing. Check whether they are done (below). When they are, hand the comments to the user. |
| `VOTES` | If approved and auto-complete is set, restart the watcher; it merges when the policies pass. An approval covers only the commit it was given on: after any later push, OE needs a fresh approval, even when the reviewer's vote still shows approved. "Waiting for author" or "rejected" means the reviewer is done: hand off any comments. |
| `CONFLICTS` | Rebase onto the latest target branch, resolve, build, `git push --force-with-lease` and restart the watcher. Hand anything non-trivial to the user. |
| `TIMEOUT` | Restart the watcher. If nobody has reviewed for 2 days, ask the user whether to ping again. |
| `ERROR` | Check `az login` and restart once; if it fails again, hand it to the user. |
| `MERGED` | See "After the merge". |
| `ABANDONED` | Stop and report. |

### Is the reviewer done?

Agency is done when none of its sessions on the current commit is running (the watcher's `agency:` status).

Do not hand off comments while someone is mid-review. They are done when one of these is true:

- their vote is set;
- the team-chat acknowledgement check finds a reaction other than 👀, or a reply or message about the PR;
- no thread has changed for 2 hours. Say in the handoff that no acknowledgement was seen.

Until then, rerun `Watch-Pr.ps1 -TimeoutMinutes 30` and check again when it exits.

### Handing off comments

For each active thread, give:

- the author;
- the file and line;
- what is asked, in one line;
- a recommendation: fix (and how), won't fix (and why), or answer.

Group them by reviewer. Change no code. Hand off `me` ("decide on N comments on !<pr>") and end the turn.

When the user answers, run address-pr-comments with their notes. If they asked for big changes, set the task
back to `-TaskState 'In Progress'`. After the push:

- if the PR was already `[Ready]`, post a re-review ask (team-chat) and set `-TaskState 'In Review'`. OE voids
  every approval given before the push, so the ask always asks the reviewers to re-approve; never say an approval
  still stands;
- go back to step 2, using `-StopWhenGreen` when it is not `[Ready]` yet.

## After the merge

1. Check the `MERGED` result (or `Watch-Pr.ps1 -Once`): `sourceBranchDeleted` must be true. If it is not, for
   example because the PR was completed by hand, run `Set-Pr.ps1 -DeleteBranch`.
2. Leave the Task In Review.
3. With worktrack, mark the step done and add a note: the merge commit, the date in UTC, the approvers, and any
   flaky tasks filed or commented on.
4. Report in a few lines (with the same facts when there is no worktrack).
5. If "start the next task" was given:
   - Take the next task: the next pending step of the worktrack item, or else the next To Do Task of the PBI
     in backlog order.
   - Claim its ADO Task: assigned to the user, current iteration, In Progress. With worktrack, mark the step
     active.
   - Do the work to a draft PR, linked to the Task.
   - Hand off `me` ("review draft PR !<id>").

   Otherwise hand off `me` ("say when to start the next task").

## Hand-offs

A hand-off says what the PR waits on next, and then you end the turn:

| Situation | Hand off |
|---|---|
| Gate or Agency review running, nothing for the user to do | `build`, with the PR link |
| `[Ready]` posted, waiting on reviewers | `review`, with the PR link |
| Waiting on a pool outage or another owner | `other`, naming who or what |
| A decision from the user | `me`, with the exact ask |

With the worktrack skill, set the hand-off as the step's worktrack wait (`worktrack_wait`, the kind from the
table). With worktrack's ADO updates on, an active step moves the linked Task to In Progress and a done step
moves it to In Review; waits don't change it. Set the state with `Set-Pr.ps1` where the flow says so.

Without worktrack, end the turn with one line that says what the PR waits on, and the exact ask for `me`. A
running watcher's completion notification brings you back either way.

If the session restarts, run `Watch-Pr.ps1 -Once` to see where the PR stands, then pick up at the matching
step.
