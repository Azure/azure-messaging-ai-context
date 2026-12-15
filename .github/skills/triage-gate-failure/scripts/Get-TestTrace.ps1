<#
.SYNOPSIS
    Finds events in the ETL traces a failed gate job published, without downloading the whole artifact.

.DESCRIPTION
    Gate jobs publish etl_logs___default_<attempt>_<jobId>, which holds trace_MMddHHmm[_N].etl files
    named by their UTC start minute; one job can publish 10-20 GB. This script probes the files for the
    minutes in the window, newest first, and downloads them one at a time. It decodes each file with
    etldecode, prints the events whose func or content contains -Match, then deletes the file.
    It stops after the first file with hits unless -All is given.

    The default window is the 5 minutes before the job's failed task finished. When the job was rerun,
    the latest failed attempt is used (the newest attempt is often a cancelled or passing rerun); pick
    another with -Attempt.

.EXAMPLE
    & Get-TestTrace.ps1 -BuildId 193448871 -JobName resize_down -Match "Assert failed"
    & Get-TestTrace.ps1 -BuildId 193448871 -JobName resize_down -Match report_fault_if_necessary -From 2026-11-27T05:25Z -To 2026-11-27T05:44Z
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [int] $BuildId,
    [string] $JobName,
    [string] $JobId,
    [string] $Match = 'Assert failed',
    [datetime] $From,
    [datetime] $To,
    [switch] $All,
    [switch] $Keep,
    [int] $Attempt,
    [string] $Organization = 'msazure',
    [string] $Project = 'One'
)

$ErrorActionPreference = 'Stop'
$ext = Join-Path $env:TEMP 'azext_empty'; if (-not (Test-Path $ext)) { New-Item -ItemType Directory -Path $ext | Out-Null }
$env:AZURE_EXTENSION_DIR = $ext
$token = az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv
$h = @{ Authorization = "Bearer $token" }
$api = "https://dev.azure.com/$Organization/$Project/_apis/build/builds"

# Build the decoder outside the skill folder.
$work = Join-Path $env:LOCALAPPDATA 'triage-gate-failure'
$decoderSrc = Join-Path $PSScriptRoot 'etldecode'
$decoderDir = Join-Path $work 'etldecode'
$decoder = Join-Path $decoderDir 'out\etldecode.exe'
$srcTime = (Get-ChildItem $decoderSrc -File | Measure-Object LastWriteTimeUtc -Maximum).Maximum
if (-not (Test-Path $decoder) -or (Get-Item $decoder).LastWriteTimeUtc -lt $srcTime) {
    New-Item -ItemType Directory -Force -Path $decoderDir | Out-Null
    Copy-Item (Join-Path $decoderSrc '*') $decoderDir -Force
    dotnet build (Join-Path $decoderDir 'etldecode.csproj') -c Release -o (Join-Path $decoderDir 'out') -v q | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $decoder)) { throw "Building etldecode failed (dotnet build exit $LASTEXITCODE)" }
}

$tl = Invoke-RestMethod -Uri "$api/$BuildId/timeline?api-version=7.1" -Headers $h
$jobs = @($tl.records | Where-Object { $_.type -eq 'Job' })
if ($JobId) { $job = $jobs | Where-Object id -eq $JobId | Select-Object -First 1 }
elseif ($JobName) { $job = $jobs | Where-Object { $_.name -like "*$JobName*" -and ($_.result -in 'failed', 'canceled' -or $_.previousAttempts) } | Select-Object -First 1 }
else { $job = $jobs | Where-Object { $_.result -in 'failed', 'canceled' } | Select-Object -First 1 }
if (-not $job) { throw "No matching failed job in build $BuildId" }

# A rerun replaces the job record; the failed attempt lives in its own timeline.
$records = $tl.records
if (($Attempt -and $job.attempt -ne $Attempt) -or (-not $Attempt -and $job.result -ne 'failed' -and $job.previousAttempts)) {
    $prev = $job.previousAttempts | Where-Object { -not $Attempt -or $_.attempt -eq $Attempt } | Sort-Object attempt -Descending
    foreach ($p in $prev) {
        $ptl = Invoke-RestMethod -Uri "$api/$BuildId/timeline/$($p.timelineId)?api-version=7.1" -Headers $h
        $pj = $ptl.records | Where-Object id -eq $p.recordId
        if ($Attempt -or $pj.result -eq 'failed') { $job = $pj; $records = $ptl.records; break }
    }
}
'Job: {0} (attempt {1}, {2}, agent {3})' -f $job.name, $job.attempt, $job.result, $job.workerName

$task = $records | Where-Object { $_.parentId -eq $job.id -and $_.type -eq 'Task' -and $_.result -eq 'failed' } | Select-Object -First 1
if (-not $task.finishTime -and -not $job.finishTime -and -not $To) { throw "Attempt $($job.attempt) of this job has no finish time; pass -Attempt or -From/-To" }
$end = if ($To) { $To.ToUniversalTime() } elseif ($task.finishTime) { ([datetime]$task.finishTime).ToUniversalTime() } else { ([datetime]$job.finishTime).ToUniversalTime() }
$start = if ($From) { $From.ToUniversalTime() } else { $end.AddMinutes(-5) }
'Window: {0:u} .. {1:u}, match "{2}"' -f $start, $end, $Match

$artName = "etl_logs___default_$($job.attempt)_$($job.id)"
$art = Invoke-RestMethod -Uri "$api/$BuildId/artifacts?artifactName=$artName&api-version=7.1" -Headers $h
if (-not $art.resource.downloadUrl) { throw "Artifact $artName not found" }
$base = $art.resource.downloadUrl -replace '\?format=zip$', ''

Add-Type -AssemblyName System.Net.Http
$client = [System.Net.Http.HttpClient]::new()
$client.DefaultRequestHeaders.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $token)
$client.Timeout = [TimeSpan]::FromMinutes(30)
$dir = Join-Path $work "etl_$BuildId"; New-Item -ItemType Directory -Force -Path $dir | Out-Null

$minute = [datetime]::new($end.Year, $end.Month, $end.Day, $end.Hour, $end.Minute, 0, [DateTimeKind]::Utc)
$first = $start.AddMinutes(-1)
$found = $false
while ($minute -ge $first) {
    foreach ($suffix in @('_2', '_1', '')) {
        $name = 'trace_{0:MMddHHmm}{1}.etl' -f $minute, $suffix
        $resp = $client.SendAsync([System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, "${base}?format=file&subPath=/$name"), [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).Result
        if (-not $resp.IsSuccessStatusCode) { $resp.Dispose(); continue }
        $path = Join-Path $dir $name
        $fs = [IO.File]::Create($path); $resp.Content.ReadAsStreamAsync().Result.CopyTo($fs); $fs.Dispose(); $resp.Dispose()
        $hits = @(& $decoder $path '' $start.ToString('o') $end.ToString('o') $Match | Where-Object { $_ -and $_ -notmatch '^pids:' })
        '{0} ({1:N0} MB): {2} hits' -f $name, ((Get-Item $path).Length / 1MB), $hits.Count
        $hits | ForEach-Object { '  ' + $_.Substring(0, [Math]::Min(600, $_.Length)) }
        if (-not $Keep) { Remove-Item $path }
        if ($hits.Count -gt 0) { $found = $true }
    }
    if ($found -and -not $All) { break }
    $minute = $minute.AddMinutes(-1)
}
if (-not $Keep) { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
if (-not $found) { 'No events matched "{0}" in the window.' -f $Match }
