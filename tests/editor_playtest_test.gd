extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Fixture=preload("res://tests/task_marker_fixture.gd")
const Native=preload("res://tests/native_window_input.gd")
var checks:int=0
var failures:int=0
var capture:bool=false
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:capture=DisplayServer.get_name()!="headless";call_deferred("run")
func wait_world()->Node:
 for i in range(5):await process_frame
 var world:Node=current_scene.get_node("VoxelWorldManager");var deadline:int=Time.get_ticks_msec()+1200000 # Only a hang guard.
 while (world.is_world_generating() or world.is_world_loading()) and Time.get_ticks_msec()<deadline:await process_frame
 check(not world.is_world_generating() and not world.is_world_loading(),"playtest scene finishes real background generation")
 return world
func click(button:Button)->void:
 root.grab_focus();await process_frame
 var target:Dictionary=Native.route(button.get_viewport(),button.get_global_rect().get_center());Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 for i in range(4):await process_frame
func shot(name:String)->void:
 if capture:
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/"+name+".png")==OK,"actual editor playtest image saved")
func run()->void:
 check(ResourceLoader.exists("res://scripts/system/map_playtest.gd"),"editor supports isolated playtest and return workflow")
 if not ResourceLoader.exists("res://scripts/system/map_playtest.gd"):finish();return
 var play:Script=load("res://scripts/system/map_playtest.gd")
 root.size=Vector2i(1280,720)
 if capture:
  var settings:Node=root.get_node("SettingsManager");var values:Dictionary=settings.get_settings();values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=1.0;settings.apply_settings(values,false)
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i in range(6):await process_frame
 var manager:Node=root.get_node("SaveManager");check(manager.select_slot(2),"private protected manual save slot selected")
 var protected_scene:Node=Fixture.create(self)
 check(manager.save_game(protected_scene.get_node("VoxelWorldManager"))==OK,"actual pre-existing compressed save prepared")
 protected_scene.free()
 var protected_bytes:PackedByteArray=FileAccess.get_file_as_bytes(manager.save_path)
 var auto_path:String=manager.slot_path(0);var auto_existed:bool=FileAccess.file_exists(auto_path);var auto_bytes:PackedByteArray=FileAccess.get_file_as_bytes(auto_path) if auto_existed else PackedByteArray()
 var old_auto:bool=manager.autosave_enabled;manager.autosave_enabled=true
 var menu:Node=current_scene;var editor:Node=menu.get_node("TerrainEditor");editor.open_editor()
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for x in range(48,57):
  for z in range(48,57):raw[Grid.index_of(Vector3i(x,20,z))]=2
 var definition:Dictionary={"title":"Wyspa testowa","crystal":[52,20,52],"spawns":[[50,20,52],[54,20,52],[52,20,50],[52,20,54]],"trees":[[49,20,49]],"fiber_plants":[[55,20,49]],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
 editor.draft.configure(raw,definition);editor.draft.apply_cells([{"cell":Vector3i(48,20,48),"material":1}]);editor.draft.set_title("Próba edytora")
 editor.refresh();editor.origin_x.value=49;editor.origin_z.value=50;editor.material_buttons[3].button_pressed=true;editor._select(3);editor.authoring.selector.select(9);editor.authoring._select(9)
 menu._seed_input.text="77";menu._mode.select(1);menu._profile.select(1);menu._update_mode_description(1)
 editor.brush_selector.select(4);editor._select_brush(4)
 var draft:RefCounted=editor.draft;var expected:PackedByteArray=draft.snapshot();var metadata:Dictionary=draft.definition_snapshot()
 check(editor.authoring.test_button!=null,"ordinary project editor exposes Test Map action")
 if capture:await click(editor.authoring.test_button)
 else:editor.authoring.test_map()
 var world:Node=await wait_world();var flow:Node=current_scene.get_node("GameFlowManager")
 check(world.game_session.active and world.game_session.mode==1 and world.last_island_seed==77 and bool(world.get_meta(play.ACTIVE,false)),"test button starts actual selected mode and seed with playtest identity")
 check(world.voxels==expected and world.authored_map.definition==metadata,"test uses exact project snapshot")
 check(manager.active_slot==2 and manager.autosave_enabled,"playtest preserves user's save-slot and autosave preference")
 check(manager.save_game(world)==ERR_UNAVAILABLE and manager.load_game(world)==ERR_UNAVAILABLE,"manual Save and Load APIs refuse playtest scene")
 manager.tick_autosave(manager.AUTOSAVE_SECONDS+1.0,world)
 check(FileAccess.get_file_as_bytes(manager.save_path)==protected_bytes and FileAccess.file_exists(auto_path)==auto_existed and (not auto_existed or FileAccess.get_file_as_bytes(auto_path)==auto_bytes),"manual and automatic save files remain byte-identical")
 if capture:
  current_scene.get_node("CameraBase").set_view(world.to_global(Vector3(world.base_cell)+Vector3(0.5,0,0.5)),40.0,-40.0,32.0,true)
  for i in range(4):await process_frame
 await shot("editor-playtest-world")
 flow.pause_game()
 check(flow._save.disabled and flow._load.disabled and not flow._save.visible and not flow._load.visible and not flow.save_options.visible,"playtest pause hides ordinary save controls")
 await shot("editor-playtest-pause")
 world.get_home_crystal().take_damage(10000);flow.restart_game();world=await wait_world();flow=current_scene.get_node("GameFlowManager")
 check(world.game_session.active and bool(world.get_meta(play.ACTIVE,false)) and manager.save_game(world)==ERR_UNAVAILABLE,"actual Restart preserves playtest save isolation")
 flow.pause_game()
 var back:Button=flow.get_node("PauseMenu/Center/Card/Content/MainMenu")
 check(back.text.contains("edytora"),"pause return action names editor destination")
 if capture:await click(back)
 else:flow.return_to_menu()
 for i in range(8):await process_frame
 editor=current_scene.get_node("TerrainEditor");menu=current_scene
 check(editor.visible and editor.draft==draft and editor.draft.snapshot()==expected and editor.draft.definition_snapshot()==metadata,"return reopens exact original editor draft instead of mutated trial world")
 check(editor.draft.can_undo() and editor.origin_x.value==49 and editor.origin_z.value==50 and editor.authoring.selector.selected==9 and editor.brush_selector.selected==4 and editor.brush_size==5 and editor.brush_shape=="circle" and editor.selected_material==3 and editor.material_buttons[3].button_pressed,"return preserves editor history and view/tool state")
 check(menu._seed_input.text=="77" and menu._mode.selected==1 and menu._profile.selected==1,"return preserves ordinary menu mode/profile and seed")
 check(not get_meta(play.RETURN_KEY,false),"return buffer is consumed exactly once")
 editor.draft.undo();editor.refresh()
 check(editor.draft.definition_snapshot().title=="Wyspa testowa","original authoring Undo remains usable after scene roundtrip")
 await shot("editor-playtest-return")
 var blank:=PackedByteArray();blank.resize(Grid.VOLUME);editor.draft.configure(blank);editor.refresh()
 var same_scene:Node=current_scene;var invalid:Dictionary=editor.authoring.test_map()
 check(invalid.error!=OK and current_scene==same_scene and editor.visible and not has_meta(play.RETURN_KEY),"unfinished map is rejected before scene transition")
 var barren:Dictionary=definition.duplicate(true);barren.trees=[];barren.fiber_plants=[]
 editor.draft.configure(raw,barren);editor.refresh()
 if capture:await click(editor.authoring.test_button)
 else:editor.authoring.test_map()
 world=await wait_world();flow=current_scene.get_node("GameFlowManager")
 check(not world.game_session.active and flow.state==flow.State.LOADING and not flow.get_node("LoadingScreen/Center/Content/Spinner").visible,"resource-invalid trial is blocked with stopped loading animation")
 check(flow.get_node("LoadingScreen/Center/Content/Title").text.contains("Nie można"),"failed generation title reports failure rather than indefinite progress")
 check(flow.get_node("LoadingScreen/Center/Content/Status").text.contains("drzewo"),"failed resource preflight identifies the missing reachable tree")
 check(not current_scene.get_node("MainHUD").visible,"failed/loading authored trial hides underlying gameplay HUD and its tooltips")
 await shot("editor-playtest-invalid")
 var failed_back:Button=flow.get_node("LoadingScreen/Center/Content/MainMenu")
 if capture:await click(failed_back)
 else:flow.return_to_menu()
 for i in range(8):await process_frame
 editor=current_scene.get_node("TerrainEditor")
 check(editor.visible and editor.draft.definition_snapshot()==barren and editor.draft.snapshot()==raw,"failed trial returns unfinished project for correction")
 check(manager.active_slot==2 and manager.autosave_enabled and FileAccess.get_file_as_bytes(manager.save_path)==protected_bytes,"all trial exits preserve original manual save and preferences")
 manager.autosave_enabled=old_auto;finish()
func finish()->void:
 paused=false
 print("%s: editor isolated playtest return (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
