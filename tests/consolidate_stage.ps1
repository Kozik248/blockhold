param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-z0-9-]+$')][string]$Prefix,
    [string]$Stage = '',
    [string[]]$Notes = @()
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$outputDir = Join-Path $projectRoot 'output'
$runs = @(Get-ChildItem -LiteralPath $outputDir -Filter "$Prefix-*.json" | ForEach-Object {
    $data = Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json
    if ($data.run_id -and $data.results -and $data.completed -eq $data.selected) {
        [pscustomobject]@{ file = $_.Name; data = $data }
    }
} | Sort-Object { $_.data.run_id })
if ($runs.Count -eq 0) { throw 'No complete stage runs.' }
# A failed original run may time out after its successful retry finishes.
# Order by invocation ID, never LastWriteTime, to select the newer attempt.
$latest = @{}
$logDirs = @()
foreach ($run in $runs) {
    $data = $run.data
    $logDir = Join-Path $projectRoot ".godot/regression/$($data.run_id)"
    if (Test-Path -LiteralPath $logDir) { $logDirs += $logDir }
    foreach ($result in $data.results) {
        $latest["$($result.test):$($result.renderer)"] = [ordered]@{
            test = $result.test; renderer = $result.renderer; passed = $result.passed
            summary = $result.summary; report = $run.file; run_id = $data.run_id
            source_changed = $data.source_changed
        }
    }
}
$profiles = @($latest.Values | Sort-Object test, renderer)
$acceptance = [ordered]@{
    stage = $Stage; passed = @($profiles | Where-Object passed).Count
    failed = @($profiles | Where-Object { -not $_.passed }).Count
    selection = 'Newest complete invocation per test and renderer; original failures retained'
    reports = @($runs.file); profiles = $profiles; notes = $Notes
}
$acceptance | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $outputDir "$Prefix-acceptance.json") -Encoding UTF8
if ($logDirs.Count -gt 0) {
    Compress-Archive -LiteralPath @($logDirs | Select-Object -Unique) -DestinationPath (Join-Path $outputDir "$Prefix-logs.zip") -Force
}
Write-Host ("{0}: {1} profiles PASS, {2} FAIL" -f $Stage, $acceptance.passed, $acceptance.failed)
if ($acceptance.failed -gt 0) { exit 1 }
