# All native input suites share one desktop, even across isolated project roots.
function Enter-RegressionGpuDesktopLock {
    param([bool]$Required, [int]$TimeoutSeconds)
    if ($TimeoutSeconds -le 0) { throw 'GpuLockTimeoutSeconds must be positive.' }
    $state = @{ required = $Required; name = 'Blockhold.Regression.DesktopGpu.v1'; acquired = $false; wait_seconds = 0.0; handle = $null; acquired_at_utc = $null }
    if (-not $Required) { return $state }
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { $state.name = 'Local\' + $state.name }
    $state.handle = [Threading.Mutex]::new($false, $state.name)
    $timer = [Diagnostics.Stopwatch]::StartNew()
    try {
        try { $state.acquired = $state.handle.WaitOne(0) }
        catch [Threading.AbandonedMutexException] { $state.acquired = $true }
        if (-not $state.acquired) {
            Write-Host 'Waiting for the shared GPU regression desktop lock...'
            try { $state.acquired = $state.handle.WaitOne([TimeSpan]::FromSeconds($TimeoutSeconds)) }
            catch [Threading.AbandonedMutexException] { $state.acquired = $true }
        }
        if (-not $state.acquired) { throw "GPU regression desktop is busy; lock timeout after $TimeoutSeconds seconds. No Godot suite started." }
        $state.acquired_at_utc = [DateTime]::UtcNow.ToString('o')
        return $state
    } catch {
        $state.handle.Dispose()
        throw
    } finally {
        $timer.Stop()
        $state.wait_seconds = [Math]::Round($timer.Elapsed.TotalSeconds, 3)
    }
}
function Exit-RegressionGpuDesktopLock {
    param([hashtable]$State)
    if ($null -eq $State -or $null -eq $State.handle) { return }
    try { if ($State.acquired) { $State.handle.ReleaseMutex(); $State.acquired = $false } }
    finally { $State.handle.Dispose(); $State.handle = $null }
}
