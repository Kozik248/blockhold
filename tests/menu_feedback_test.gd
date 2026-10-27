extends SceneTree
const P=preload("res://scripts/system/map_preset.gd")
const Palette=preload("res://scripts/ui/game_menu_theme.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func red(label:Label)->bool:
 var color:Color=label.get_theme_color("font_color")
 return color.r>color.g+0.2 and color.r>color.b+0.2
func _initialize()->void:call_deferred("run")
func run()->void:
 root.size=Vector2i(1280,720);change_scene_to_file("res://scenes/main_menu.tscn")
 for frame:int in range(5):await process_frame
 var menu:Node=current_scene;var tool:Node=menu.get_node("MapPresetTool")
 var folder:String=ProjectSettings.globalize_path("res://output");var preset:Dictionary=P.make(12345,"siege.v1")
 check(P.write_file(preset,folder+"/feedback-map.json")==OK,"private valid map prepared")
 tool.open_picker(false);tool.selected_file(folder+"/feedback-map.json") # Controller unit test, not native input.
 for frame:int in range(3):await process_frame
 check(menu._status.visible and menu._status.text.contains("Wczytano") and menu._status.get_theme_color("font_color")==Palette.GOLD,"completed import uses ordinary confirmation accent")
 menu.save_options.preference_error.emit("Kontrolowany błąd preferencji")
 for frame:int in range(3):await process_frame
 check(menu._status.text=="Kontrolowany błąd preferencji" and red(menu._status),"preference failure after success restores error presentation")
 tool.open_picker(true);tool.selected_file(folder+"/feedback-export.json")
 check(menu._status.text.contains("Zapisano") and menu._status.get_theme_color("font_color")==Palette.GOLD and P.read_file(folder+"/feedback-export.json").get("preset")==preset,"completed export confirms actual write using ordinary accent")
 var before:Array=[menu._seed_input.text,menu._layout.selected]
 var file:=FileAccess.open(folder+"/feedback-bad.json",FileAccess.WRITE);file.store_string("{bad");file.close()
 tool.open_picker(false);tool.selected_file(folder+"/feedback-bad.json")
 check(red(menu._status) and menu._status.text.contains("JSON") and [menu._seed_input.text,menu._layout.selected]==before,"invalid import after success restores error presentation and preserves selection")
 menu.save_options.preference_committed.emit();check(not menu._status.visible,"committed preference clears previous feedback")
 print("%s: menu operation feedback (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
