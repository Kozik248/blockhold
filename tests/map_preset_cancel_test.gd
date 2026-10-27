extends SceneTree
const P=preload("res://scripts/system/map_preset.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn")
 for frame:int in range(5):await process_frame
 var menu:Node=current_scene;var tool:Node=menu.get_node("MapPresetTool")
 var path:String=ProjectSettings.globalize_path("res://output/private-map.json")
 check(P.write_file(P.make(12345,"siege.v1"),path)==OK,"private canceled-picker payload prepared")
 menu._seed_input.text="42";menu._layout.select(0)
 var before:Array=[menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected]
 tool.cancel();tool.selected_file(path) # Deliberate late signal injection, not a mouse/keyboard claim.
 check([menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected]==before,"late selected_file after cancellation cannot import stale map")
 menu._seed_input.text="42";menu._layout.select(0)
 tool.open_picker(false);tool.cancel();tool.selected_file(path)
 check([menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected]==before,"opened then canceled picker rejects delayed selection")
 menu._seed_input.text="42";menu._layout.select(0)
 tool.open_picker(false);menu._switching=true;tool.selected_file(path)
 check([menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected]==before,"transitioning menu rejects delayed selection")
 menu._switching=false;tool.cancel()
 print("%s: map preset canceled selection (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
