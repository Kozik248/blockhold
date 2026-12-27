param(
    [string]$Godot = 'godot',
    [ValidateSet('headless', 'gpu', 'long', 'all')][string]$Group = 'headless',
    [string[]]$Test = @(),
    [int]$TimeoutSeconds = 900,
    [int]$GpuLockTimeoutSeconds = 900,
    [string]$Report = 'output/regression-current.json'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'regression_artifacts.ps1')
. (Join-Path $PSScriptRoot 'regression_gpu_lock.ps1')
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
$gpuTests += 'blueprint_exchange_input_test.gd'
$gpuTests += 'blueprint_stale_library_input_test.gd'
$gpuTests += 'blueprint_rename_input_test.gd'
$gpuTests += 'blueprint_duplicate_input_test.gd'
$gpuTests += 'map_preset_input_test.gd'
$gpuTests += 'equipping_traffic_render_test.gd'
$gpuTests += 'idle_return_rearm_render_test.gd'
$gpuTests += 'load_population_render_test.gd'
$gpuTests += 'minimap_initial_world_render_test.gd'
$gpuTests += 'group_planning_budget_render_test.gd'
$gpuTests += 'group_access_stairs_render_test.gd'
$gpuTests += 'blueprint_history_input_test.gd'
$gpuTests += 'blueprint_move_input_test.gd'
$gpuTests += 'build_shapes_input_test.gd'
$gpuTests += 'marker_staffing_input_test.gd'
$gpuTests += 'gate_input_test.gd'
$gpuTests += 'multistorey_build_render_test.gd'
$gpuTests += 'build_access_diagnostics_render_test.gd'
$gpuTests += 'castle_build_render_test.gd'
$gpuTests += 'worker_traffic_return_render_test.gd'
$gpuTests += 'flat_walk_profile_render_test.gd'
$gpuTests += 'warehouse_occupied_delivery_render_test.gd'
$gpuTests += 'economy_extension_render_test.gd'
$gpuTests += 'extended_build_salvage_render_test.gd'
$gpuTests += 'required_support_render_test.gd'
$gpuTests += 'economy_dependency_extension_render_test.gd'
$gpuTests += 'material_balance_render_test.gd'
$gpuTests += 'combat_prefab_geometry_render_test.gd'
$gpuTests += 'combat_hostility_render_test.gd'
$gpuTests += 'world_minimap_render_test.gd'
$gpuTests += 'station_recipe_render_test.gd'
$gpuTests += 'recipe_policy_render_test.gd'
$gpuTests += 'station_recipe_input_test.gd'
$gpuTests += 'second_recipe_build_render_test.gd'
$gpuTests += 'audio_settings_render_test.gd'
$gpuTests += 'camera_control_settings_render_test.gd'
$gpuTests += 'camera_keybindings_render_test.gd'
$gpuTests += 'ui_scale_settings_render_test.gd'
$gpuTests += 'training_wave_scale_render_test.gd'
$gpuTests += 'large_recipe_inputs_render_test.gd'
$gpuTests += 'recipe_bundle_render_test.gd'
$gpuTests += 'recipe_bundle_input_test.gd'
$gpuTests += 'humanoid_rig_render_test.gd'
$gpuTests += 'automatic_targeting_input_test.gd'
$gpuTests += 'combat_animation_render_test.gd'
$gpuTests += 'unit_death_animation_render_test.gd'
$gpuTests += 'unit_health_indicator_render_test.gd'
$gpuTests += 'equipping_animation_render_test.gd'
$gpuTests += 'unit_selection_details_render_test.gd'
$gpuTests += 'typed_unit_damage_render_test.gd'
$gpuTests += 'recipe_work_units_input_test.gd'
$gpuTests += 'recipe_work_units_render_test.gd'
$gpuTests += 'large_construction_receipt_render_test.gd'
$gpuTests += 'equipment_loadout_render_test.gd'
$gpuTests += 'unit_regeneration_render_test.gd'
$gpuTests += 'equipment_health_bonus_render_test.gd'
$gpuTests += 'unit_line_of_sight_render_test.gd'
$gpuTests += 'music_director_render_test.gd'
$gpuTests += 'rack_loadout_inspector_render_test.gd'
$gpuTests += 'halberdier_loadout_render_test.gd'
$gpuTests += 'compact_unit_hud_render_test.gd'
$gpuTests += 'segment_contact_render_test.gd'
$gpuTests += 'archer_projectile_render_test.gd'
$gpuTests += 'fiber_production_render_test.gd'
$gpuTests += 'workbench_production_render_test.gd'
$gpuTests += 'workbench_fiber_chain_render_test.gd'
$gpuTests += 'stock_summary_render_test.gd'
$gpuTests += 'heat_recipe_render_test.gd'
$gpuTests += 'world_seed_render_test.gd'
$gpuTests += 'save_preferences_render_test.gd'
$gpuTests += 'escrow_exit_render_test.gd'
$gpuTests += 'fetch_access_render_test.gd'
$gpuTests += 'combat_approach_render_test.gd'
$gpuTests += 'combat_group_contact_render_test.gd'
$gpuTests += 'hold_position_render_test.gd'
$longTests = @('large_world_test.gd', 'extreme_performance_test.gd')
$gpuTests += 'refund_recovery_render_test.gd'
$gpuTests += 'furnace_production_render_test.gd'
$gpuTests += 'halberdier_production_render_test.gd'
$gpuTests += 'anvil_production_render_test.gd'
$gpuTests += 'production_progress_render_test.gd'
$gpuTests += 'machine_shop_render_test.gd'
$gpuTests += 'laboratory_render_test.gd'
$gpuTests += 'save_slot_details_render_test.gd'
$gpuTests += 'save_preview_render_test.gd'
$gpuTests += 'menu_scroll_render_test.gd'
$gpuTests += 'laboratory_raw_chain_render_test.gd'
$gpuTests += 'rope_bridge_render_test.gd'
$gpuTests += 'ammunition_capacity_render_test.gd'
$gpuTests += 'natural_start_render_test.gd'
$gpuTests += 'natural_buried_stone_render_test.gd'
$longTests += 'natural_economy_twenty_seed_test.gd'
$longTests += 'natural_archipelago_twenty_seed_test.gd'
$gpuTests += 'loose_resource_reachability_render_test.gd'
$gpuTests += 'idle_pickup_stand_render_test.gd'
$gpuTests += 'map_layout_render_test.gd'
$gpuTests += 'map_layout_economy_render_test.gd'
$gpuTests += 'siege_map_render_test.gd'
$gpuTests += 'siege_map_economy_render_test.gd'
$gpuTests += 'menu_version_render_test.gd'
$gpuTests += 'construction_loose_resource_render_test.gd'
$gpuTests += 'defend_occupied_anchor_render_test.gd'
$longTests += 'natural_first_defender_test.gd'
$gpuTests += 'natural_first_defender_render_test.gd'
$gpuTests += 'gap_jump_save_render_test.gd'
$gpuTests += 'defend_travel_contact_render_test.gd'
$gpuTests += 'worker_traffic_siding_render_test.gd'
$gpuTests += 'military_traffic_siding_render_test.gd'
$gpuTests += 'attack_navigation_wait_render_test.gd'
$gpuTests += 'arbalist_projectile_render_test.gd'
$gpuTests += 'mixed_ranged_classes_render_test.gd'
$gpuTests += 'hold_arbalist_render_test.gd'
$gpuTests += 'mining_return_contact_render_test.gd'
$gpuTests += 'attack_descending_target_render_test.gd'
$gpuTests += 'terrain_editor_input_test.gd'
$gpuTests += 'terrain_file_input_test.gd'
$gpuTests += 'custom_map_render_test.gd'
$gpuTests += 'map_editor_input_test.gd'
$gpuTests += 'editor_playtest_render_test.gd'
$gpuTests += 'map_project_browser_input_test.gd'
$gpuTests += 'terrain_brush_input_test.gd'
$gpuTests += 'authored_archipelago_input_test.gd'
$gpuTests += 'map_preview_input_test.gd'
$gpuTests += 'map_sculpt_input_test.gd'
$gpuTests += 'map_spatial_marker_input_test.gd'
$gpuTests += 'map_brush_feedback_input_test.gd'
$gpuTests += 'map_object_preview_input_test.gd'
$gpuTests += 'map_history_shortcut_input_test.gd'
$gpuTests += 'map_start_failure_feedback_input_test.gd'
$gpuTests += 'map_material_sampler_input_test.gd'
$gpuTests += 'map_project_rules_playtest_render_test.gd'
$gpuTests += 'map_generate_project_input_test.gd'
$gpuTests += 'map_biome_playtest_render_test.gd'
$gpuTests += 'authored_start_view_render_test.gd'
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
$usesGpu = $Group -eq 'gpu' -or @($selected | Where-Object { $_.Name -in $gpuTests }).Count -gt 0
$gpuDesktopLock = Enter-RegressionGpuDesktopLock -Required $usesGpu -TimeoutSeconds $GpuLockTimeoutSeconds
try {
$runId = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$runDir = Join-Path $projectRoot ".godot/regression/$runId"
New-Item -ItemType Directory -Path $runDir -Force | Out-Null
$priorPngSnapshot = Initialize-RegressionPngSnapshot -OutputDir (Join-Path $projectRoot 'output') -SnapshotDir (Join-Path $runDir 'artifacts-before')
$results = [System.Collections.Generic.List[object]]::new()
$version = (& $enginePath --version | Out-String).Trim()
$revision = (& git -C $projectRoot rev-parse HEAD | Out-String).Trim()
$workingChanges = @(& git -C $projectRoot status --short)
function Get-RegressionSourceHashes {
    $sourceDirs = @('scripts', 'scenes', 'data', 'tests', 'audio') | ForEach-Object { Join-Path $projectRoot $_ } | Where-Object { Test-Path -LiteralPath $_ -PathType Container }
    $sourceFiles = @(Get-ChildItem -LiteralPath $sourceDirs -File -Recurse |
        Where-Object { $_.Extension -in @('.gd', '.tscn', '.json', '.ps1', '.wav', '.gdshader', '.gdshaderinc') })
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
    $beforePng = Get-RegressionPngState -OutputDir (Join-Path $projectRoot 'output')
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
        $timedOut = $false
        $scriptErrorTerminated = $false
        $liveScriptErrorDetected = $false
        while (-not $process.WaitForExit(250)) {
            # A script parse/runtime failure can leave SceneTree running forever.
            # Read the engine's own per-suite log; ConfigFile/data errors stay valid.
            $liveLog = ''
            if ([IO.File]::Exists($engineLog)) {
                try {
                    $sharedLogStream = [IO.File]::Open($engineLog, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
                    $liveReader = [IO.StreamReader]::new($sharedLogStream)
                    try { $liveLog = $liveReader.ReadToEnd() } finally { $liveReader.Dispose() }
                } catch [IO.IOException] { }
            }
            if ($liveLog -match 'SCRIPT ERROR|(?m)^\s*(Parse|Compile) Error:') {
                $liveScriptErrorDetected = $true
                if (-not $process.HasExited) {
                    try { $process.Kill(); $scriptErrorTerminated = $true } catch [InvalidOperationException] { }
                }
                break
            }
            if ($clock.Elapsed.TotalSeconds -ge $TimeoutSeconds) {
                $timedOut = -not $process.HasExited
                if ($timedOut) {
                    try { $process.Kill() } catch [InvalidOperationException] { }
                }
                break
            }
        }
        $process.WaitForExit()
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
    $passed = -not $timedOut -and -not $liveScriptErrorDetected -and $exitCode -eq 0 -and $scriptErrors.Count -eq 0 `
        -and @($summaries | Where-Object { $_ -match '^PASS:' }).Count -gt 0 `
        -and @($summaries | Where-Object { $_ -match '^FAIL:' }).Count -eq 0
    $pngCapture = Save-RegressionPngChanges -OutputDir (Join-Path $projectRoot 'output') -ProfileDir $profile -Before $beforePng
    $passed = $passed -and $pngCapture.complete
    $results.Add([pscustomobject]@{
        test = $suite.Name; passed = $passed; exit_code = $exitCode
        timed_out = $timedOut; terminated_on_script_error = $scriptErrorTerminated; live_script_error_detected = $liveScriptErrorDetected; seconds = [Math]::Round($clock.Elapsed.TotalSeconds, 2)
        renderer = $(if ($gpu) { 'gpu' } else { 'headless' })
        summary = $summaries; script_errors = $scriptErrors; log = $logPath
        engine_log = $engineLog; test_sha256 = $suiteHash
        png_artifacts = $pngCapture.changed; removed_pngs = $pngCapture.removed; artifact_capture_errors = $pngCapture.errors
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
        gpu_desktop_lock = [ordered]@{ required = $gpuDesktopLock.required; name = $gpuDesktopLock.name; acquired = $gpuDesktopLock.acquired; wait_seconds = $gpuDesktopLock.wait_seconds; acquired_at_utc = $gpuDesktopLock.acquired_at_utc }
        completed = $results.Count; passed = @($results | Where-Object passed).Count
        failed = @($results | Where-Object { -not $_.passed }).Count
        user_data_isolation = 'Separate APPDATA/LOCALAPPDATA per suite'
        prior_png_snapshot = $priorPngSnapshot
        artifact_preservation = 'Pre-run PNG copies plus observed per-suite PNG snapshots and SHA256; tests may replace root outputs'
        source_sha256 = $sourceHashes; source_changed = $sourceChanged; source_changed_files = $sourceChangedFiles
        run_passed = $(if ($null -eq $sourceChanged) { $null } else { -not $sourceChanged -and @($results | Where-Object { -not $_.passed }).Count -eq 0 })
        results = @($results.ToArray())
    }
    $reportData | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding UTF8
    Write-Host ('{0} [{1}/{2}] {3} ({4}s)' -f $(if ($passed) { 'PASS' } else { 'FAIL' }),
        $results.Count, $selected.Count, $suite.Name, [Math]::Round($clock.Elapsed.TotalSeconds, 2))
}
if ($sourceChanged -eq $true) {
    Write-Host ('FAIL: regression source snapshot changed in {0} file(s); see source_changed_files in the report.' -f $sourceChangedFiles.Count)
    exit 2
}
if (@($results | Where-Object { -not $_.passed }).Count -gt 0) { exit 1 }
exit 0

} finally {
    Exit-RegressionGpuDesktopLock -State $gpuDesktopLock
}

