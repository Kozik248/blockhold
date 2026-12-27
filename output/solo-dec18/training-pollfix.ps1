$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
foreach($kind in 'cpu','gpu'){
 python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec18-pollfix" --manifest "output/solo-dec18/sources-pollfix.json" --name "solo-dec18-pollfix-$kind" --renderer $kind --godot $engine --seed 42
 Write-Host "$kind exit=$LASTEXITCODE"
}
