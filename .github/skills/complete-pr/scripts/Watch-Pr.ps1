<#
.SYNOPSIS
    Watches an Azure DevOps or GitHub pull request and exits on the first event that needs the agent.

.DESCRIPTION
    Polls the PR, its policies or checks, reviewer votes and review threads. Exits on the first event below; the
    last line is "RESULT: <EVENT> <json>".

    On Azure DevOps a build policy "passed" when its build succeeded on the PR's current source commit, even if the
    policy has since expired because the target branch moved. Builds of a superseded source commit (cancelled or
    still running when a newer push arrived) are ignored. The watcher requeues expired policies itself and keeps
    watching: one that did not pass right away, and one that passed only once nothing but builds blocks the merge
    (no reviewer or comment-resolution policy is pending), and never while -StopWhenGreen waits for the review ask.

      0 MERGED     the PR completed
      1 FAILED     a build policy of the current source commit was rejected and is not expired (GitHub: a check
                   failed)
      2 TIMEOUT    -TimeoutMinutes elapsed
      3 GREEN      every build policy passed, or none applies (GitHub: every check passed, or there are none);
                   only with -StopWhenGreen
      4 CONFLICTS  the merge with the target branch has conflicts
      5 ABANDONED  the PR was abandoned (GitHub: closed without merging)
      6 THREADS    an active review thread is new or changed since the watch started (GitHub: also PR comments and
                   comment-only reviews)
      7 VOTES      a reviewer vote changed since the watch started (GitHub: an approval, change request or dismissal)
      8 ERROR      polling failed 10 times in a row

    On Azure DevOps the watcher also follows the PR's Agency review sessions (its "Agency Sessions" tab) on the
    current source commit, read from the Agency jobs API. The status line shows them as
    "agency: <trigger>=<state>/<result>". While one of them is still running, threads that only Agency posted don't
    end the watch, so THREADS brings an Agency review's threads together, and -StopWhenGreen holds GREEN until the
    sessions finish. A session runs while its state is Queued, ComputeInvoked or InProgress, and counts for the
    commit when its trigger prompt names the commit. Sessions are "unavailable" when the jobs API cannot be reached,
    and then nothing waits for them.

    -Once prints the current status as JSON and exits 0 without changing anything. -NoRequeue watches
    without requeueing expired policies.

    A GitHub PR is given as its URL or as owner/repo#number; watch_gh_pr.py next to this script watches it, using
    the gh account -GhUser (default: the active gh account).

.EXAMPLE
    & Watch-Pr.ps1 -PullRequest 18106043 -StopWhenGreen
    & Watch-Pr.ps1 -PullRequest https://github.com/Azure/azure-messaging-ai-context/pull/29
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $PullRequest,
    [string] $Organization = 'msazure',
    [switch] $StopWhenGreen,
    [int] $TimeoutMinutes = 1440,
    [int] $IntervalSeconds = 300,
    [switch] $Once,
    [switch] $NoRequeue,
    [string] $GhUser
)

$ErrorActionPreference = 'Stop'

if ($PullRequest -match 'github\.com/([^/]+/[^/]+)/pull/(\d+)' -or $PullRequest -match '^(?:gh:)?([\w.-]+/[\w.-]+)#(\d+)$') {
    $ghArgs = @($Matches[1], $Matches[2], '--timeout-minutes', $TimeoutMinutes, '--interval', $IntervalSeconds)
    if ($GhUser) { $ghArgs += '--user', $GhUser }
    if ($StopWhenGreen) { $ghArgs += '--stop-when-green' }
    if ($Once) { $ghArgs += '--once' }
    python (Join-Path $PSScriptRoot 'watch_gh_pr.py') @ghArgs
    exit $LASTEXITCODE
}

if ($PullRequest -match 'pullrequest/(\d+)') { $prId = [int]$Matches[1] }
elseif ($PullRequest -match '^\d+$') { $prId = [int]$PullRequest }
else { throw "Cannot parse pull request '$PullRequest'" }
if ($PullRequest -match 'https://([^./]+)\.visualstudio\.com') { $Organization = $Matches[1] }
elseif ($PullRequest -match 'dev\.azure\.com/([^/]+)') { $Organization = $Matches[1] }
$base = "https://dev.azure.com/$Organization"

function Get-Headers {
    # The az azure-devops extension can fail to load in agent shells; token acquisition does not need it.
    $ext = Join-Path $env:TEMP 'azext_empty'
    if (-not (Test-Path $ext)) { New-Item -ItemType Directory -Path $ext | Out-Null }
    $env:AZURE_EXTENSION_DIR = $ext
    $token = az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv
    if (-not $token) { throw 'az account get-access-token returned no token' }
    @{ Authorization = "Bearer $token"; 'Content-Type' = 'application/json' }
}

function Format-Date($d) {
    if ($d -is [datetime]) { $d.ToUniversalTime().ToString('o') } else { [string]$d }
}

$agencyActive = @('Queued', 'ComputeInvoked', 'InProgress')

# The PR's Agency review sessions (its "Agency Sessions" tab) on its current source commit, or $null when the Agency
# jobs API cannot be reached.
function Get-AgencySessions($pr) {
    try {
        $token = az account get-access-token --scope 'api://81bbac67-d541-4a6d-a48b-b1c0f9a57888/.default' --query accessToken -o tsv 2>$null
        if (-not $token) { return $null }
        $query = "organization=$Organization&project=$($pr.repository.project.id)&repository=$($pr.repository.id)&pullRequestId=$prId&pageSize=100"
        $jobs = Invoke-RestMethod -Uri "https://copilotswe.app.prod.gitops.startclean.microsoft.com/api/agency/jobs?$query" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 60
        $commit = $pr.lastMergeSourceCommit.commitId
        $sessions = @($jobs.data | Where-Object { $commit -and $_.prompt -like "*$commit*" } | ForEach-Object {
            [pscustomobject]@{ name = ($_.metadata.'AgencyTrigger.Name' -replace '@repository$', ''); state = $_.state; result = $_.result; updated = Format-Date $_.updatedAt; jobId = $_.jobId }
        })
        return , $sessions
    } catch { return $null }
}

function Get-Snapshot($h) {
    $pr = Invoke-RestMethod -Uri "$base/_apis/git/pullrequests/${prId}?api-version=7.1" -Headers $h
    $projectId = $pr.repository.project.id
    $repoId = $pr.repository.id
    $evals = Invoke-RestMethod -Uri "$base/$projectId/_apis/policy/evaluations?artifactId=vstfs:///CodeReview/CodeReviewId/$projectId/${prId}&api-version=7.1-preview.1" -Headers $h
    $threads = Invoke-RestMethod -Uri "$base/$projectId/_apis/git/repositories/$repoId/pullRequests/$prId/threads?api-version=7.1" -Headers $h

    $branchDeleted = $null
    if ($pr.status -eq 'completed') {
        $refs = Invoke-RestMethod -Uri "$base/$projectId/_apis/git/repositories/$repoId/refs?filter=$([uri]::EscapeDataString(($pr.sourceRefName -replace '^refs/', '')))&api-version=7.1" -Headers $h
        $branchDeleted = -not ($refs.value | Where-Object name -eq $pr.sourceRefName)
    }

    $sourceCommit = $pr.lastMergeSourceCommit.commitId
    $builds = foreach ($e in $evals.value) {
        if ($e.configuration.type.displayName -ne 'Build') { continue }
        $expired = [bool]$e.context.isExpired
        # A push re-evaluates the policy, but until then its context still describes the previous source commit.
        $superseded = [bool]($e.context.lastMergeSourceCommitId -and $sourceCommit -and $e.context.lastMergeSourceCommitId -ne $sourceCommit)
        $passed = $false
        if (-not $superseded) {
            if ($expired -and $e.context.buildId) {
                # An expired policy reads as queued again; its last build says whether it passed.
                $run = Invoke-RestMethod -Uri "$base/$projectId/_apis/build/builds/$($e.context.buildId)?api-version=7.1" -Headers $h
                $passed = $run.result -eq 'succeeded'
            } elseif (-not $expired) {
                $passed = $e.status -eq 'approved'
            }
        }
        [pscustomobject]@{ name = $e.configuration.settings.displayName; status = $e.status; expired = $expired; superseded = $superseded; passed = $passed; buildId = $e.context.buildId; evaluationId = $e.evaluationId }
    }
    $otherPolicies = foreach ($e in $evals.value) {
        if ($e.configuration.type.displayName -eq 'Build' -or $e.status -eq 'approved') { continue }
        [pscustomobject]@{ name = (@($e.configuration.type.displayName, $e.configuration.settings.displayName) | Where-Object { $_ }) -join ': '; status = $e.status; blocking = [bool]$e.configuration.isBlocking }
    }
    $activeThreads = foreach ($t in $threads.value) {
        if ($t.status -ne 'active' -or $t.isDeleted) { continue }
        $text = @($t.comments | Where-Object { $_.commentType -eq 'text' -and -not $_.isDeleted })
        if ($text.Count -eq 0) { continue }
        $excerpt = ($text[0].content -replace '\s+', ' ')
        [pscustomobject]@{
            id = $t.id
            author = $text[0].author.displayName
            byPrAuthor = ($text[0].author.id -eq $pr.createdBy.id)
            lastCommentBy = $text[-1].author.displayName
            comments = $text.Count
            updated = Format-Date $t.lastUpdatedDate
            file = $t.threadContext.filePath
            excerpt = $excerpt.Substring(0, [Math]::Min(200, $excerpt.Length))
        }
    }
    [pscustomobject]@{
        id = $prId
        title = $pr.title
        status = $pr.status
        isDraft = $pr.isDraft
        mergeStatus = $pr.mergeStatus
        repository = $pr.repository.name
        sourceBranch = $pr.sourceRefName
        sourceBranchDeleted = $branchDeleted
        deleteSourceBranchOnComplete = [bool]$pr.completionOptions.deleteSourceBranch
        projectId = $projectId
        repositoryId = $repoId
        sourceCommit = $pr.lastMergeSourceCommit.commitId
        targetCommit = $pr.lastMergeTargetCommit.commitId
        mergeCommit = $pr.lastMergeCommit.commitId
        autoComplete = [bool]$pr.autoCompleteSetBy
        closedDate = Format-Date $pr.closedDate
        builds = @($builds)
        policyCount = @($evals.value).Count
        otherPolicies = @($otherPolicies)
        reviewers = @($pr.reviewers | ForEach-Object { [pscustomobject]@{ name = $_.displayName; id = $_.id; vote = $_.vote; required = [bool]$_.isRequired } })
        threads = @($activeThreads)
        agencySessions = (Get-AgencySessions $pr)
    }
}

function Test-AgencyRunning($s) {
    $null -ne $s.agencySessions -and @($s.agencySessions | Where-Object { $_.state -in $agencyActive }).Count -gt 0
}

function Get-Summary($s) {
    $b = ($s.builds | Sort-Object name | ForEach-Object { '{0}={1}{2}{3}{4}({5})' -f $_.name, $_.status, $(if ($_.expired) { '/expired' } else { '' }), $(if ($_.expired -and $_.passed) { '/passed' } else { '' }), $(if ($_.superseded) { '/superseded' } else { '' }), $_.buildId }) -join '; '
    if (-not $b) { $b = 'no build policies apply' }
    $v = ($s.reviewers | Sort-Object name | ForEach-Object { '{0}={1}' -f $_.name, $_.vote }) -join '; '
    $a = if ($null -eq $s.agencySessions) { 'unavailable' } elseif (@($s.agencySessions).Count -eq 0) { 'none' } else { ($s.agencySessions | Sort-Object name | ForEach-Object { '{0}={1}{2}' -f $_.name, $_.state, $(if ($_.result) { "/$($_.result)" } else { '' }) }) -join '; ' }
    '{0} | merge {1} | votes: {2} | active threads: {3} | agency: {4}' -f $b, $s.mergeStatus, $v, $s.threads.Count, $a
}

function Complete-Watch([string]$evt, [int]$code, $data) {
    '{0:u} RESULT: {1} {2}' -f (Get-Date).ToUniversalTime(), $evt, ($data | ConvertTo-Json -Depth 6 -Compress)
    exit $code
}

$snap = Get-Snapshot (Get-Headers)
if ($Once) { $snap | ConvertTo-Json -Depth 6; exit 0 }

$startVotes = @{}; foreach ($r in $snap.reviewers) { $startVotes[$r.id] = $r.vote }
$startThreads = @{}; foreach ($t in $snap.threads) { $startThreads[[string]$t.id] = $t.updated }
$deadline = (Get-Date).ToUniversalTime().AddMinutes($TimeoutMinutes)
$last = ''
$errors = 0

while ($true) {
    try {
        $h = Get-Headers
        $s = Get-Snapshot $h
        $errors = 0
        $summary = Get-Summary $s
        if ($summary -ne $last) { '{0:u} {1}' -f (Get-Date).ToUniversalTime(), $summary; $last = $summary }

        if ($s.status -eq 'completed') { Complete-Watch 'MERGED' 0 ([pscustomobject]@{ closedDate = $s.closedDate; title = $s.title; mergeCommit = $s.mergeCommit; sourceBranch = $s.sourceBranch; sourceBranchDeleted = $s.sourceBranchDeleted }) }
        if ($s.status -eq 'abandoned') { Complete-Watch 'ABANDONED' 5 ([pscustomobject]@{ title = $s.title }) }

        # Rerun an expired build that did not pass. Leave one that passed until it is all that blocks the merge, so
        # the review ask doesn't wait on (and review fixes don't waste) a rerun.
        $reviewPending = @($s.otherPolicies | Where-Object { $_.blocking -and $_.name -match '^(Minimum number of reviewers|Required reviewers|Comment requirements)' }).Count -gt 0
        $expired = @($s.builds | Where-Object { $_.expired -and (-not $_.passed -or (-not $StopWhenGreen -and -not $reviewPending)) })
        if ($expired.Count -gt 0 -and -not $NoRequeue) {
            foreach ($e in $expired) {
                try {
                    $null = Invoke-RestMethod -Method Patch -Uri "$base/$($s.projectId)/_apis/policy/evaluations/$($e.evaluationId)?api-version=7.1-preview.1" -Headers $h -Body '{}' -TimeoutSec 120
                    '{0:u} requeued expired policy {1}' -f (Get-Date).ToUniversalTime(), $e.name
                } catch { '{0:u} requeue of {1} failed: {2}' -f (Get-Date).ToUniversalTime(), $e.name, $_.Exception.Message }
            }
            Start-Sleep 120
            continue
        }

        if ($s.mergeStatus -eq 'conflicts') { Complete-Watch 'CONFLICTS' 4 ([pscustomobject]@{ targetCommit = $s.targetCommit }) }

        $failed = @($s.builds | Where-Object { $_.status -eq 'rejected' -and -not $_.expired -and -not $_.superseded })
        if ($failed.Count -gt 0) { Complete-Watch 'FAILED' 1 ([pscustomobject]@{ failed = $failed; builds = $s.builds }) }

        # ADO creates every applicable policy evaluation at once, so evaluations with no build among them mean no
        # build policy applies (for example, a change only to files the gate's path filters skip).
        $noBuilds = $s.builds.Count -eq 0 -and $s.policyCount -gt 0
        $agencyRunning = Test-AgencyRunning $s
        if ($StopWhenGreen -and -not $agencyRunning -and ($noBuilds -or ($s.builds.Count -gt 0 -and @($s.builds | Where-Object { -not $_.passed }).Count -eq 0))) {
            Complete-Watch 'GREEN' 3 ([pscustomobject]@{ builds = $s.builds; noBuildPolicies = $noBuilds; otherPolicies = $s.otherPolicies; agencySessions = $s.agencySessions })
        }

        # Threads that only Agency posted wait for its sessions on this commit to finish, so they arrive together.
        $changed = @($s.threads | Where-Object { -not $startThreads.ContainsKey([string]$_.id) -or $startThreads[[string]$_.id] -ne $_.updated })
        $onlyAgency = @($changed | Where-Object { $_.author -ne 'Agency' -or $_.lastCommentBy -ne 'Agency' }).Count -eq 0
        if ($changed.Count -gt 0 -and -not ($onlyAgency -and $agencyRunning)) { Complete-Watch 'THREADS' 6 ([pscustomobject]@{ changed = $changed; activeThreadIds = @($s.threads.id); agencySessions = $s.agencySessions }) }

        $votes = @($s.reviewers | Where-Object { -not $startVotes.ContainsKey($_.id) -or $startVotes[$_.id] -ne $_.vote })
        if ($votes.Count -gt 0) { Complete-Watch 'VOTES' 7 ([pscustomobject]@{ changed = $votes; reviewers = $s.reviewers; otherPolicies = $s.otherPolicies }) }
    } catch {
        $errors++
        '{0:u} poll error {1}: {2}' -f (Get-Date).ToUniversalTime(), $errors, $_.Exception.Message
        if ($errors -ge 10) { Complete-Watch 'ERROR' 8 ([pscustomobject]@{ message = $_.Exception.Message }) }
    }

    if ((Get-Date).ToUniversalTime() -ge $deadline) { Complete-Watch 'TIMEOUT' 2 ([pscustomobject]@{ summary = $last }) }
    Start-Sleep $IntervalSeconds
}
