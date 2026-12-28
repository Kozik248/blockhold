# Uruchamiane przez TESTY.cmd: pobiera zmiany z main, uruchamia testy i odsyla wyniki na main.
# Krok 1 dziala w Windows PowerShell 5.1. Krok 2 (-Run) wymaga PowerShell 7, tak jak run_regression.ps1.
param([switch]$Run, [string]$Godot, [string]$Choice = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

function Stop-WithMessage([string]$Text) { Write-Host "`n$Text" -ForegroundColor Red; exit 1 }

if (-not $Run) {
    function Get-Tool([string]$Name, [string]$Url, [string]$Sha256, [string]$Exe) {
        $cache = Join-Path $env:LOCALAPPDATA 'BlockholdTesty'
        $dir = Join-Path $cache $Name
        $path = Join-Path $dir $Exe
        if (Test-Path -LiteralPath $path) { return $path }
        Write-Host "Pobieram $Name (tylko za pierwszym razem)..."
        New-Item -ItemType Directory -Path $cache -Force | Out-Null
        $zip = "$dir.zip"
        curl.exe -L --fail --retry 3 --progress-bar -o $zip $Url
        if ($LASTEXITCODE -ne 0) { Stop-WithMessage "Nie udało się pobrać $Name. Sprawdź internet i spróbuj ponownie." }
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $Sha256) {
            Remove-Item -LiteralPath $zip
            Stop-WithMessage "Pobrany plik $Name ma złą sumę kontrolną. Usunąłem go, spróbuj ponownie."
        }
        # Rozpakowanie obok i zmiana nazwy: przerwana próba nie zostawi niepełnego narzędzia.
        $partial = "$dir.tmp"
        if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial -Recurse -Force }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $partial)
        Move-Item -LiteralPath $partial -Destination $dir
        Remove-Item -LiteralPath $zip
        return $path
    }

    if ((git rev-parse --abbrev-ref HEAD) -ne 'main') { Stop-WithMessage 'Projekt nie jest na gałęzi main. Wpisz: git switch main' }
    Write-Host 'Pobieram najnowsze zmiany z main...'
    git config core.longpaths true
    git pull --rebase --autostash origin main
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'Nie udało się pobrać zmian. Wklej powyższy tekst Claude.' }

    $enginePath = Get-Tool 'Godot-4.8' 'https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip' `
        'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001' 'Godot_v4.8-stable_win64.exe'
    $installed = Get-Command pwsh -ErrorAction SilentlyContinue
    if ($installed -and $installed.Version -ge [version]'7.2') { $shell = $installed.Source }
    else {
        $shell = Get-Tool 'PowerShell-7.7.1' 'https://github.com/PowerShell/PowerShell/releases/download/v7.7.1/PowerShell-7.7.1-win-x64.zip' `
            '8f4c3878c8da9a5a599c23294fd585ab3c4269a4ec140cf18b7904cdca132a48' 'pwsh.exe'
    }
    # Plik jest czytany ponownie z dysku, więc krok 2 działa już w wersji po git pull.
    $arguments = @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, '-Run', '-Godot', $enginePath)
    if ($Choice) { $arguments += @('-Choice', $Choice) }
    & $shell @arguments
    exit $LASTEXITCODE
}

$recommended = @(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'testy_zalecane.txt') | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
Write-Host "`nBLOCKHOLD - TESTY`n" -ForegroundColor Cyan
Write-Host '  1  Zalecane: szybki zestaw i testy ostatnich zmian (ok. 20 min)'
Write-Host '  2  Wszystkie testy bez grafiki (ok. 2 godz. 40 min)'
Write-Host '  3  Testy graficzne (ok. 2 godz.). Otwierają okna, nie ruszaj wtedy myszy ani klawiatury'
Write-Host '  4  Długie testy (ok. 45 min)'
Write-Host '  5  Wszystko (ok. 5,5 godz.)'
while ($Choice -notin '1', '2', '3', '4', '5') {
    $Choice = "$(Read-Host "`nWpisz numer i naciśnij Enter (sam Enter = 1)")".Trim()
    if (-not $Choice) { $Choice = '1' }
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$work = Join-Path $root ".godot/testy/$stamp"
$published = Join-Path $root 'output/testy'
New-Item -ItemType Directory -Path $work, $published -Force | Out-Null
$changedBefore = @(git -c core.quotepath=off diff --name-only -- output)
$identity = @(if (-not (git config user.email)) { '-c', 'user.name=Blockhold testy', '-c', 'user.email=testy@blockhold.invalid' })
$allPassed = $true

# Repozytorium jest publiczne: raporty nie mogą zawierać ścieżek z nazwą użytkownika.
function Hide-LocalPath([string]$Text) {
    $Text = $Text.Replace("`r`n", "`n")
    foreach ($pair in @(@($root, '.'), @($env:USERPROFILE, '%USERPROFILE%'))) {
        foreach ($form in @($pair[0].Replace('\', '\\'), $pair[0], $pair[0].Replace('\', '/'))) {
            $Text = $Text.Replace($form, $pair[1], [StringComparison]::OrdinalIgnoreCase)
        }
    }
    return $Text
}

function Get-LogTail([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return @('(brak logu)') }
    Get-Content -LiteralPath $Path -Tail 60 | ForEach-Object { if ($_.Length -gt 600) { $_.Substring(0, 600) + '...' } else { $_ } }
}

# Zapisuje raport i krótkie podsumowanie w output/testy oraz robi commit samych wyników.
function Save-Result([string]$Name, [string]$Report, [string]$Problem, [string]$ProblemLog) {
    $lines = @("Zestaw: $Name", "Commit: $(git rev-parse HEAD)")
    $files = @("output/testy/$stamp-$Name.txt")
    $passed = $false
    $result = 'przerwane'
    if ($Report -and (Test-Path -LiteralPath $Report)) {
        $text = Get-Content -LiteralPath $Report -Raw
        $data = $text | ConvertFrom-Json
        $failed = @($data.results | Where-Object { -not $_.passed })
        $passed = -not $Problem -and $data.run_passed -eq $true
        $result = "$($data.passed)/$($data.selected) zaliczonych, $($data.failed) niezaliczonych"
        $lines += "Silnik: $($data.engine_version)", "Wynik: $result", "Ukończono: $($data.completed)/$($data.selected)"
        if ($data.source_changed) { $lines += "Pliki zmieniły się w trakcie testów: $($data.source_changed_files -join ', ')" }
        foreach ($item in $failed) {
            Write-Host "FAIL $($item.test)" -ForegroundColor Red
            $lines += '', "=== FAIL $($item.test) ($($item.seconds) s, kod $($item.exit_code), limit czasu: $($item.timed_out))"
            $lines += @($item.summary) + @($item.script_errors) + '--- koniec logu' + @(Get-LogTail $item.log)
        }
        $files += "output/testy/$stamp-$Name.json"
        Set-Content -LiteralPath (Join-Path $root $files[1]) -Value (Hide-LocalPath $text) -Encoding utf8NoBOM -NoNewline
    }
    if ($Problem) { $lines += '', "=== BŁĄD URUCHOMIENIA", $Problem, '--- koniec logu'; $lines += @(Get-LogTail $ProblemLog) }
    if (-not $passed) { $script:allPassed = $false }
    Set-Content -LiteralPath (Join-Path $root $files[0]) -Value ((Hide-LocalPath ($lines -join "`n")) + "`n") -Encoding utf8NoBOM -NoNewline
    Write-Host "$Name`: $result" -ForegroundColor $(if ($passed) { 'Green' } else { 'Red' })
    git add -- $files
    git @identity commit -q -m "test: $Name - $result" -- $files
    if ($LASTEXITCODE -ne 0) { Write-Host 'Nie udało się zrobić commita z wynikami.' -ForegroundColor Red }
}

function Invoke-Import {
    Write-Host "`nImportuję projekt w Godocie..."
    $old = @{ APPDATA = $env:APPDATA; LOCALAPPDATA = $env:LOCALAPPDATA }
    $log = Join-Path $work 'import.log'
    try {
        foreach ($key in $old.Keys) {
            $folder = Join-Path $work "import-profile/$key"
            New-Item -ItemType Directory -Path $folder -Force | Out-Null
            [Environment]::SetEnvironmentVariable($key, $folder, 'Process')
        }
        # Pierwszy import świeżej kopii może zgłosić brak dźwięków, których jeszcze nie przetworzył.
        foreach ($attempt in 1, 2) {
            & $Godot --headless --editor --path $root --import 2>&1 | Out-File -LiteralPath $log -Encoding utf8
            if ($LASTEXITCODE -eq 0 -and -not (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compile Error' -Quiet)) { return }
        }
    } finally { foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key, $old[$key], 'Process') } }
    Save-Result 'import' '' 'Import projektu w Godocie nie przeszedł.' $log
}

function Invoke-Regression([string]$Name, [string]$Group, [string[]]$Tests, [int]$Timeout) {
    Write-Host "`n--- $Name ---" -ForegroundColor Cyan
    $report = Join-Path $work "$Name.json"
    $parameters = @{ Godot = $Godot; Group = $Group; TimeoutSeconds = $Timeout; Report = $report }
    if ($Tests) { $parameters.Test = $Tests }
    $problem = ''
    try { & (Join-Path $root 'tests/run_regression.ps1') @parameters | Out-Host } catch { $problem = "$_" }
    Save-Result $Name $report $problem ''
}

function Invoke-Fast {
    Write-Host "`n--- szybkie ---" -ForegroundColor Cyan
    $started = Get-Date
    $problem = ''
    try { & (Join-Path $root 'tools/run_fast_ci.ps1') -Godot $Godot | Out-Host } catch { $problem = "$_" }
    $report = Get-ChildItem -Path (Join-Path $root 'output/ci/*/regression.json') -ErrorAction SilentlyContinue |
        Where-Object LastWriteTime -ge $started | Sort-Object LastWriteTime | Select-Object -Last 1
    # Skrypt zgłasza wyjątek także przy zwykłym niezaliczonym teście; wtedy wystarcza raport.
    if ($report) { $problem = '' }
    Save-Result 'szybkie' "$report" $problem ''
}

# Komputer i ekran nie mogą zasnąć w trakcie kilkugodzinnych testów.
$power = Add-Type -Name Power -Namespace BlockholdTesty -PassThru -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);'
$null = $power::SetThreadExecutionState([uint32]2147483651)
try {
    Invoke-Import
    if ($allPassed) {
        if ($Choice -eq '1') { Invoke-Fast; if ($recommended) { Invoke-Regression 'zalecane' 'headless' $recommended 900 } }
        if ($Choice -in '2', '5') { Invoke-Regression 'cpu' 'headless' @() 900 }
        if ($Choice -in '3', '5') { Invoke-Regression 'gpu' 'gpu' @() 900 }
        if ($Choice -in '4', '5') { Invoke-Regression 'dlugie' 'long' @() 3600 }
    }
} finally { $null = $power::SetThreadExecutionState([uint32]2147483648) }

# Testy nadpisują śledzone zrzuty w output/. Cofam tylko te, których nie zmieniono przed testami.
$restore = @(git -c core.quotepath=off diff --name-only -- output | Where-Object { $_ -notin $changedBefore })
if ($restore) { $restore | git restore --pathspec-from-file=- }

Write-Host "`nWysyłam wyniki na main..."
git @identity pull -q --rebase --autostash origin main
if ($LASTEXITCODE -eq 0) { git push -q origin main }
if ($LASTEXITCODE -ne 0) {
    Stop-WithMessage "Testy skończone, ale wyniki nie zostały wysłane. Są w folderze output\testy (pliki $stamp-*.txt). Wklej je Claude albo uruchom TESTY.cmd ponownie."
}
Write-Host "`nGotowe, wyniki są na main. Napisz Claude: wyniki wysłane." -ForegroundColor Green
if (-not $allPassed) { Write-Host 'Część testów nie przeszła. Claude odczyta szczegóły z wysłanych plików.' -ForegroundColor Yellow; exit 1 }
exit 0
