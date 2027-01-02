extends "res://tests/editor_playtest_test.gd"
const Models=preload("res://tests/map_object_preview_test.gd")
const Project=preload("res://scripts/system/map_project.gd")
func select_rules(editor:Node,index:int)->void:
 var control:OptionButton=editor.authoring.rules_selector
 if not capture:control.select(index);control.item_selected.emit(index);return
 await click(control);var popup:PopupMenu=control.get_popup();check(popup.visible,"native trial-rule selector opens")
 var target:Dictionary=Native.route(popup);var steps:int=0
 while popup.get_focused_item()!=index and steps<=popup.item_count:
  for pressed:bool in [true,false]:Native.key(target,KEY_DOWN,pressed);await process_frame
  steps+=1
 for pressed:bool in [true,false]:Native.key(target,KEY_ENTER,pressed);await process_frame
 check(control.selected==index,"native selector chooses exact supported trial profile")
func run()->void:
 root.size=Vector2i(1280,720);var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings();var cursor:Vector2i=DisplayServer.mouse_get_position() if capture else Vector2i.ZERO
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i:int in range(8):await process_frame
 var factors:Array=[0.75,1.0,1.25,1.5] if capture else [1.0];var choices:Array=[3,1] if capture else [3,2,1]
 for factor:float in factors:
  if capture:
   var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false)
   for i:int in range(4):await process_frame
  for index:int in choices:
   var menu:Node=current_scene;var editor:Node=menu.get_node("TerrainEditor");editor.open_editor();var data:Dictionary=Models.model_fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
   menu._seed_input.text="77";menu._mode.select(0 if index!=1 else 1);menu._profile.select(0 if index!=1 else 1);menu._update_mode_description(menu._mode.selected);var menu_mode:int=menu._mode.selected;var menu_profile:int=menu._profile.selected
   await select_rules(editor,index);var chosen:Dictionary=editor.draft.playtest_rules_snapshot()
   check(chosen==editor.authoring.RULE_OPTIONS[index] and editor.draft.can_undo(),"rule choice participates in shared draft history")
   var folder:String=ProjectSettings.globalize_path("res://output/map-rules-roundtrip-"+str(Time.get_ticks_usec()));DirAccess.make_dir_recursive_absolute(folder);var path:String=folder+"/mapa-reguly.json";var files:Node=editor.get_node("TerrainFileTool");files.dialog.current_dir=folder
   files.open_picker(true);editor.draft.set_playtest_rules({"mode":1,"profile":"standard.v1"});editor.refresh();files.selected_file(path)
   check(Project.read_file(path).get("rules")==chosen,"deferred file callback writes frozen trial rules rather than newer draft selection")
   if Project.read_file(path).error!=OK:finish();return
   await select_rules(editor,0)
   if index==1:
    var browser:Node=editor.get_node("MapProjectBrowser");browser.open_browser();browser.set_directory(folder);var deadline:int=Time.get_ticks_msec()+1200000
    while browser.busy and Time.get_ticks_msec()<deadline:await process_frame
    check(not browser.busy and browser.entries.size()==1,"real version2 catalog scan produces one supported project")
    if browser.busy or browser.entries.size()!=1:finish();return
    browser.listing.select(0);browser.select_entry(0)
    if capture:await click(browser.load_button)
    else:browser.load_selected()
   else:files.open_picker(false);files.selected_file(path)
   check(editor.draft.playtest_rules_snapshot()==chosen and editor.authoring.rules_selector.selected==index and not editor.draft.can_undo(),"file tool restores version2 trial rules and resets prior history normally")
   editor.draft.set_title("Reguły po imporcie");editor.refresh();var draft:RefCounted=editor.draft;var raw:PackedByteArray=draft.snapshot();var definition:Dictionary=draft.definition_snapshot()
   if capture:
    check(root.get_visible_rect().encloses(editor.authoring.rules_selector.get_global_rect()),"trial-rule controls fit each supported UI scale");await shot("map-project-rules-editor-"+str(index)+"-"+str(int(factor*100)));await click(editor.authoring.test_button)
   else:editor.authoring.test_map()
   var world:Node=await wait_world();var flow:Node=current_scene.get_node("GameFlowManager")
   check(world.game_session.active and world.game_session.mode==chosen.mode and world.game_session.rule_profile==chosen.profile and world.new_game_mode==chosen.mode,"actual trial uses imported map rules even when menu selected the opposite mode")
   if not world.game_session.active or world.game_session.mode!=chosen.mode:finish();return
   if chosen.mode==1:check(world.wave_director.rule_profile==chosen.profile and world.wave_director.remaining>850.0 if chosen.profile=="training.v1" else world.wave_director.rule_profile==chosen.profile and world.wave_director.remaining>250.0,"actual director uses the selected authored profile")
   else:check(not world.game_session.uses_waves(),"explicit Sandbox project disables waves despite Invasion menu selection")
   check(root.get_node("SaveManager").save_game(world)==ERR_UNAVAILABLE,"profiled project trial still cannot overwrite normal saves")
   flow.pause_game();var back:Button=flow.get_node("PauseMenu/Center/Card/Content/MainMenu")
   if capture:await click(back)
   else:flow.return_to_menu()
   for i:int in range(8):await process_frame
   menu=current_scene;editor=menu.get_node("TerrainEditor")
   check(editor.visible and editor.draft==draft and draft.snapshot()==raw and draft.definition_snapshot()==definition and draft.playtest_rules_snapshot()==chosen and draft.can_undo(),"return preserves exact imported project profile and authoring history")
   check(menu._mode.selected==menu_mode and menu._profile.selected==menu_profile,"project override never changes ordinary menu preferences")
 if capture:settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor)
 finish()
