# Uruchamiane przez TESTY.cmd: pobiera zmiany z main, uruchamia testy i odsyla wyniki na main.
# Krok 1 dziala w Windows PowerShell 5.1. Krok 2 (-Run) wymaga PowerShell 7, tak jak run_regression.ps1.
param([switch]$Run, [string]$Godot, [string]$Choice = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$identity = @(if (-not (git config user.email)) { '-c', 'user.name=Blockhold testy', '-c', 'user.email=testy@blockhold.invalid' })

function Stop-WithMessage([string]$Text) { Write-Host "`n$Text" -ForegroundColor Red; exit 1 }

# Niedokończony rebase blokowałby każde następne uruchomienie. Wycofanie go przywraca stan sprzed pobierania.
function Undo-Rebase { if ((Test-Path '.git/rebase-merge') -or (Test-Path '.git/rebase-apply')) { git rebase --abort | Out-Host } }

function Update-Main {
    git @identity pull --rebase --autostash origin main | Out-Host
    if ($LASTEXITCODE -ne 0) { Undo-Rebase; return $false }
    if (git ls-files -u) {
        # Git zapisał lokalne zmiany w schowku, ale nie umiał ich połączyć z nowymi plikami.
        git reset -q --hard | Out-Host
        Write-Host 'Twoje niezapisane zmiany kolidują z nową wersją z main. Są bezpieczne w git stash, a testy sprawdzą wersję z main.' -ForegroundColor Yellow
    }
    return $true
}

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

    Undo-Rebase
    if ((git rev-parse --abbrev-ref HEAD) -ne 'main') { Stop-WithMessage 'Projekt nie jest na gałęzi main. Wpisz: git switch main' }
    Write-Host 'Pobieram najnowsze zmiany z main...'
    git config core.longpaths true
    if (-not (Update-Main)) { Stop-WithMessage 'Nie udało się pobrać zmian. Sprawdź internet i spróbuj ponownie. Jeśli to nie pomoże, wklej powyższy tekst Claude.' }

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

$reports = Join-Path $root 'output/testy'

# Robi commit samych wyników i wysyła go. Dotyczy też wyników z testów przerwanych zamknięciem okna.
function Send-Results([string]$Message) {
    foreach ($try in 1..3) {
        if ($try -gt 1) { Start-Sleep -Seconds 5 }
        if (Test-Path -LiteralPath $reports) {
            git add -- output/testy
            git diff --cached --quiet -- output/testy
            if ($LASTEXITCODE -ne 0) { git @identity commit -q -m $Message -- output/testy | Out-Host }
        }
        if (-not (Update-Main)) { continue }
        git push -q origin main | Out-Host
        # Zajęte repozytorium mogło nie przyjąć commita, a wtedy pliki nadal czekają.
        if ($LASTEXITCODE -eq 0 -and -not (git status --porcelain -- output/testy)) { return $true }
    }
    return $false
}

function Read-Choice {
    Write-Host '  1  Wszystkie testy'
    Write-Host "  2  Szybki zestaw i testy ostatnich zmian`n"
    if ([Console]::IsInputRedirected) { return '1' }
    $start = [DateTime]::UtcNow.AddSeconds(15)
    while ([DateTime]::UtcNow -lt $start) {
        [Console]::Write("`rNaciśnij 1 albo 2. Za {0,2} s ruszą wszystkie testy. " -f [Math]::Ceiling(($start - [DateTime]::UtcNow).TotalSeconds))
        if ([Console]::KeyAvailable) {
            $key = [Console]::ReadKey($true).KeyChar
            if ($key -eq '2') { return '2' }
            if ($key -eq '1' -or $key -eq "`r") { return '1' }
        }
        Start-Sleep -Milliseconds 100
    }
    return '1'
}

# Tę blokadę trzyma run_parallel_regression.ps1 przez cały czas trwania testów.
$lock = $null
if ([Threading.Mutex]::TryOpenExisting('Local\Blockhold.Regression.DesktopGpu.v1', [ref]$lock)) {
    $lock.Dispose()
    Stop-WithMessage 'Testy już trwają w innym oknie. Poczekaj, aż się skończą.'
}
if ((git status --porcelain -- output/testy) -or (git rev-list origin/main..HEAD)) {
    Write-Host 'Wysyłam wyniki, które zostały z poprzedniego razu...'
    if (-not (Send-Results 'test: wyniki przerwanych testow')) { Stop-WithMessage 'Nie udało się ich wysłać. Wklej powyższy tekst Claude.' }
}

Write-Host "`nBLOCKHOLD - TESTY`n" -ForegroundColor Cyan
if ($Choice -notin '1', '2') { $Choice = Read-Choice }
if ($Choice -eq '2') { $group = 'fast'; $name = 'szybkie' } else { $group = 'all'; $name = 'wszystkie' }
Write-Host "`n`nTesty zajmą cały komputer. Do końca najlepiej nic na nim nie robić: niektóre testy otwierają okna i sterują myszą.`n" -ForegroundColor Yellow

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportDir = Join-Path $reports $stamp
$result = 'nie uruchomily sie'
try {
    & (Join-Path $root 'tests/run_parallel_regression.ps1') -Godot $Godot -Group $group -ReportDir $reportDir
    $code = $LASTEXITCODE
    if ($code -eq 3) { exit 1 } # Testy trwają w innym oknie.
    $data = Get-Content -LiteralPath (Join-Path $reportDir 'raport.json') -Raw | ConvertFrom-Json
    $result = "$($data.passed)/$($data.selected) zaliczonych, $($data.failed) niezaliczonych"
} catch {
    # Błąd sprzed pierwszego raportu też ma dotrzeć do Claude. Repozytorium jest publiczne, więc bez nazwy użytkownika i folderu projektu.
    $code = 2
    Write-Host "`n$_" -ForegroundColor Red
    New-Item -ItemType Directory -Path $reportDir -Force | Out-Null
    $text = "Testy się nie uruchomiły.`n$_`n$($_.ScriptStackTrace)`n"
    foreach ($pair in @($root, '.'), @($env:USERPROFILE, '%USERPROFILE%')) { $text = $text.Replace($pair[0], $pair[1], [StringComparison]::OrdinalIgnoreCase) }
    [IO.File]::WriteAllText((Join-Path $reportDir 'blad.txt'), $text)
}

Write-Host "`nWysyłam wyniki na main..."
if (-not (Send-Results "test: $name - $result")) {
    Stop-WithMessage "Testy skończone, ale wyniki nie zostały wysłane. Uruchom TESTY.cmd ponownie, a wyśle je na początku. Są w folderze output\testy\$stamp."
}
Write-Host "`nGotowe, wyniki są na main. Napisz Claude: wyniki wysłane." -ForegroundColor Green
if ($code -ne 0) { Write-Host 'Nie wszystko przeszło. Claude odczyta szczegóły z wysłanych plików.' -ForegroundColor Yellow; exit 1 }
exit 0
