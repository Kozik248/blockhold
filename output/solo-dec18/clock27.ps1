$engine='D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
foreach($kind in 'cpu','gpu'){
 python -B -X utf8 tools/run_natural_training.py --source ".godot/solo-dec18-access19" --manifest "output/solo-dec18/sources-access19.json" --name "solo-dec18-clock27-$kind" --renderer $kind --godot $engine --seed 42 --timeout 4800
 Write-Host "$kind exit=$LASTEXITCODE"
}

