extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Document=preload("res://scripts/system/terrain_document.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 check(ResourceLoader.exists("res://scripts/ui/terrain_file_tool.gd"),"editor terrain document file tool exists")
 if not ResourceLoader.exists("res://scripts/ui/terrain_file_tool.gd"):finish();return
 change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(6):await process_frame
 var menu:Node=current_scene;var editor:Node=menu.get_node("TerrainEditor");editor.open_editor()
 var tool:Node=editor.get_node("TerrainFileTool")
 var folder:String=ProjectSettings.globalize_path("res://output/terrain-ui-fixtures");DirAccess.make_dir_recursive_absolute(folder);tool.dialog.current_dir=folder
 var target:String=folder+"/terrain.json";var cell:=Vector3i(50,20,50)
 editor.draft.apply_cells([{"cell":cell,"material":2}]);editor.refresh()
 tool.open_picker(true)
 check(tool.active and tool.dialog.visible,"save picker opens for visible editor")
 tool.selected_file(target)
 check(Document.read_file(target).voxels==editor.draft.snapshot() and editor.draft.can_undo(),"saving exact full terrain preserves undo history")
 editor.draft.apply_cells([{"cell":cell,"material":3}]);editor.refresh()
 tool.open_picker(false);tool.cancel();tool.selected_file(target)
 check(editor.draft.material_at(cell)==3 and editor.draft.can_undo(),"cancelled picker rejects late file callback without replacing draft")
 var bad:=FileAccess.open(folder+"/bad.json",FileAccess.WRITE);bad.store_string("{bad");bad.close()
 var before:PackedByteArray=editor.draft.snapshot();var revision:int=editor.draft.revision
 tool.open_picker(false);tool.selected_file(folder+"/bad.json")
 check(editor.draft.snapshot()==before and editor.draft.revision==revision and editor.draft.can_undo(),"failed import preserves exact draft and history")
 check(tool.feedback.text.contains("zachowano"),"failed import explains preserved draft")
 tool.open_picker(false);tool.selected_file(target)
 check(editor.draft.material_at(cell)==2 and not editor.draft.can_undo() and not editor.draft.can_redo(),"successful import replaces detached terrain and resets previous document history")
 tool.open_picker(true);var recovery:=FileAccess.open(target+".tmp",FileAccess.WRITE);recovery.store_string("retain");recovery.close();var saved:String=FileAccess.get_file_as_string(target)
 tool.selected_file(target)
 check(FileAccess.get_file_as_string(target)==saved and FileAccess.get_file_as_string(target+".tmp")=="retain" and tool.feedback.text.contains(".tmp"),"recovery conflict preserves both files and explains another filename")
 tool.open_picker(true);tool.selected_file("user://terrain.json")
 check(tool.feedback.text.contains("profilem"),"active profile rejection is explained")
 tool.open_picker(false);editor.close_editor();tool.selected_file(target)
 check(not tool.active and not tool.dialog.visible and menu._center.visible,"closing editor cancels picker and late callbacks")
 finish()
func finish()->void:
 print("%s: terrain file UI contract (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
