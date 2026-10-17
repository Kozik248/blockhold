# Preserve mutable game PNG evidence without changing root outputs.
function Get-RegressionPngState {
    param([string]$OutputDir)
    $state = @{}
    if (Test-Path -LiteralPath $OutputDir) {
        foreach ($file in Get-ChildItem -LiteralPath $OutputDir -File -Filter '*.png') {
            $state[$file.Name] = @{ ticks = $file.LastWriteTimeUtc.Ticks; bytes = $file.Length }
        }
    }
    return $state
}
function Initialize-RegressionPngSnapshot {
    param([string]$OutputDir, [string]$SnapshotDir)
    New-Item -ItemType Directory -Path $SnapshotDir -Force | Out-Null
    $files = @()
    if (Test-Path -LiteralPath $OutputDir) {
        foreach ($file in Get-ChildItem -LiteralPath $OutputDir -File -Filter '*.png' | Sort-Object Name) {
            $saved = Join-Path $SnapshotDir $file.Name
            Copy-Item -LiteralPath $file.FullName -Destination $saved
            $files += [ordered]@{ name = $file.Name; bytes = (Get-Item -LiteralPath $saved).Length; sha256 = (Get-FileHash -LiteralPath $saved -Algorithm SHA256).Hash; snapshot = $saved }
        }
    }
    $manifest = Join-Path $SnapshotDir 'manifest.json'
    [ordered]@{ version = 1; captured_at_utc = (Get-Date).ToUniversalTime().ToString('o'); files = $files } |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifest -Encoding UTF8
    return $manifest
}
function Save-RegressionPngChanges {
    param([string]$OutputDir, [string]$ProfileDir, [hashtable]$Before)
    $changed = @(); $removed = @(); $captureErrors = @()
    $after = Get-RegressionPngState -OutputDir $OutputDir
    foreach ($name in $after.Keys | Sort-Object) {
        if ($Before.ContainsKey($name) -and $Before[$name].ticks -eq $after[$name].ticks -and $Before[$name].bytes -eq $after[$name].bytes) { continue }
        try {
            $destination = Join-Path $ProfileDir 'artifacts'
            New-Item -ItemType Directory -Path $destination -Force | Out-Null
            $source = Join-Path $OutputDir $name
            $saved = Join-Path $destination $name
            Copy-Item -LiteralPath $source -Destination $saved
            $digest = (Get-FileHash -LiteralPath $saved -Algorithm SHA256 -ErrorAction Stop).Hash
            if ($digest -ne (Get-FileHash -LiteralPath $source -Algorithm SHA256 -ErrorAction Stop).Hash) { throw 'PNG changed during snapshot copy.' }
            $changed += [ordered]@{ name = $name; bytes = (Get-Item -LiteralPath $saved).Length; sha256 = $digest; snapshot = $saved }
        } catch { $captureErrors += ('{0}: {1}' -f $name, $_.Exception.Message) }
    }
    foreach ($name in $Before.Keys | Sort-Object) { if (-not $after.ContainsKey($name)) { $removed += $name } }
    return [ordered]@{ complete = $captureErrors.Count -eq 0; changed = $changed; removed = $removed; errors = $captureErrors }
}
