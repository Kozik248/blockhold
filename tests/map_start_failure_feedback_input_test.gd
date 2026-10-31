extends "res://tests/editor_playtest_test.gd"
const Models=preload("res://tests/map_object_preview_test.gd")
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings();var manager:Node=root.get_node("SaveManager");var slot:int=manager.active_slot;var autosave:bool=manager.autosave_enabled
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i:int in range(8):await process_frame
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false)
  for i:int in range(4):await process_frame
  for kind:String in ["wood","split"]:
   var data:Dictionary=Models.model_fixture();var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();current_scene._seed_input.text="77";current_scene._mode.select(0)
   if kind=="wood":data.metadata.trees=[]
   else:
    for x:int in range(89,92):
     for z:int in range(89,92):data.raw[Grid.index_of(Vector3i(x,20,z))]=2
    data.metadata.spawns[3]=[90,20,90];data.metadata.anchors.append([90,20,90])
   editor.draft.configure(data.raw,data.metadata);editor.draft.set_title("Mapa do poprawy "+kind);editor.refresh();var draft:RefCounted=editor.draft;var terrain:PackedByteArray=draft.snapshot();var metadata:Dictionary=draft.definition_snapshot()
   await click(editor.authoring.test_button);var world:Node=await wait_world();var flow:Node=current_scene.get_node("GameFlowManager")
   check(not world.game_session.active and flow.state==flow.State.LOADING,"actual invalid authored map is blocked after real navigation/resource preflight")
   check(not current_scene.get_node("MainHUD").visible,"loading failure hides underlying gameplay controls and their tooltips")
   var label:Label=flow.get_node("LoadingScreen/Center/Content/Status");var title:Label=flow.get_node("LoadingScreen/Center/Content/Title");var back:Button=flow.get_node("LoadingScreen/Center/Content/MainMenu")
   check(label.text.contains("drzewo") if kind=="wood" else label.text.contains("Połącz"),"actual failure names the required map repair")
   check(not flow.get_node("LoadingScreen/Center/Content/Spinner").visible and back.text.contains("edytora"),"failed trial stops spinner and offers the editor destination")
   for i:int in range(5):await process_frame
   for control:Control in [label,title,back]:check(root.get_visible_rect().encloses(control.get_global_rect()),"failure text and return control fit each supported UI scale")
   check(manager.save_game(world)==ERR_UNAVAILABLE and manager.active_slot==slot and manager.autosave_enabled==autosave,"failed trial still protects normal saves and settings")
   await shot("map-start-feedback-"+kind+"-"+str(int(factor*100)))
   await click(back)
   for i:int in range(8):await process_frame
   editor=current_scene.get_node("TerrainEditor")
   check(editor.visible and editor.draft==draft and draft.snapshot()==terrain and draft.definition_snapshot()==metadata and draft.can_undo(),"native return preserves exact rejected project and usable history for correction")
 settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor);finish()
