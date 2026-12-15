<#
.SYNOPSIS
    Performs the pull request and task updates of the complete-pr workflow on an Azure DevOps or GitHub PR.

.DESCRIPTION
    Each switch is one action; combine them as needed. Supports -WhatIf.
      -Publish        take the PR out of draft (on Azure DevOps this queues the gate)
      -AutoComplete   squash, delete the source branch, never transition work items (GitHub: auto-merge with
                      squash; a repository that doesn't delete merged branches needs -DeleteBranch after the merge)
      -Ready          append " [Ready]" to the title (PR Manager shows it to the team)
      -QueueGate      requeue every build policy (use when the run expired or never ran, e.g. drafts; Azure DevOps)
      -RetryBuild     rerun only the failed jobs of the given build ids (GitHub: workflow run ids)
      -TaskState      set the state of the PR's Tasks ("In Progress" or "In Review")
      -Claim          assign the PR's Tasks to the caller and move them to the team's current iteration
      -DeleteBranch   delete the source branch of a completed PR if it still exists
      -Task           Task ids to update besides the ones linked to an Azure DevOps PR (GitHub PRs link none)
      -CreateTask     for a GitHub PR, create a Task for it under this PBI (assigned to the caller, in the PBI's area
                      and iteration, linking the PR), or reuse the PBI's Task that already links it
    Done, Closed and Removed are refused: tasks are closed by hand.

    A GitHub PR is given as its URL or as owner/repo#number, and updated as the gh account -GhUser (default: the
    active gh account).

.EXAMPLE
    & Set-Pr.ps1 -PullRequest 18106043 -Publish -AutoComplete
    & Set-Pr.ps1 -PullRequest 18106043 -Ready -TaskState 'In Review' -Claim
    & Set-Pr.ps1 -PullRequest 18106043 -RetryBuild 193448871
    & Set-Pr.ps1 -PullRequest https://github.com/Azure/azure-messaging-ai-context/pull/29 -Publish -AutoComplete -CreateTask 40648624 -TaskState 'In Progress'
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $PullRequest,
    [switch] $Publish,
    [switch] $AutoComplete,
    [switch] $Ready,
    [switch] $QueueGate,
    [long[]] $RetryBuild,
    [ValidateSet('In Progress', 'In Review')] [string] $TaskState,
    [switch] $Claim,
    [switch] $DeleteBranch,
    [int[]] $Task,
    [int] $CreateTask,
    [string] $Organization = 'msazure',
    [string] $GhUser
)

$ErrorActionPreference = 'Stop'
$gitHub = $PullRequest -match 'github\.com/([^/]+/[^/]+)/pull/(\d+)' -or $PullRequest -match '^(?:gh:)?([\w.-]+/[\w.-]+)#(\d+)$'
if ($gitHub) { $ghRepo = $Matches[1]; $prId = [int]$Matches[2] }
elseif ($PullRequest -match 'pullrequest/(\d+)') { $prId = [int]$Matches[1] }
elseif ($PullRequest -match '^\d+$') { $prId = [int]$PullRequest }
else { throw "Cannot parse pull request '$PullRequest'" }
if ($PullRequest -match 'https://([^./]+)\.visualstudio\.com') { $Organization = $Matches[1] } elseif ($PullRequest -match 'dev\.azure\.com/([^/]+)') { $Organization = $Matches[1] }
$base = "https://dev.azure.com/$Organization"

$ext = Join-Path $env:TEMP 'azext_empty'; if (-not (Test-Path $ext)) { New-Item -ItemType Directory -Path $ext | Out-Null }
$env:AZURE_EXTENSION_DIR = $ext
$token = az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv
$h = @{ Authorization = "Bearer $token"; 'Content-Type' = 'application/json; charset=utf-8' }
$hp = @{ Authorization = "Bearer $token"; 'Content-Type' = 'application/json-patch+json; charset=utf-8' }
$me = (Invoke-RestMethod -Uri "$base/_apis/connectionData" -Headers $h).authenticatedUser

function Send-Json([string]$method, [string]$uri, $body, $headers = $h) {
    $json = if ($body -is [string]) { $body } else { ConvertTo-Json -InputObject $body -Depth 6 }
    Invoke-RestMethod -Method $method -Uri $uri -Headers $headers -Body ([Text.Encoding]::UTF8.GetBytes($json)) -TimeoutSec 120
}

function Update-Tasks([int[]]$ids) {
    foreach ($id in ($ids | Where-Object { $_ } | Select-Object -Unique)) {
        $w = Invoke-RestMethod -Uri "$base/_apis/wit/workitems/${id}?api-version=7.1" -Headers $h
        if ($w.fields.'System.WorkItemType' -ne 'Task') { 'skipping {0} {1} (not a Task)' -f $w.fields.'System.WorkItemType', $id; continue }
        $ops = @()
        if ($TaskState -and $w.fields.'System.State' -ne $TaskState) {
            if ($w.fields.'System.State' -in 'Done', 'Closed', 'Removed') { 'skipping Task {0}: it is {1}' -f $id, $w.fields.'System.State'; continue }
            $ops += @{ op = 'add'; path = '/fields/System.State'; value = $TaskState }
        }
        if ($Claim) {
            $assignee = $me.properties.Account.'$value'
            if ($assignee -and $w.fields.'System.AssignedTo'.uniqueName -ne $assignee) { $ops += @{ op = 'add'; path = '/fields/System.AssignedTo'; value = $assignee } }
            $team = ($w.fields.'System.AreaPath' -split '\\')[-1]
            try {
                $it = Invoke-RestMethod -Uri "$base/$($w.fields.'System.TeamProject')/$([uri]::EscapeDataString($team))/_apis/work/teamsettings/iterations?`$timeframe=current&api-version=7.1" -Headers $h
                $current = $it.value[0].path
                if ($current -and $w.fields.'System.IterationPath' -ne $current) { $ops += @{ op = 'add'; path = '/fields/System.IterationPath'; value = $current } }
            } catch { 'no current iteration for team "{0}"; iteration left as {1}' -f $team, $w.fields.'System.IterationPath' }
        }
        if ($ops.Count -eq 0) { 'Task {0}: already {1}, {2}, {3}' -f $id, $w.fields.'System.State', $w.fields.'System.AssignedTo'.uniqueName, $w.fields.'System.IterationPath'; continue }
        if ($PSCmdlet.ShouldProcess("Task $id", ($ops | ForEach-Object { "$($_.path.Split('/')[-1])=$($_.value)" }) -join ', ')) {
            $u = Send-Json PATCH "$base/_apis/wit/workitems/${id}?api-version=7.1" $ops $hp
            'Task {0}: {1}, {2}, {3}' -f $id, $u.fields.'System.State', $u.fields.'System.AssignedTo'.uniqueName, $u.fields.'System.IterationPath'
        }
    }
}

if ($gitHub) {
    if ($GhUser) {
        $env:GH_TOKEN = gh auth token --user $GhUser
        if (-not $env:GH_TOKEN) { throw "gh has no token for account $GhUser" }
    }
    $pr = gh pr view $prId --repo $ghRepo --json number,title,isDraft,state,headRefName,url,autoMergeRequest 2>$null | ConvertFrom-Json
    if (-not $pr) { throw "Cannot read $ghRepo#$prId" }
    '{0}#{1} [{2}{3}] {4}' -f $ghRepo, $prId, $pr.state.ToLower(), $(if ($pr.isDraft) { ', draft' } else { '' }), $pr.title

    if ($Publish -and $pr.isDraft -and $PSCmdlet.ShouldProcess("$ghRepo#$prId", 'publish')) {
        gh pr ready $prId --repo $ghRepo | Out-Null
        'published'
    }
    if ($AutoComplete -and $PSCmdlet.ShouldProcess("$ghRepo#$prId", 'enable auto-merge (squash)')) {
        gh pr merge $prId --repo $ghRepo --auto --squash 2>$null | Out-Null
        $auto = (gh pr view $prId --repo $ghRepo --json autoMergeRequest,state 2>$null | ConvertFrom-Json)
        $deletes = (gh api "repos/$ghRepo" --jq '.delete_branch_on_merge') -eq 'true'
        'auto-merge: {0}; the repository {1} merged branches{2}' -f $(if ($auto.autoMergeRequest) { $auto.autoMergeRequest.mergeMethod } else { $auto.state }), $(if ($deletes) { 'deletes' } else { "doesn't delete" }), $(if ($deletes) { '' } else { ' (run -DeleteBranch after the merge)' })
    }
    if ($Ready -and $pr.title -notmatch '\[Ready\]\s*$' -and $PSCmdlet.ShouldProcess("$ghRepo#$prId", 'add [Ready] to the title')) {
        gh pr edit $prId --repo $ghRepo --title "$($pr.title) [Ready]" | Out-Null
        'title: {0} [Ready]' -f $pr.title
    }
    if ($QueueGate) { 'QueueGate: GitHub checks have no expiring policies; nothing to requeue' }
    foreach ($id in $RetryBuild) {
        if ($PSCmdlet.ShouldProcess("workflow run $id", 'rerun failed jobs')) {
            gh run rerun $id --failed --repo $ghRepo
            'run {0}: rerunning failed jobs' -f $id
        }
    }
    if ($DeleteBranch) {
        $branch = $pr.headRefName
        gh api "repos/$ghRepo/branches/$branch" --silent 2>$null
        if ($pr.state -ne 'MERGED') { 'not deleting {0}: the PR is {1}' -f $branch, $pr.state }
        elseif ($LASTEXITCODE -ne 0) { '{0} is already deleted' -f $branch }
        elseif ($PSCmdlet.ShouldProcess($branch, 'delete branch')) {
            gh api -X DELETE "repos/$ghRepo/git/refs/heads/$branch" | Out-Null
            'deleted {0}' -f $branch
        }
    }
    $taskIds = @($Task | Where-Object { $_ })
    if ($CreateTask) {
        $parent = Invoke-RestMethod -Uri "$base/_apis/wit/workitems/${CreateTask}?`$expand=relations&api-version=7.1" -Headers $h
        $existing = foreach ($rel in ($parent.relations | Where-Object rel -eq 'System.LinkTypes.Hierarchy-Forward')) {
            $c = Invoke-RestMethod -Uri "$($rel.url)?`$expand=relations&api-version=7.1" -Headers $h
            if ($c.fields.'System.WorkItemType' -eq 'Task' -and ($c.relations | Where-Object { $_.rel -eq 'Hyperlink' -and $_.url -eq $pr.url })) { $c.id }
        }
        if ($existing) { 'Task {0} under {1} already links the PR' -f ($existing -join ', '), $CreateTask; $taskIds += $existing }
        elseif ($PSCmdlet.ShouldProcess("PBI $CreateTask", 'create a Task for the PR')) {
            $title = ($pr.title -replace '\s*\[Ready\]\s*$', '') + " ($($ghRepo.Split('/')[1]) #$prId)"
            $ops = @(
                @{ op = 'add'; path = '/fields/System.Title'; value = $title },
                @{ op = 'add'; path = '/fields/System.AreaPath'; value = $parent.fields.'System.AreaPath' },
                @{ op = 'add'; path = '/fields/System.IterationPath'; value = $parent.fields.'System.IterationPath' },
                @{ op = 'add'; path = '/fields/System.AssignedTo'; value = $me.properties.Account.'$value' },
                @{ op = 'add'; path = '/fields/System.Description'; value = "<div>PR: <a href=`"$($pr.url)`">$ghRepo#$prId</a></div>" },
                @{ op = 'add'; path = '/relations/-'; value = @{ rel = 'System.LinkTypes.Hierarchy-Reverse'; url = $parent.url } },
                @{ op = 'add'; path = '/relations/-'; value = @{ rel = 'Hyperlink'; url = $pr.url } }
            )
            $project = [uri]::EscapeDataString($parent.fields.'System.TeamProject')
            $w = Send-Json POST "$base/$project/_apis/wit/workitems/`$Task?api-version=7.1" $ops $hp
            'created Task {0}: {1} ({2}, {3})' -f $w.id, $title, $w.fields.'System.AreaPath', $w.fields.'System.IterationPath'
            $taskIds += $w.id
        }
    }
    if (($TaskState -or $Claim) -and $taskIds.Count -gt 0) { Update-Tasks $taskIds }
    elseif ($TaskState -or $Claim) { 'no Task to update: pass -Task or -CreateTask for a GitHub PR' }
    return
}

$pr = Invoke-RestMethod -Uri "$base/_apis/git/pullrequests/${prId}?api-version=7.1" -Headers $h
$projectId = $pr.repository.project.id
$prUri = "$base/$projectId/_apis/git/repositories/$($pr.repository.id)/pullrequests/${prId}?api-version=7.1"
'PR !{0} [{1}{2}] {3}' -f $prId, $pr.status, $(if ($pr.isDraft) { ', draft' } else { '' }), $pr.title

if ($Publish -and $pr.isDraft -and $PSCmdlet.ShouldProcess("PR $prId", 'publish')) {
    $pr = Send-Json PATCH $prUri @{ isDraft = $false }
    'published'
}

if ($AutoComplete -and $PSCmdlet.ShouldProcess("PR $prId", 'set auto-complete (squash, delete branch, no work item transition)')) {
    $message = "Merged PR ${prId}: $($pr.title -replace '\s*\[Ready\]$', '')`n`n$($pr.description)"
    # ADO rejects completion options whose encoded size exceeds 4000 characters.
    if ($message.Length -gt 3000) { $message = $message.Substring(0, 3000) }
    $body = @{ autoCompleteSetBy = @{ id = $me.id }; completionOptions = @{ mergeStrategy = 'squash'; deleteSourceBranch = $true; transitionWorkItems = $false; mergeCommitMessage = $message } }
    $pr = Send-Json PATCH $prUri $body
    'auto-complete set by {0}: mergeStrategy={1} deleteSourceBranch={2} transitionWorkItems={3}' -f $pr.autoCompleteSetBy.displayName, $pr.completionOptions.mergeStrategy, [bool]$pr.completionOptions.deleteSourceBranch, [bool]$pr.completionOptions.transitionWorkItems
    if (-not $pr.completionOptions.deleteSourceBranch) { throw 'auto-complete was set without deleteSourceBranch' }
}

if ($Ready -and $pr.title -notmatch '\[Ready\]\s*$' -and $PSCmdlet.ShouldProcess("PR $prId", 'add [Ready] to the title')) {
    $pr = Send-Json PATCH $prUri @{ title = "$($pr.title) [Ready]" }
    'title: ' + $pr.title
}

if ($QueueGate) {
    $evals = Invoke-RestMethod -Uri "$base/$projectId/_apis/policy/evaluations?artifactId=vstfs:///CodeReview/CodeReviewId/$projectId/${prId}&api-version=7.1-preview.1" -Headers $h
    foreach ($e in ($evals.value | Where-Object { $_.configuration.type.displayName -eq 'Build' })) {
        if ($PSCmdlet.ShouldProcess($e.configuration.settings.displayName, 'requeue build policy')) {
            $r = Send-Json PATCH "$base/$projectId/_apis/policy/evaluations/$($e.evaluationId)?api-version=7.1-preview.1" '{}'
            'requeued {0}: {1}' -f $r.configuration.settings.displayName, $r.status
        }
    }
}

foreach ($id in $RetryBuild) {
    if ($PSCmdlet.ShouldProcess("build $id", 'rerun failed jobs')) {
        $r = Send-Json PATCH "$base/$projectId/_apis/build/builds/${id}?retry=true&api-version=7.1" '{}'
        'build {0}: rerunning failed jobs ({1})' -f $id, $r.status
    }
}

if ($DeleteBranch) {
    $name = $pr.sourceRefName
    if ($pr.status -ne 'completed') { 'not deleting {0}: the PR is {1}' -f $name, $pr.status }
    else {
        $refsUri = "$base/$projectId/_apis/git/repositories/$($pr.repository.id)/refs"
        $ref = (Invoke-RestMethod -Uri "$refsUri`?filter=$([uri]::EscapeDataString(($name -replace '^refs/', '')))&api-version=7.1" -Headers $h).value | Where-Object name -eq $name
        if (-not $ref) { '{0} is already deleted' -f $name }
        elseif ($PSCmdlet.ShouldProcess($name, 'delete branch')) {
            $r = Send-Json POST "$refsUri`?api-version=7.1" @(@{ name = $name; oldObjectId = $ref.objectId; newObjectId = ('0' * 40) })
            'deleted {0}: {1}' -f $name, $r.value[0].updateStatus
        }
    }
}

if ($TaskState -or $Claim) {
    $linked = (Invoke-RestMethod -Uri "$base/$projectId/_apis/git/repositories/$($pr.repository.id)/pullRequests/$prId/workitems?api-version=7.1" -Headers $h).value.id
    Update-Tasks (@($linked) + @($Task) | Where-Object { $_ })
}
