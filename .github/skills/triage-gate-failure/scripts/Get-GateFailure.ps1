<#
.SYNOPSIS
    Summarizes why an Azure DevOps build failed and, optionally, how often the same jobs failed elsewhere.

.DESCRIPTION
    Prints the build, its failed jobs (with agent and a log link to paste into a task) and failed tasks
    (with their error issues and the tail of their log), plus the ETL and SF log artifacts published for
    each failed job. With -HistoryDays, scans failed builds of the same pipeline in that window and lists
    the ones where a job with the same name (ignoring the configuration suffix) also failed. Sharded jobs
    (for example "Run non SF int tests (part_N)") run many tests, so pass -Match with the failing test name
    to keep only jobs whose failed-task errors or log tail contain it.

.EXAMPLE
    & Get-GateFailure.ps1 -BuildId 193448871 -HistoryDays 21
    & Get-GateFailure.ps1 -BuildId 193551943 -HistoryDays 14 -Match offload_store_multi_blob_loader_int
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [int] $BuildId,
    [string] $Organization = 'msazure',
    [string] $Project = 'One',
    [int] $LogLines = 25,
    [int] $HistoryDays = 0,
    [string] $Match
)

$ErrorActionPreference = 'Stop'
$ext = Join-Path $env:TEMP 'azext_empty'; if (-not (Test-Path $ext)) { New-Item -ItemType Directory -Path $ext | Out-Null }
$env:AZURE_EXTENSION_DIR = $ext
$token = az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv
$h = @{ Authorization = "Bearer $token" }
$api = "https://dev.azure.com/$Organization/$Project/_apis/build/builds"
$web = "https://$Organization.visualstudio.com/$Project/_build/results?buildId=$BuildId"

function Get-JobKey([string]$name) { ($name -replace '\s*\(.*\)\s*$', '' -replace '\s+test_configuration:\S+', '' -replace '\s+\S+_FSANITIZE_\S+', '').Trim() }

$b = Invoke-RestMethod -Uri "$api/${BuildId}?api-version=7.1" -Headers $h
'Build {0} | {1} | {2} {3} | source {4} ({5}) | PR {6} | queued {7:u} finished {8:u}' -f $BuildId, $b.definition.name, $b.status, $b.result, $b.sourceVersion.Substring(0, 9), $b.sourceBranch, $b.triggerInfo.'pr.number', $b.queueTime, $b.finishTime
$web

$tl = Invoke-RestMethod -Uri "$api/$BuildId/timeline?api-version=7.1" -Headers $h
'Jobs: ' + (($tl.records | Where-Object type -eq 'Job' | Group-Object state, result | ForEach-Object { "$($_.Name)=$($_.Count)" }) -join '; ')
$arts = (Invoke-RestMethod -Uri "$api/$BuildId/artifacts?api-version=7.1" -Headers $h).value

$failedJobs = @($tl.records | Where-Object { $_.type -eq 'Job' -and $_.result -in 'failed', 'canceled' })
# A rerun replaces the job record; show the latest failed attempt, which lives in its own timeline.
$recordsByJob = @{}
foreach ($j in @($failedJobs)) { $recordsByJob[$j.id] = $tl.records }
foreach ($j in @($tl.records | Where-Object { $_.type -eq 'Job' -and $_.previousAttempts -and $_.result -ne 'failed' })) {
    foreach ($p in ($j.previousAttempts | Sort-Object attempt -Descending)) {
        $ptl = Invoke-RestMethod -Uri "$api/$BuildId/timeline/$($p.timelineId)?api-version=7.1" -Headers $h
        $pj = $ptl.records | Where-Object id -eq $p.recordId
        if ($pj.result -eq 'failed') {
            $pj | Add-Member -NotePropertyName rerunResult -NotePropertyValue $(if ($j.result) { $j.result } else { $j.state }) -Force
            $failedJobs = @($failedJobs | Where-Object id -ne $j.id) + $pj
            $recordsByJob[$pj.id] = $ptl.records
            break
        }
    }
}
foreach ($j in $failedJobs) {
    ''
    '== {0} JOB: {1}' -f $j.result.ToUpper(), $j.name
    '   attempt {0}{1} | agent {2} | {3:u} .. {4:u}' -f $j.attempt, $(if ($j.rerunResult) { " (rerun: $($j.rerunResult))" } else { '' }), $j.workerName, $j.startTime, $j.finishTime
    $j.issues | Where-Object type -eq 'error' | ForEach-Object { '   job error: ' + $_.message }
    $tasks = @($recordsByJob[$j.id] | Where-Object { $_.parentId -eq $j.id -and $_.type -eq 'Task' -and $_.result -in 'failed', 'canceled' })
    foreach ($t in $tasks) {
        '   -- task: {0} ({1}) | log {2}' -f $t.name, $t.result, $t.log.id
        '      link: {0}&view=logs&j={1}&t={2}' -f $web, $j.id, $t.id
        $t.issues | Where-Object type -eq 'error' | Select-Object -First 5 | ForEach-Object { '      error: ' + $_.message.Substring(0, [Math]::Min(400, $_.message.Length)) }
        if ($t.log.id -and $LogLines -gt 0) {
            $log = Invoke-RestMethod -Uri "$api/$BuildId/logs/$($t.log.id)?api-version=7.1" -Headers $h
            ($log -split "`n") | Where-Object { $_ -match '\S' } | Select-Object -Last $LogLines | ForEach-Object { '      | ' + $_.TrimEnd().Substring(0, [Math]::Min(300, $_.TrimEnd().Length)) }
        }
    }
    $arts | Where-Object { $_.name -like "*_$($j.id)" } | ForEach-Object { '   artifact: {0} ({1:N0} bytes)' -f $_.name, [int64]$_.resource.properties.artifactsize }
}

if ($HistoryDays -gt 0 -and $failedJobs.Count -gt 0) {
    $keys = $failedJobs | ForEach-Object { Get-JobKey $_.name } | Sort-Object -Unique
    ''
    '== History: failed builds of {0} in the last {1} days with a failed job matching: {2}{3}' -f $b.definition.name, $HistoryDays, ($keys -join ' | '), $(if ($Match) { " whose log mentions '$Match'" } else { '' })
    $min = (Get-Date).ToUniversalTime().AddDays(-$HistoryDays).ToString('o')
    $list = (Invoke-RestMethod -Uri "$api`?definitions=$($b.definition.id)&minTime=$min&resultFilter=failed&`$top=400&api-version=7.1" -Headers $h).value
    $hits = 0
    foreach ($fb in $list) {
        if ($fb.id -eq $BuildId) { continue }
        try { $ftl = Invoke-RestMethod -Uri "$api/$($fb.id)/timeline?api-version=7.1" -Headers $h } catch { continue }
        foreach ($r in ($ftl.records | Where-Object { $_.type -eq 'Job' -and $_.result -eq 'failed' -and (Get-JobKey $_.name) -in $keys })) {
            if ($Match) {
                $text = ''
                foreach ($t in ($ftl.records | Where-Object { $_.parentId -eq $r.id -and $_.type -eq 'Task' -and $_.result -eq 'failed' })) {
                    $text += ($t.issues | ForEach-Object { $_.message }) -join "`n"
                    if ($t.log.id) { $text += (((Invoke-RestMethod -Uri "$api/$($fb.id)/logs/$($t.log.id)?api-version=7.1" -Headers $h) -split "`n") | Select-Object -Last 80) -join "`n" }
                }
                if ($text.IndexOf($Match, [StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
            }
            $hits++
            '   {0:u} build {1} PR {2} | {3} | agent {4}' -f ([datetime]$r.finishTime).ToUniversalTime(), $fb.id, $fb.triggerInfo.'pr.number', $r.name, $r.workerName
        }
    }
    '   {0} matching failed jobs in {1} failed builds scanned' -f $hits, $list.Count
}
