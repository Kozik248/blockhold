#requires -Version 7.2
# Runs regression suites in parallel, as fast as this computer allows. Nothing runs inside the repository:
# every attempt gets its own project view (links to one snapshot of the sources), an empty output folder and
# its own user profile, so suites cannot see each other. A suite passes under exactly the same rules as in
# run_regression.ps1, which stays the reference that runs one suite at a time.
param(
    [string]$Godot = 'godot',
    [ValidateSet('all', 'fast')][string]$Group = 'all',
    [string[]]$Test = @(),
    [Parameter(Mandatory)][string]$ReportDir,
    [string]$WorkDir = (Join-Path $env:ProgramData 'BlockholdTesty')
)
$ErrorActionPreference = 'Stop'
$cpuLimit = 88      # Percent of all logical processors. Above it suites start to miss their wall-clock limits.
$gpuLimit = 92      # Percent reported by nvidia-smi.
$calmLoad = 60      # A failure seen below this processor load is not blamed on the load.
$cpuStartSeconds = 2.5 # A new process shows in the measured processor load only after a moment.
$splitSuites = @{ # BLOCKHOLD_SEED_PART
    'natural_economy_twenty_seed_test.gd' = 10; 'natural_archipelago_twenty_seed_test.gd' = 10
    'natural_startup_physics_test.gd' = 5; 'map_layout_startup_physics_test.gd' = 5; 'siege_map_startup_physics_test.gd' = 5
}
. (Join-Path $PSScriptRoot 'regression_gpu_lock.ps1')
if (-not ('BlockholdTesty.TestProcess' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'parallel_regression_native.cs') }

$projectRoot = Split-Path -Parent $PSScriptRoot
$ReportDir, $WorkDir = $ReportDir, $WorkDir | ForEach-Object { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($_) }
$enginePath = (Get-Command $Godot -ErrorAction Stop).Source
$snapshot = Join-Path $WorkDir 'projekt'
$runsRoot = Join-Path $WorkDir 'b'
$shaderCache = Join-Path $WorkDir 'shadery'
$evidenceDir = Join-Path $ReportDir 'bledy'
$interactive = -not [Console]::IsOutputRedirected
$runClock = [Diagnostics.Stopwatch]::StartNew()

# --- Selection -----------------------------------------------------------------------------------------------

# The lists stay in the scripts that own them; only their literal test names are read here.
function Get-SuiteList([string]$Script, [string]$Variable) {
    $tree = [Management.Automation.Language.Parser]::ParseFile((Join-Path $projectRoot $Script), [ref]$null, [ref]$null)
    $assignments = $tree.FindAll({ $args[0] -is [Management.Automation.Language.AssignmentStatementAst] }, $true) | Where-Object { $_.Left.Extent.Text -eq "`$$Variable" }
    $names = $assignments | ForEach-Object { $_.Right.FindAll({ $args[0] -is [Management.Automation.Language.StringConstantExpressionAst] }, $true).Value }
    return @($names | Where-Object { $_ -like '*_test.gd' })
}

# Suites that speed up game time need a whole processor core to keep pace with their wall-clock limits.
$acceleratedSuites = @{ 'group_planning_budget_physics_test.gd' = $true } # Real time, but with under 8 s to spare out of 90.
function Test-Accelerated([string]$Name) {
    if ($acceleratedSuites.ContainsKey($Name)) { return $acceleratedSuites[$Name] }
    $acceleratedSuites[$Name] = $false # Ends circular references.
    $path = Join-Path $PSScriptRoot $Name
    if (Test-Path -LiteralPath $path) {
        $source = [IO.File]::ReadAllText($path)
        $faster = @([regex]::Matches($source, 'Engine\.time_scale\s*=\s*([\d.]+)') | Where-Object { [double]$_.Groups[1].Value -gt 1 }).Count -gt 0
        $used = [regex]::Matches($source, 'res://tests/(\w+\.gd)') | ForEach-Object { $_.Groups[1].Value }
        $acceleratedSuites[$Name] = $faster -or @($used | Where-Object { Test-Accelerated $_ }).Count -gt 0
    }
    return $acceleratedSuites[$Name]
}

$gpuTests = Get-SuiteList 'tests/run_regression.ps1' 'gpuTests'
$allTests = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*_test.gd' | ForEach-Object Name | Sort-Object)
if (-not $Test -and $Group -eq 'fast') {
    $recommended = Get-Content -LiteralPath (Join-Path $projectRoot 'tools/testy_zalecane.txt') | ForEach-Object { $_.Trim() } | Where-Object { $_ -like '*_test.gd' }
    $Test = @(Get-SuiteList 'tools/run_fast_ci.ps1' 'selected') + @($recommended) | Sort-Object -Unique
}
$unknown = @($Test | Where-Object { $_ -notin $allTests })
if ($unknown) { throw "Unknown test suite: $($unknown -join ', ')" }
$selected = @(if ($Test) { $Test } else { $allTests })
if (-not $selected) { throw 'No matching test suites.' }

# Durations only order the queue and size the time limits; the file may lack new suites.
$knownSeconds = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'parallel_regression_seconds.json') -Raw | ConvertFrom-Json -AsHashtable
$jobsByTest = [ordered]@{}
foreach ($name in $selected) {
    $parts = $splitSuites[$name] ?? 1
    $known = $knownSeconds.ContainsKey($name)
    $expected = ($known ? $knownSeconds[$name] : 60) / $parts
    $jobsByTest[$name] = @(foreach ($part in 1..$parts) {
        [pscustomobject]@{
            test = $name; part = $(if ($parts -gt 1) { "$part/$parts" } else { '' }); gpu = $name -in $gpuTests
            accelerated = Test-Accelerated $name; expected = $expected; limit = $(if ($known) { [Math]::Clamp($expected * 5 + 300, 600, 3600) } else { 1800 }) # Only ends a suite that hangs.
            attempts = [Collections.Generic.List[object]]::new(); mode = 'parallel'; verdict = ''
        }
    })
}

# --- This computer -------------------------------------------------------------------------------------------

$processors = @(Get-CimInstance Win32_Processor)
$physicalCores = [Math]::Max(1, ($processors | Measure-Object NumberOfCores -Sum).Sum)
$logicalCores = [Environment]::ProcessorCount
$totalMemory = [BlockholdTesty.Machine]::TotalMemoryGB()
$reservedMemory = [Math]::Max(1.0, $totalMemory * 0.08)
$maxParallel = [Math]::Max(2, [Math]::Min(2 * $logicalCores, [Math]::Floor(($totalMemory - 4) / 0.4)))
$maxAccelerated = [Math]::Max(1, [Math]::Floor($physicalCores * 0.7))
$calmParallel = [Math]::Max(1, [Math]::Floor($physicalCores / 2))
$nvidiaSmi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
$gpuName = "$(if ($nvidiaSmi) { & $nvidiaSmi.Source -i 0 --query-gpu=name --format=csv,noheader } else { (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name })".Trim()
$gpuLog = Join-Path $WorkDir 'gpu.txt'
# gpuShare: percent of the card that one GPU suite needs; a cautious guess until enough of them have been seen.
$machine = @{ cpu = 0.0; memory = [BlockholdTesty.Machine]::FreeMemoryGB(); gpu = $null; vram = $null; gpuShare = 12.0; sampled = [Diagnostics.Stopwatch]::StartNew() }
$loadHistory = [Collections.Generic.List[object]]::new()
$null = [BlockholdTesty.Machine]::CpuLoad()

function Update-Machine {
    if ($machine.sampled.Elapsed.TotalSeconds -lt 1) { return }
    $machine.sampled.Restart()
    $machine.cpu = ($machine.cpu + [BlockholdTesty.Machine]::CpuLoad()) / 2 # Smooths out single spikes.
    $machine.memory = [BlockholdTesty.Machine]::FreeMemoryGB()
    $machine.gpu = $machine.vram = $null
    if ($gpuMonitor) {
        $values = "$(Get-Content -LiteralPath $gpuLog -Tail 1 -ErrorAction SilentlyContinue)" -split ',' | ForEach-Object { $_.Trim() }
        if ($values.Count -eq 3 -and -not ($values -match '\D')) { $machine.gpu = [int]$values[0]; $machine.vram = ([int]$values[2] - [int]$values[1]) / 1024 }
    }
    $windows = $settled = $drawing = 0
    foreach ($attempt in $running) {
        $attempt.load += $machine.cpu
        $attempt.samples++
        if ($attempt.job.gpu) {
            $ready = [Math]::Min(1, $attempt.clock.Elapsed.TotalSeconds / $attempt.loading)
            $windows++; $drawing += $ready; $settled += [Math]::Floor($ready)
        }
    }
    if ($null -ne $machine.gpu -and $settled -ge 3 -and 2 * $settled -ge $windows) { $machine.gpuShare = 0.9 * $machine.gpuShare + 0.1 * [Math]::Max(3, $machine.gpu / $drawing) }
    $script:peakRunning = [Math]::Max($peakRunning, $running.Count)
    $seconds = [int]$runClock.Elapsed.TotalSeconds
    if ($loadHistory.Count -eq 0 -or $seconds - $loadHistory[-1][0] -ge 10) {
        $loadHistory.Add(@($seconds, $running.Count, $windows, [int]$machine.cpu, $machine.gpu, [Math]::Round($machine.memory, 1), $(if ($null -ne $machine.vram) { [Math]::Round($machine.vram, 1) })))
    }
}

# --- Project snapshot ----------------------------------------------------------------------------------------

function Update-Snapshot {
    $skipped = @(Get-ChildItem -LiteralPath $projectRoot -Directory -Force | Where-Object { $_.Name -like '.*' -or $_.Name -in 'output', 'docs', 'tmp' } | ForEach-Object FullName)
    # The snapshot keeps its own .godot, so the next import only processes what changed.
    robocopy $projectRoot $snapshot /MIR /XJ /XD $skipped "$snapshot\.godot" /MT:16 /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Nie udało się skopiować projektu do $snapshot (robocopy $LASTEXITCODE)." }
}

function Invoke-Import {
    $log = Join-Path $WorkDir 'import.log'
    $userProfile = Join-Path $WorkDir 'import-profil'
    foreach ($attempt in 1..4) {
        if ($attempt -eq 3) { Remove-Item -LiteralPath "$snapshot\.godot" -Recurse -Force } # The kept cache may be damaged.
        $null = [IO.Directory]::CreateDirectory($userProfile)
        $process = [BlockholdTesty.TestProcess]::Start("`"$enginePath`" --headless --editor --path `"$snapshot`" --import", $snapshot,
            @{ APPDATA = $userProfile; LOCALAPPDATA = $userProfile }, $null, $log, $processJob, $false)
        try {
            if (-not $process.Wait(300000)) { $process.Kill() }
            if ($process.ExitCode -eq 0 -and -not (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compile Error' -Quiet)) { return }
        } finally { $process.Dispose() }
    }
    throw "Import projektu w Godocie nie przeszedł.`n$((Get-Content -LiteralPath $log -Tail 60) -join "`n")"
}

# The same set of files as in run_regression.ps1.
function Get-SourceHashes {
    $folders = 'scripts', 'scenes', 'data', 'tests', 'audio' | ForEach-Object { Join-Path $snapshot $_ } | Where-Object { Test-Path -LiteralPath $_ -PathType Container }
    $files = @(Get-ChildItem -LiteralPath $folders -File -Recurse | Where-Object { $_.Extension -in '.gd', '.tscn', '.json', '.ps1', '.wav', '.gdshader', '.gdshaderinc' } | ForEach-Object FullName)
    $files = @($files + (Join-Path $snapshot 'project.godot') | Sort-Object)
    $hashes = [BlockholdTesty.FileTree]::Sha256($files)
    $result = [ordered]@{}
    for ($i = 0; $i -lt $files.Count; $i++) { $result[$files[$i].Substring($snapshot.Length + 1).Replace('\', '/')] = $hashes[$i] }
    return $result
}

# --- Attempts ------------------------------------------------------------------------------------------------

$running = [Collections.Generic.List[object]]::new()
$queues = @{
    cpu = [Collections.Generic.List[object]]::new()     # Longest first.
    gpu = [Collections.Generic.List[object]]::new()     # Longest first, each window on its own hidden desktop.
    visible = [Collections.Generic.List[object]]::new() # GPU suites that failed hidden: one at a time on the user's desktop.
    calm = [Collections.Generic.List[object]]::new()    # Other repeats. Both wait until the processor has quietened down.
}
$attemptCount = 0
$peakRunning = 0

function Add-Job($Job, [bool]$First) {
    $queue = $queues[$(if ($Job.mode -in 'visible', 'calm') { $Job.mode } elseif ($Job.gpu) { 'gpu' } else { 'cpu' })]
    if ($First) { $queue.Insert(0, $Job) } else { $queue.Add($Job) }
}

# A shader missing from the cache is only compiled again, so a file locked by a virus scanner does not matter.
function Copy-Shaders([string]$From, [string]$To) {
    try { [BlockholdTesty.FileTree]::CopyNewer($From, $To) } catch [IO.IOException], [UnauthorizedAccessException] { }
}

# Links are deleted before the folder, so deleting it can never reach the snapshot.
function Remove-RunFolder([string]$Folder) {
    try {
        if ([IO.Directory]::Exists("$Folder\p")) {
            foreach ($link in [IO.DirectoryInfo]::new("$Folder\p").GetDirectories()) { if ($link.LinkTarget) { $link.Delete() } }
        }
        [IO.Directory]::Delete($Folder, $true)
    } catch [IO.IOException], [UnauthorizedAccessException] { } # A scanner can still hold a file; the next run tidies up.
}

function Start-Attempt($Job) {
    $script:attemptCount++
    $folder = Join-Path $runsRoot $attemptCount.ToString('d4')
    $project = "$folder\p"
    $userProfile = "$folder\a"
    $desktop = $null
    if ($Job.gpu -and $Job.mode -ne 'visible') {
        try { $desktop = [BlockholdTesty.HiddenDesktop]::new("blockhold-$PID-$attemptCount") }
        catch { $Job.mode = 'visible'; Add-Job $Job $false; return }
    }
    try {
        foreach ($path in "$project\output", "$project\.godot", $userProfile, "$folder\t") { $null = [IO.Directory]::CreateDirectory($path) }
        foreach ($item in $snapshotFolders) { $null = New-Item -ItemType Junction -Path "$project\$item" -Target "$snapshot\$item" }
        foreach ($item in $snapshotFiles) { [IO.File]::Copy("$snapshot\$item", "$project\$item") }
        [BlockholdTesty.FileTree]::CopyNewer("$snapshot\.godot\imported", "$project\.godot\imported")
        if ($Job.gpu) { Copy-Shaders $shaderCache "$userProfile\$shaderFolder" }
        $environment = @{ APPDATA = $userProfile; LOCALAPPDATA = $userProfile; TEMP = "$folder\t"; TMP = "$folder\t" }
        if ($Job.part) { $environment.BLOCKHOLD_SEED_PART = $Job.part }
        # The game runs at most three physics steps per frame, so accelerated suites reach full speed at 80 frames per second.
        # Anything above that, as on a 144 Hz screen, would only take the graphics card away from the other windows.
        $display = if (-not $Job.gpu) { '--headless' } elseif ($desktop) { "--max-fps $(if ($Job.accelerated) { 80 } else { 60 })" }
        $command = "`"$enginePath`" $display --audio-driver Dummy --path `"$project`" --log-file `"$folder\engine.log`" --script res://tests/$($Job.test)"
        $lowPriority = -not $Job.accelerated -and -not $Job.gpu -and $Job.mode -eq 'parallel'
        $process = [BlockholdTesty.TestProcess]::Start($command, $project, $environment, $desktop.Name, "$folder\test.log", $processJob, $lowPriority)
    } catch {
        if ($desktop) { $desktop.Dispose() }
        Remove-RunFolder $folder
        throw
    }
    $running.Add([pscustomobject]@{
        job = $Job; mode = $Job.mode; folder = $folder; process = $process; desktop = $desktop
        clock = [Diagnostics.Stopwatch]::StartNew(); started = $runClock.Elapsed.TotalSeconds; load = 0.0; samples = 0
        loading = [Math]::Clamp($Job.expected / 3, 5, 15) # Seconds until the window draws its world and the card shows its full load.
    })
}

function Get-Label($Job) { return "$($Job.test -replace '_test\.gd$')$(if ($Job.part) { "-cz$($Job.part.Split('/')[0])" })" }

# Logs of failed attempts are kept at once, so they survive when the window is closed.
function Save-Evidence($Attempt, [string]$Log, [bool]$Pictures) {
    $label = Get-Label $Attempt.job
    $null = [IO.Directory]::CreateDirectory($evidenceDir)
    if ($script:savedLogs++ -lt 80) {
        if ($Log.Length -gt 200000) { $Log = "$($Log.Substring(0, 40000))`n[... pominięto $($Log.Length - 200000) znaków ...]`n$($Log.Substring($Log.Length - 160000))" }
        [IO.File]::WriteAllText("$evidenceDir\$label-proba$($Attempt.job.attempts.Count).log", (Hide-LocalPath $Log))
    }
    if ($Pictures) {
        $newest = Get-ChildItem -LiteralPath "$($Attempt.folder)\p\output" -Filter '*.png' -Recurse | Where-Object Length -lt 3MB | Sort-Object LastWriteTime -Descending | Select-Object -First 3
        foreach ($picture in $newest) { if ($script:savedPictures++ -lt 15) { [IO.File]::Copy($picture.FullName, "$evidenceDir\$label-$($picture.Name)", $true) } }
    }
}

function Complete-Attempt($Attempt, [string]$Ending) {
    $job = $Attempt.job
    if ($Ending -ne 'exit') { $Attempt.process.Kill() }
    $null = $running.Remove($Attempt)
    $exitCode = $Attempt.process.ExitCode
    $log = $Attempt.process.ReadLog()
    $lines = @($log -split "`r?`n")
    $summary = @($lines -match '^(PASS|FAIL):')
    $failures = @($summary -match '^FAIL:')
    # Data parser messages are expected in some settings suites; only GDScript diagnostics count.
    $scriptErrors = @($lines -match 'SCRIPT ERROR|^\s*(Parse|Compile) Error:')
    $passed = $Ending -eq 'exit' -and $exitCode -eq 0 -and $scriptErrors.Count -eq 0 -and $failures.Count -eq 0 -and $summary.Count -gt 0
    $reason = if ($passed) { '' } elseif ($Ending -eq 'timeout') { "limit czasu $([int]$job.limit) s" } elseif ($scriptErrors) { $scriptErrors[0].Trim() } `
        elseif ($failures) { $failures[0] } elseif ($exitCode -ne 0) { "kod wyjścia $exitCode" } else { 'brak wiersza PASS' }
    $load = if ($Attempt.samples) { $Attempt.load / $Attempt.samples } else { $machine.cpu }
    $job.attempts.Add([pscustomobject][ordered]@{
        part = $job.part; mode = $Attempt.mode; passed = $passed; reason = $reason; exit_code = $exitCode; timed_out = $Ending -eq 'timeout'
        terminated_on_script_error = $Ending -eq 'script-error'; started_at = [Math]::Round($Attempt.started, 1); seconds = [Math]::Round($Attempt.clock.Elapsed.TotalSeconds, 2)
        cpu_seconds = [Math]::Round($Attempt.process.CpuSeconds, 1); peak_memory_mb = [int]$Attempt.process.PeakMemoryMB; average_cpu_load = [int]$load
        summary = $summary; script_errors = $scriptErrors
    })
    $Attempt.process.Dispose()
    if ($Attempt.desktop) { $Attempt.desktop.Dispose() }
    if ($job.gpu) {
        if ($Ending -eq 'exit') { Copy-Shaders "$($Attempt.folder)\a\$shaderFolder" $shaderCache }
        $script:shadersReady = $true
    }

    $label = Get-Label $job
    if ($passed) {
        $job.verdict = 'PASS'
        if ($job.attempts.Count -gt 1) { Write-Line "  przeszedł za $($job.attempts.Count). razem: $label" 'DarkGreen' }
    } elseif ($job.attempts.Count -ge 3 -or ($load -le $calmLoad -and $Attempt.mode -eq $(if ($job.gpu) { 'visible' } else { 'calm' }))) {
        $job.verdict = 'FAIL'
        Write-Line "  NIE PRZESZEDŁ: $label ($reason)" 'Red'
    } else {
        # A busy computer or a hidden window may be at fault, so nothing is reported as failed after one attempt.
        # The user's desktop takes one window at a time, so when many wait for it, the next ones first try again hidden.
        $waiting = ($queues.visible | Measure-Object expected -Sum).Sum
        $job.mode = if ($job.gpu -and 'visible' -notin $job.attempts.mode -and ($job.attempts.Count -eq 2 -or $waiting -lt 180)) { 'visible' } else { 'calm' }
        Add-Job $job $false
        Write-Line "  do powtórki: $label ($reason)" 'DarkYellow'
    }
    if (-not $passed) { try { Save-Evidence $Attempt $log ($job.gpu -and $job.verdict) } catch { Write-Line "  nie zapisano logu: $_" 'DarkYellow' } }
    Remove-RunFolder $Attempt.folder
}

# --- Scheduling ----------------------------------------------------------------------------------------------

# The first job that fits. Accelerated suites leave some processor cores to the others.
function Find-Job($Queue, [bool]$AllowAccelerated) {
    foreach ($job in $Queue) { if ($AllowAccelerated -or -not $job.accelerated) { return $job } }
}

function Select-Job {
    $starting = $gpuRunning = $gpuStarting = $acceleratedRunning = $visibleRunning = 0
    foreach ($attempt in $running) {
        $age = $attempt.clock.Elapsed.TotalSeconds
        if ($age -lt $cpuStartSeconds) { $starting++ }
        if ($attempt.job.accelerated) { $acceleratedRunning++ }
        if ($attempt.job.gpu) {
            $gpuRunning++
            if ($age -lt $attempt.loading) { $gpuStarting++ }
            if (-not $attempt.desktop) { $visibleRunning++ }
        }
    }
    # What has just started is not in the measurements yet, so it counts as one busy processor or an average window.
    $load = $machine.cpu + $starting * 100 / $logicalCores
    $idle = $running.Count -eq 0 # Something always runs, even when other programs keep this computer busy.
    if (-not $idle -and ($running.Count -ge $maxParallel -or $load -ge $cpuLimit -or $machine.memory - $starting * 0.5 -lt $reservedMemory)) { return }

    # A new window loads its world before it draws, so the number of windows counts as well as the measured load.
    # Without NVIDIA readings every window counts as a quarter of the card.
    $gpuLoad = if ($null -ne $machine.gpu) { [Math]::Max($machine.gpu, $gpuRunning * $machine.gpuShare) } else { 25 * $gpuRunning }
    $gpuFree = $gpuRunning -eq 0 -or ($shadersReady -and $gpuRunning -lt 20 -and ($null -eq $machine.vram -or $machine.vram - $gpuStarting * 0.6 -gt 1.5) `
        -and $gpuLoad -lt $gpuLimit - $(if ($visibleRunning) { 12 })) # The window on the user's desktop decides about a verdict, so it gets some reserve.
    if ($gpuFree -and $queues.visible.Count -and -not $visibleRunning -and ($idle -or $load -lt $calmLoad)) { $job = $queues.visible[0]; $queues.visible.RemoveAt(0); return $job }

    $allowAccelerated = $acceleratedRunning -lt $maxAccelerated -or $load -lt $calmLoad
    $gpuJob = if ($gpuFree) { Find-Job $queues.gpu $allowAccelerated }
    # The windows usually take longer altogether, so while some still wait, suites without one leave them more processor time.
    $cpuOnlyLimit = if ($queues.gpu.Count) { $cpuLimit - 14 } else { $cpuLimit }
    $job = if ($idle -or $load -lt $cpuOnlyLimit) { Find-Job $queues.cpu $allowAccelerated }
    # The graphics card is usually the bottleneck, so its suites go first. Only a longer accelerated suite may take their slot.
    if ($gpuJob -and -not ($job.accelerated -and $job.expected -gt $gpuJob.expected)) { $job = $gpuJob }
    if ($job) {
        if ($job.gpu) { $null = $queues.gpu.Remove($job) } else { $null = $queues.cpu.Remove($job) }
        return $job
    }

    if ($queues.calm.Count -and ($idle -or $load -lt $calmLoad - 10)) {
        # These wait until no first attempts of their kind are left.
        $gpuDone = $queues.gpu.Count -eq 0 -and ($gpuRunning -eq 0 -or $gpuLoad -lt $calmLoad)
        $cpuDone = $queues.cpu.Count -eq 0 -and $running.Count - $gpuRunning -lt $calmParallel
        $job = $queues.calm | Where-Object { if ($_.gpu) { $gpuDone } else { $cpuDone } } | Sort-Object expected -Descending | Select-Object -First 1
        if ($job) { $null = $queues.calm.Remove($job); return $job }
    }
}

# --- Progress and reports ------------------------------------------------------------------------------------

function Write-Line([string]$Text, [string]$Color = 'Gray') {
    if ($interactive) { [Console]::Write("`r$(' ' * ([Console]::WindowWidth - 1))`r") }
    Write-Host $Text -ForegroundColor $Color
}

function Show-Status {
    if ($statusClock.Elapsed.TotalSeconds -lt $(if ($interactive) { 1 } else { 30 })) { return }
    $statusClock.Restart()
    $left = $longest = $done = 0.0
    foreach ($job in $queues.Values | ForEach-Object { $_ }) { $left += $job.expected; $longest = [Math]::Max($longest, $job.expected) }
    foreach ($attempt in $running) {
        $rest = [Math]::Max(3, $attempt.job.expected - $attempt.clock.Elapsed.TotalSeconds)
        $left += $rest; $longest = [Math]::Max($longest, $rest); $done += $attempt.job.expected - $rest
    }
    $finished = 0
    foreach ($parts in $jobsByTest.Values) {
        $open = 0
        foreach ($job in $parts) { if ($job.verdict) { $done += $job.expected } else { $open++ } }
        if (-not $open) { $finished++ }
    }
    $elapsed = $loopClock.Elapsed.TotalSeconds
    $speed = if ($elapsed -gt 90) { [Math]::Max(1, $done / $elapsed) } else { $physicalCores } # Suite seconds per real second.
    $minutes = [Math]::Max(1, [Math]::Ceiling([Math]::Max($longest, $left / $speed) / 60))
    $gpuRunning = @($running | Where-Object { $_.job.gpu }).Count
    $repeats = $queues.visible.Count + $queues.calm.Count
    $text = "{0,3:n0}:{1:d2}  gotowe {2}/{3}  trwa {4} (grafika {5})  procesor {6:n0}%  karta {7}  wolna pamięć {8:n0} GB{9}  zostało ok. {10} min" -f [Math]::Floor($runClock.Elapsed.TotalMinutes), $runClock.Elapsed.Seconds,
        $finished, $selected.Count, $running.Count, $gpuRunning, $machine.cpu, $(if ($null -ne $machine.gpu) { "$($machine.gpu)%" } else { '?' }), $machine.memory, $(if ($repeats) { "  powtórki $repeats" }), $minutes
    if ($interactive) {
        $width = [Console]::WindowWidth - 1
        [Console]::Write("`r" + $(if ($text.Length -gt $width) { $text.Substring(0, $width) } else { $text.PadRight($width) }))
        [Console]::Title = "$finished/$($selected.Count) - Blockhold testy"
    } else { Write-Host $text }
}

# The repository is public: reports must not show the user name or where the project is kept.
function Hide-LocalPath([string]$Text) {
    $Text = $Text.Replace("`r`n", "`n")
    foreach ($pair in @($projectRoot, '.'), @($env:USERPROFILE, '%USERPROFILE%')) {
        foreach ($form in $pair[0].Replace('\', '\\'), $pair[0], $pair[0].Replace('\', '/')) { $Text = $Text.Replace($form, $pair[1], [StringComparison]::OrdinalIgnoreCase) }
    }
    return $Text
}

function Save-Text([string]$Name, [string]$Text) {
    $path = Join-Path $ReportDir $Name
    [IO.File]::WriteAllText("$path.tmp", (Hide-LocalPath $Text))
    [IO.File]::Move("$path.tmp", $path, $true)
}

# One row per finished suite. The parts of a split suite are joined: all of them have to pass.
function Get-Results {
    foreach ($name in $selected) {
        $parts = $jobsByTest[$name]
        if (@($parts | Where-Object { -not $_.verdict })) { continue }
        $last = @($parts | ForEach-Object { $_.attempts[-1] })
        $failed = @($last | Where-Object { -not $_.passed })
        [pscustomobject][ordered]@{
            test = $name; passed = $failed.Count -eq 0; exit_code = $(if ($failed) { $failed[0].exit_code } else { 0 })
            timed_out = @($failed | Where-Object timed_out).Count -gt 0; terminated_on_script_error = @($failed | Where-Object terminated_on_script_error).Count -gt 0
            seconds = [Math]::Round(($last | Measure-Object seconds -Sum).Sum, 2); renderer = $(if ($parts[0].gpu) { 'gpu' } else { 'headless' })
            summary = @($last | ForEach-Object { $_.summary }); script_errors = @($last | ForEach-Object { $_.script_errors }); test_sha256 = $sourceHashes["tests/$name"]
            attempts = @($parts | ForEach-Object { $_.attempts } | Select-Object * -ExcludeProperty summary, script_errors)
        }
    }
}

function Write-Report([bool]$Final) {
    $results = @(Get-Results)
    $failed = @($results | Where-Object { -not $_.passed })
    $repeated = @($results | Where-Object { $_.passed -and @($_.attempts | Where-Object { -not $_.passed }).Count })
    $unfinished = @($selected | Where-Object { $_ -notin $results.test })
    $complete = $Final -and -not $problem -and -not $unfinished
    $seconds = [int]$runClock.Elapsed.TotalSeconds
    $suiteSeconds = [int]($results | Measure-Object seconds -Sum).Sum
    $computer = "$($processors[0].Name.Trim()), $physicalCores rdzeni / $logicalCores wątków, $([Math]::Round($totalMemory)) GB RAM, $gpuName, $([Environment]::OSVersion.VersionString)"
    $load = @($loadHistory | Select-Object -Skip $([int]($loadHistory.Count -gt 2)))
    $average = { param($Column) [int](@($load | ForEach-Object { $_[$Column] } | Where-Object { $null -ne $_ }) | Measure-Object -Average).Average }
    $report = [ordered]@{
        run_id = $runId; source_commit = $revision; working_changes = $workingChanges; engine_version = $version; computer = $computer
        group = $(if ($requested) { 'selected' } else { $Group }); selected = $selected.Count; completed = $results.Count; passed = $results.Count - $failed.Count; failed = $failed.Count
        run_passed = $(if ($complete) { $failed.Count -eq 0 -and -not $sourceChanged } else { $null }); problem = $problem; not_finished = $unfinished
        user_data_isolation = 'Separate project view, output folder and APPDATA/LOCALAPPDATA per attempt'
        source_changed = $(if ($Final) { [bool]$sourceChanged } else { $null }); source_changed_files = $sourceChanged; gpu_share = [Math]::Round($machine.gpuShare, 1)
        wall_seconds = $seconds; suite_seconds = $suiteSeconds; most_at_once = $peakRunning
        limits = [ordered]@{ cpu = $cpuLimit; gpu = $gpuLimit; parallel = $maxParallel; accelerated = $maxAccelerated; calm = $calmParallel; reserved_memory_gb = [Math]::Round($reservedMemory, 1) }
        load_columns = @('seconds', 'running', 'gpu_running', 'cpu', 'gpu', 'free_memory_gb', 'free_vram_gb'); load = $loadHistory
        results = $results; source_sha256 = $sourceHashes
    }
    $lines = @(
        'Blockhold - wyniki testów'
        "Zestaw: $(if ($requested) { 'wybrane testy' } elseif ($Group -eq 'fast') { 'szybki' } else { 'wszystkie testy' })"
        "Commit: $revision$(if ($workingChanges) { ' i niezapisane zmiany' })"
        "Silnik: $version"
        "Komputer: $computer"
        "Wynik: $($report.passed) z $($selected.Count) zaliczonych, $($failed.Count) niezaliczonych$(if ($unfinished) { ", $($unfinished.Count) nieukończonych" })"
        "Czas: $([Math]::Floor($seconds / 60)) min $($seconds % 60) s (te same testy po kolei: ok. $([Math]::Round($suiteSeconds / 60)) min)"
        "Obciążenie: procesor średnio $(& $average 3)%, karta średnio $(& $average 4)%, najwięcej testów naraz: $peakRunning"
        if ($problem) { ''; 'PRZERWANE:'; $problem }
        if ($sourceChanged) { ''; "Testy zmieniły pliki projektu: $($sourceChanged -join ', ')" }
        if ($failed) { ''; 'NIEZALICZONE (logi w folderze bledy)'; foreach ($row in $failed) { "- $($row.test): $(@($row.attempts | Where-Object { -not $_.passed })[-1].reason)" } }
        if ($repeated) { ''; 'ZALICZONE DOPIERO PRZY POWTÓRCE'; foreach ($row in $repeated) { $first = @($row.attempts | Where-Object { -not $_.passed })[0]; "- $($row.test): $($first.reason) (obciążenie procesora $($first.average_cpu_load)%)" } }
        if ($unfinished) { ''; 'NIEUKOŃCZONE'; $unfinished | ForEach-Object { "- $_" } }
    )
    Save-Text 'podsumowanie.txt' (($lines -join "`n") + "`n")
    Save-Text 'raport.json' ($report | ConvertTo-Json -Depth 8)
    if (-not $Final) { return }
    Write-Line ''
    foreach ($line in $lines | Select-Object -Skip 5) { Write-Host $line -ForegroundColor $(if ($line -like 'Wynik:*') { $report.run_passed ? 'Green' : 'Red' } else { 'Gray' }) }
    $script:runPassed = $report.run_passed -eq $true
}

# --- Run -----------------------------------------------------------------------------------------------------

$requested = $PSBoundParameters.ContainsKey('Test')
$runId = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$version = (& $enginePath --version | Out-String).Trim()
$revision = "$(git -C $projectRoot rev-parse HEAD)"
$workingChanges = @(git -C $projectRoot status --short)
$sourceHashes = [ordered]@{}
$sourceChanged = @()
$savedLogs = $savedPictures = $startFailures = 0
$problem = ''
$runPassed = $false
$processJob = $gpuMonitor = $null
$statusClock = [Diagnostics.Stopwatch]::StartNew()
$reportClock = [Diagnostics.Stopwatch]::StartNew()
$loopClock = [Diagnostics.Stopwatch]::new()
# Shared with run_regression.ps1, so its GPU suites and this run never use the desktop at the same time.
try { $desktopLock = Enter-RegressionGpuDesktopLock -Required $true -TimeoutSeconds 1 }
catch { Write-Host 'Testy już trwają w innym oknie. Poczekaj, aż się skończą.' -ForegroundColor Red; exit 3 }
try {
    if (-not (Test-Path -LiteralPath $WorkDir)) {
        # Files made by a run started as administrator must not lock out later normal runs of the same user.
        $null = [IO.Directory]::CreateDirectory($WorkDir)
        icacls $WorkDir /grant "*$([Security.Principal.WindowsIdentity]::GetCurrent().User):(OI)(CI)F" | Out-Null
    }
    foreach ($path in $runsRoot, $shaderCache, $ReportDir) { $null = [IO.Directory]::CreateDirectory($path) }
    [BlockholdTesty.Machine]::KeepAwake($true)
    [BlockholdTesty.Machine]::DisableCrashDialogs()
    [BlockholdTesty.Machine]::DisableConsoleSelection()
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'AboveNormal' # The scheduler has to react even at full load.
    $processJob = [BlockholdTesty.KillOnCloseJob]::new()
    Get-ChildItem -LiteralPath $runsRoot -Directory | ForEach-Object { Remove-RunFolder $_.FullName }

    Write-Host "Kopiuję projekt do $snapshot i importuję go w Godocie..."
    Update-Snapshot
    Invoke-Import
    $sourceHashes = Get-SourceHashes
    $snapshotFolders = @(Get-ChildItem -LiteralPath $snapshot -Directory | Where-Object Name -notlike '.*' | ForEach-Object Name)
    $snapshotFiles = @(Get-ChildItem -LiteralPath $snapshot -File | ForEach-Object Name) + @(Get-ChildItem -LiteralPath "$snapshot\.godot" -File | ForEach-Object { ".godot\$($_.Name)" })
    $projectName = [regex]::Match([IO.File]::ReadAllText("$snapshot\project.godot"), '(?m)^config/name="(.+)"').Groups[1].Value
    $shaderFolder = "Godot\app_userdata\$projectName\shader_cache"
    $shadersReady = @(Get-ChildItem -LiteralPath $shaderCache -File -Recurse | Select-Object -First 1).Count -gt 0
    if ($nvidiaSmi) {
        $gpuMonitor = [BlockholdTesty.TestProcess]::Start("`"$($nvidiaSmi.Source)`" -i 0 --query-gpu=utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits -lms 1000",
            $WorkDir, @{}, $null, $gpuLog, $processJob, $false)
    }

    foreach ($job in $jobsByTest.Values | ForEach-Object { $_ } | Sort-Object expected -Descending) { Add-Job $job $false }
    if (-not $shadersReady -and $queues.gpu.Count) {
        # One suite alone fills the empty shader cache, otherwise every window would compile the same shaders.
        $job = $queues.gpu | Sort-Object { [Math]::Abs($_.expected - 12) } | Select-Object -First 1
        $null = $queues.gpu.Remove($job)
        Add-Job $job $true
    }
    Write-Host "Testów: $($selected.Count). Najwięcej naraz: $maxParallel. Klawisz Q kończy wcześniej i zachowuje wyniki.`n"
    $loopClock.Start()
    while ($running.Count + $queues.cpu.Count + $queues.gpu.Count + $queues.visible.Count + $queues.calm.Count) {
        Update-Machine
        foreach ($attempt in $running.ToArray()) {
            if ($attempt.process.HasExited) { Complete-Attempt $attempt 'exit' }
            elseif ($attempt.process.ReportsScriptError()) { Complete-Attempt $attempt 'script-error' }
            elseif ($attempt.clock.Elapsed.TotalSeconds -ge $attempt.job.limit) { Complete-Attempt $attempt 'timeout' }
        }
        Show-Status
        if ($reportClock.Elapsed.TotalSeconds -ge 15) {
            $reportClock.Restart()
            try { Write-Report $false } catch [IO.IOException], [UnauthorizedAccessException] { } # Someone is reading the last one.
        }
        if (-not [Console]::IsInputRedirected -and [Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Q') { $problem = 'Zatrzymane klawiszem Q.'; break }
        # One start per pass, so that the readings above stay current while many suites are starting.
        if ($job = Select-Job) {
            try { Start-Attempt $job; $startFailures = 0; continue }
            catch {
                Add-Job $job $true
                # A single failure can be a file locked for a moment. Several in a row mean that memory or another Windows resource ran out.
                if (++$startFailures -ge 5) {
                    if (-not $running.Count) { throw }
                    $maxParallel = [Math]::Max($calmParallel, $running.Count)
                    $startFailures = 0
                    Write-Line "  od teraz najwyżej $maxParallel testów naraz: $_" 'DarkYellow'
                }
            }
        }
        Start-Sleep -Milliseconds 100
    }
} catch {
    $problem = "$_`n$($_.ScriptStackTrace)"
} finally {
    if ($processJob) { $processJob.Dispose() } # Ends whatever still runs.
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'Normal'
    [BlockholdTesty.Machine]::KeepAwake($false)
    [BlockholdTesty.Machine]::RestoreConsole()
    Exit-RegressionGpuDesktopLock -State $desktopLock
}
if ($sourceHashes.Count) {
    $endingHashes = Get-SourceHashes
    $sourceChanged = @(@($sourceHashes.Keys) + @($endingHashes.Keys) | Sort-Object -Unique | Where-Object { $sourceHashes[$_] -ne $endingHashes[$_] })
}
for ($try = 1; ; $try++) {
    try { Write-Report $true; break }
    catch [IO.IOException], [UnauthorizedAccessException] { if ($try -eq 20) { throw }; Start-Sleep -Milliseconds 500 } # Someone is reading the last one.
}
Start-Sleep -Milliseconds 300
Get-ChildItem -LiteralPath $runsRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object { Remove-RunFolder $_.FullName }
exit $(if ($runPassed) { 0 } elseif ($problem) { 2 } else { 1 })
