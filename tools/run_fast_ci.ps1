#requires -Version 7.2
param(
    [string]$Godot = $env:GODOT_BIN,
    [string]$ExpectedEngineVersion = '4.8.stable.official.6b1d9928d',
    [ValidateRange(1, 1800)][int]$TimeoutSeconds = 300
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$selected = @('economy_catalog_test.gd', 'prefab_catalog_test.gd',
    'game_command_test.gd', 'unit_order_test.gd', 'wave_director_test.gd',
    'game_session_test.gd', 'save_entities_test.gd', 'tutorial_progress_test.gd',
    'defend_occupied_anchor_physics_test.gd', 'combat_group_contact_physics_test.gd',
    'hold_position_physics_test.gd', 'hold_ranged_physics_test.gd',
    'invasion_profile_values_test.gd', 'invasion_profile_world_test.gd',
    'invasion_profile_flow_test.gd', 'furnace_lifecycle_physics_test.gd',
    'fetch_access_physics_test.gd', 'halberdier_loadout_physics_test.gd', 'hold_tutorial_physics_test.gd', 'escrow_exit_physics_test.gd',
    'blueprint_library_test.gd', 'blueprint_exchange_test.gd',
    'blueprint_stale_library_test.gd', 'blueprint_library_recovery_test.gd',
    'blueprint_rename_test.gd', 'blueprint_duplicate_test.gd',
    'map_preset_test.gd', 'map_preset_cancel_test.gd',
    'map_preset_reason_test.gd', 'menu_feedback_test.gd',
    'terrain_draft_test.gd', 'terrain_document_test.gd', 'map_definition_test.gd', 'map_project_test.gd', 'map_draft_test.gd', 'map_editor_tools_test.gd', 'editor_playtest_test.gd',
    'map_project_catalog_test.gd', 'map_project_browser_test.gd', 'terrain_brush_test.gd')
if ([string]::IsNullOrWhiteSpace($Godot)) { throw 'Set GODOT_BIN or pass -Godot with the installed Windows Godot executable.' }
$enginePath = (Get-Command $Godot -ErrorAction Stop).Source
foreach ($test in $selected) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot "tests/$test") -PathType Leaf)) { throw "Missing CI suite: $test" }
}
$runId = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss-fff') + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
$relativeRun = "output/ci/$runId"
$runDir = Join-Path $projectRoot $relativeRun
if (Test-Path -LiteralPath $runDir) { throw 'Refusing to overwrite a previous CI run.' }
New-Item -ItemType Directory -Path $runDir | Out-Null
$oldEnvironment = @{ APPDATA = $env:APPDATA; LOCALAPPDATA = $env:LOCALAPPDATA }
try {
    foreach ($key in @('APPDATA', 'LOCALAPPDATA')) {
        $profilePath = Join-Path $runDir "import-profile/$key"
        New-Item -ItemType Directory -Path $profilePath -Force | Out-Null
        [Environment]::SetEnvironmentVariable($key, $profilePath, 'Process')
    }
    $engineVersion = (& $enginePath --version | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $engineVersion -ne $ExpectedEngineVersion) {
        throw "Godot version mismatch. Expected $ExpectedEngineVersion, got $engineVersion. No suite started."
    }
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $enginePath
    $info.WorkingDirectory = $projectRoot
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    foreach ($argument in @('--headless', '--editor', '--path', $projectRoot, '--import')) { $info.ArgumentList.Add($argument) }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    try {
        $null = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(240000)) {
            $process.Kill($true)
            $process.WaitForExit()
            throw 'Owned CI import process exceeded 240 seconds; no suite started.'
        }
        $importText = $stdout.GetAwaiter().GetResult() + $stderr.GetAwaiter().GetResult()
        $importText | Set-Content -LiteralPath (Join-Path $runDir 'import.log') -Encoding UTF8
        if ($process.ExitCode -ne 0 -or $importText -match 'SCRIPT ERROR|Parse Error|Compile Error') { throw 'Godot import failed; inspect this run import.log.' }
    } finally { $process.Dispose() }
    & (Join-Path $projectRoot 'tests/run_regression.ps1') -Godot $enginePath -Group headless -Test $selected -TimeoutSeconds $TimeoutSeconds -Report "$relativeRun/regression.json"
    $runnerExit = $LASTEXITCODE
    $reportPath = Join-Path $runDir 'regression.json'
    if (-not (Test-Path -LiteralPath $reportPath)) { throw 'Regression runner produced no report.' }
    $report = Get-Content -LiteralPath $reportPath -Raw | ConvertFrom-Json
    $passed = $runnerExit -eq 0 -and $report.selected -eq $selected.Count -and $report.completed -eq $selected.Count -and $report.passed -eq $selected.Count -and $report.failed -eq 0 -and $report.source_changed -eq $false -and $report.run_passed -eq $true
    $summary = [ordered]@{
        scope = ('{0} focused CPU suites including Training, paid military, heat, occupied-input recovery and portable library transactions and generated-map presets, portable authored maps, combined authoring history and isolated editor playtests; full GPU and long natural matches are separate.' -f $selected.Count)
        passed = $passed; engine_version = $engineVersion; selected = $selected
        report = $reportPath; runner_exit_code = $runnerExit
        source_count = @($report.source_sha256.PSObject.Properties).Count
        wrapper_sha256 = (Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
        user_data_isolation = 'CI import profile and regression per-suite profiles; original environment restored in finally.'
        whole_plan_completed = $false
    }
    $summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $runDir 'summary.json') -Encoding UTF8
    Write-Host "CI_REPORT=$reportPath"
    if (-not $passed) { throw 'Focused CPU CI failed. Original reports, logs and failed suites are preserved.' }
    Write-Host ('PASS: focused CPU CI ({0} suites).' -f $selected.Count)
} finally {
    foreach ($key in @('APPDATA', 'LOCALAPPDATA')) { [Environment]::SetEnvironmentVariable($key, $oldEnvironment[$key], 'Process') }
}
