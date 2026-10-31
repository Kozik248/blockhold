extends SceneTree
const Project=preload("res://scripts/system/map_project.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 check(ResourceLoader.exists("res://scripts/ui/map_editor_tools.gd"),"ordinary editor integrates full map authoring controls")
 if not ResourceLoader.exists("res://scripts/ui/map_editor_tools.gd"):finish();return
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i in range(6):await process_frame
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor()
 var tools:Node=editor.get_node("MapEditorTools");var files:Node=editor.get_node("TerrainFileTool")
 tools.name_input.text="Projekt próbny";tools.commit_title()
 check(editor.draft.definition_snapshot().title=="Projekt próbny","title control commits to project model")
 var a:=Vector3i(50,20,50)
 editor.draft.apply_cells([{"cell":a,"material":2}]);tools.selector.select(1);tools._select(1);tools.place(a)
 check(editor.draft.definition_snapshot().crystal==[50,20,50] and editor.draft.material_at(a)==2,"marker control places crystal without changing terrain")
 check(tools.markers().has(a),"visible layer overlay includes placed crystal")
 editor.draft.undo()
 check(editor.draft.definition_snapshot().crystal==null and editor.draft.material_at(a)==2,"combined Undo reverses marker first")
 editor.draft.undo()
 check(editor.draft.material_at(a)==0,"next combined Undo reverses preceding terrain stroke")
 editor.draft.redo();editor.draft.redo()
 tools.selector.select(10);tools._select(10);tools.place(a)
 check(editor.draft.definition_snapshot().crystal==null and editor.draft.material_at(a)==2,"marker eraser preserves voxel material")
 editor.draft.undo();editor.refresh()
 check(editor.draft.definition_snapshot().crystal==[50,20,50],"marker eraser is reversible")
 var folder:String=ProjectSettings.globalize_path("res://output/project-ui-fixtures");DirAccess.make_dir_recursive_absolute(folder);files.dialog.current_dir=folder
 files.open_picker(true);files.selected_file(folder+"/map.json")
 var result:Dictionary=Project.read_file(folder+"/map.json")
 check(result.error==OK and result.definition==editor.draft.definition_snapshot() and result.terrain==editor.draft.snapshot(),"ordinary Save writes full terrain and unfinished markers")
 editor.draft.clear_markers_at(a);files.open_picker(false);files.selected_file(folder+"/map.json")
 check(editor.draft.definition_snapshot().crystal==[50,20,50] and not editor.draft.can_undo(),"ordinary Load restores project metadata and resets previous history")
 check(tools.name_input.text=="Projekt próbny","project Load synchronizes visible title control")
 editor.draft.set_marker("anchors",a);editor.refresh()
 var overlay:Dictionary=tools.markers()[a]
 check(overlay.items.size()==2 and overlay.items[0].text=="K" and overlay.items[1].text=="P","overlapping crystal and anchor retain both visible glyphs")
 editor.draft.undo();editor.refresh()
 check(tools.markers()[a].items.size()==1 and tools.markers()[a].items[0].text=="K","Undo removes only anchor overlay and preserves crystal")
 editor.close_editor()
 var detached:Node=current_scene;root.remove_child(detached)
 for i in range(4):await process_frame
 check(not editor.is_inside_tree() and root.gui_get_focus_owner()==null,"deferred editor close focus safely tolerates detached menu")
 detached.free();finish()
func finish()->void:
 print("%s: map editor authoring controls (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
