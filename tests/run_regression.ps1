param(
    [string]$Godot = 'godot',
    [ValidateSet('headless', 'gpu', 'long', 'all')][string]$Group = 'headless',
    [string[]]$Test = @(),
    [int]$TimeoutSeconds = 900,
    [string]$Report = 'output/regression-current.json'
)

$ErrorActionPreference = 'Stop'
if ($TimeoutSeconds -le 0) { throw 'TimeoutSeconds must be positive.' }
$projectRoot = Split-Path -Parent $PSScriptRoot
$engineCommand = Get-Command $Godot -ErrorAction Stop
$enginePath = $engineCommand.Source
$gpuTests = @('block_icon_render_test.gd', 'line_build_input_test.gd',
    'quarry_spiral_render_test.gd', 'task_marker_input_test.gd',
    'art_render_test.gd', 'warehouse_stack_render_test.gd', 'deconstruct_input_test.gd',
    'rts_selection_input_test.gd', 'task_cards_input_test.gd', 'unit_order_input_test.gd',
    'first_game_help_input_test.gd', 'work_diagnostics_input_test.gd', 'craft_batches_input_test.gd',
    'production_queue_input_test.gd', 'production_policy_input_test.gd', 'stockpile_filter_input_test.gd',
    'selection_groups_input_test.gd', 'chop_area_input_test.gd', 'save_slots_input_test.gd',
    'manual_queue_input_test.gd', 'marker_activity_input_test.gd', 'marker_worker_limit_input_test.gd', 'marker_filter_input_test.gd', 'forestry_zone_input_test.gd', 'cleanup_zone_input_test.gd', 'tunnel_input_test.gd')
$gpuTests += 'blueprint_library_input_test.gd'
$gpuTests += 'blueprint_history_input_test.gd'
$gpuTests += 'blueprint_move_input_test.gd'
$gpuTests += 'build_shapes_input_test.gd'
$gpuTests += 'marker_staffing_input_test.gd'
$gpuTests += 'gate_input_test.gd'
$gpuTests += 'multistorey_build_render_test.gd'
$gpuTests += 'build_access_diagnostics_render_test.gd'
$longTests = @('large_world_test.gd', 'extreme_performance_test.gd')
$allTests = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*_test.gd' | Sort-Object Name)
$selected = @($allTests | Where-Object {
    $name = $_.Name
    if ($Test.Count -gt 0) { return $name -in $Test }
    switch ($Group) {
        'headless' { return $name -notin $gpuTests -and $name -notin $longTests }
        'gpu' { return $name -in $gpuTests }
        'long' { return $name -in $longTests }
        'all' { return $true }
    }
})
if ($selected.Count -eq 0) { throw 'No matching test suites.' }
foreach ($name in $Test) {
    if ($name -notin $allTests.Name) { throw "Unknown test suite: $name" }
}
$runId = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$runDir = Join-Path $projectRoot ".godot/regression/$runId"
New-Item -ItemType Directory -Path $runDir -Force | Out-Null
$results = [System.Collections.Generic.List[object]]::new()
$version = (& $enginePath --version | Out-String).Trim()
$revision = (& git -C $projectRoot rev-parse HEAD | Out-String).Trim()
$workingChanges = @(& git -C $projectRoot status --short)
function Get-RegressionSourceHashes {
    $sourceDirs = @('scripts', 'scenes', 'data', 'tests') | ForEach-Object { Join-Path $projectRoot $_ }
    $sourceFiles = @(Get-ChildItem -LiteralPath $sourceDirs -File -Recurse |
        Where-Object { $_.Extension -in @('.gd', '.tscn', '.json', '.ps1') })
    $sourceFiles += Get-Item -LiteralPath (Join-Path $projectRoot 'project.godot')
    $hashes = [ordered]@{}
    foreach ($sourceFile in $sourceFiles | Sort-Object FullName) {
        $relative = $sourceFile.FullName.Substring($projectRoot.Length + 1).Replace('\', '/')
        $hashes[$relative] = (Get-FileHash -LiteralPath $sourceFile.FullName -Algorithm SHA256).Hash
    }
    return $hashes
}
$sourceHashes = Get-RegressionSourceHashes
$reportPath = if ([IO.Path]::IsPathRooted($Report)) { $Report } else { Join-Path $projectRoot $Report }
New-Item -ItemType Directory -Path (Split-Path -Parent $reportPath) -Force | Out-Null

foreach ($suite in $selected) {
    $suiteHash = (Get-FileHash -LiteralPath $suite.FullName -Algorithm SHA256).Hash
    $gpu = $suite.Name -in $gpuTests -or $Group -eq 'gpu'
    $profile = Join-Path $runDir $suite.BaseName
    New-Item -ItemType Directory -Path $profile -Force | Out-Null
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $enginePath
    $info.WorkingDirectory = $projectRoot
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.EnvironmentVariables['APPDATA'] = $profile
    $info.EnvironmentVariables['LOCALAPPDATA'] = $profile
    $renderArg = if ($gpu) { '' } else { '--headless ' }
    $engineLog = Join-Path $profile 'engine.log'
    $info.Arguments = $renderArg + '--audio-driver Dummy --path "' + $projectRoot +
        '" --log-file "' + $engineLog + '" --script res://tests/' + $suite.Name
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    $clock = [Diagnostics.Stopwatch]::StartNew()
    try {
        $null = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
        if ($timedOut) { $process.Kill(); $process.WaitForExit() }
        $log = $stdout.GetAwaiter().GetResult() + "`n" + $stderr.GetAwaiter().GetResult()
        $exitCode = $process.ExitCode
    } finally {
        $clock.Stop()
        $process.Dispose()
    }
    $logPath = Join-Path $profile 'test.log'
    [IO.File]::WriteAllText($logPath, $log)
    $summaries = @($log -split "`r?`n" | Where-Object { $_ -match '^(PASS|FAIL):' })
    # A ConfigFile parse error is intentionally exercised by settings tests;
    # only GDScript diagnostics (not arbitrary data-parser messages) fail here.
    $scriptErrors = @($log -split "`r?`n" | Where-Object { $_ -match 'SCRIPT ERROR|^\s*(Parse|Compile) Error:' })
    $passed = -not $timedOut -and $exitCode -eq 0 -and $scriptErrors.Count -eq 0 `
        -and @($summaries | Where-Object { $_ -match '^PASS:' }).Count -gt 0 `
        -and @($summaries | Where-Object { $_ -match '^FAIL:' }).Count -eq 0
    $results.Add([pscustomobject]@{
        test = $suite.Name; passed = $passed; exit_code = $exitCode
        timed_out = $timedOut; seconds = [Math]::Round($clock.Elapsed.TotalSeconds, 2)
        renderer = $(if ($gpu) { 'gpu' } else { 'headless' })
        summary = $summaries; script_errors = $scriptErrors; log = $logPath
        engine_log = $engineLog; test_sha256 = $suiteHash
    })
    $sourceChangedFiles = @()
    $sourceChanged = $null # Only the final report confirms run-wide source coherence.
    if ($results.Count -eq $selected.Count) {
        $endingHashes = Get-RegressionSourceHashes
        $sourceKeys = @(@($sourceHashes.Keys) + @($endingHashes.Keys) | Sort-Object -Unique)
        $sourceChangedFiles = @($sourceKeys | Where-Object { $sourceHashes[$_] -ne $endingHashes[$_] })
        $sourceChanged = $sourceChangedFiles.Count -gt 0
    }
    $reportData = [ordered]@{
        run_id = $runId; source_commit = $revision; working_changes = $workingChanges; engine_version = $version
        group = $Group; timeout_seconds = $TimeoutSeconds; selected = $selected.Count
        completed = $results.Count; passed = @($results | Where-Object passed).Count
        failed = @($results | Where-Object { -not $_.passed }).Count
        user_data_isolation = 'Separate APPDATA/LOCALAPPDATA per suite'
        source_sha256 = $sourceHashes; source_changed = $sourceChanged; source_changed_files = $sourceChangedFiles
        results = @($results.ToArray())
    }
    $reportData | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding UTF8
    Write-Host ('{0} [{1}/{2}] {3} ({4}s)' -f $(if ($passed) { 'PASS' } else { 'FAIL' }),
        $results.Count, $selected.Count, $suite.Name, [Math]::Round($clock.Elapsed.TotalSeconds, 2))
}
if (@($results | Where-Object { -not $_.passed }).Count -gt 0) { exit 1 }
exit 0
