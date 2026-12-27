$ErrorActionPreference='Stop'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$toolchain='output/solo-dec18/toolchain-expand27.json'
python tools/prepare_windows_release.py --engine 'D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe' --output $toolchain
if($LASTEXITCODE){throw 'toolchain'}
$owner=Get-Content output/solo-dec18/clock27-owner.json -Raw|ConvertFrom-Json
$proc=Get-Process -Id $owner.Id -ErrorAction Ignore
if($proc -and $proc.StartTime.ToString('yyyyMMddHHmmss') -eq '20261227231556'){Write-Output 'Waiting for clock27';$proc.WaitForExit()}
python tools/build_windows_release.py --source . --manifest output/solo-dec18/sources-expand27.json --toolchain $toolchain --name windows-solo-expand27 --smoke
if($LASTEXITCODE){throw 'export'}
