extends "res://tests/editor_playtest_test.gd"
const Biome=preload("res://scripts/system/map_biome.gd")
const Models=preload("res://tests/map_object_preview_test.gd")
const Project=preload("res://scripts/system/map_project.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
func frames(count:int)->void:
 for i:int in range(count):await process_frame
func select_biome(editor:Node,index:int)->void:
 var control:OptionButton=editor.authoring.biome_selector
 if not capture:control.select(index);control.item_selected.emit(index);return
 await click(control);var popup:PopupMenu=control.get_popup();check(popup.visible,"native biome selector opens")
 var target:Dictionary=Native.route(popup);var steps:int=0
 while popup.get_focused_item()!=index and steps<=popup.item_count:
  for pressed:bool in [true,false]:Native.key(target,KEY_DOWN,pressed);await process_frame
  steps+=1
 for pressed:bool in [true,false]:Native.key(target,KEY_ENTER,pressed);await process_frame
 check(control.selected==index,"native input selects exact authored palette")
func run()->void:
 root.size=Vector2i(1280,720);var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings();var cursor:Vector2i=DisplayServer.mouse_get_position() if capture else Vector2i.ZERO
 var data:Dictionary=Models.model_fixture()
 for x:int in range(49,56):
  for z:int in range(49,56):data.raw[Grid.index_of(Vector3i(x,20,z))]=1
 # A real ordinary save slot in this test's isolated profile, separate from trials.
 var manager:Node=root.get_node("SaveManager");var scene:Node=Fixture.create(self);var saved_world:Node=scene.get_node("VoxelWorldManager")
 saved_world.authored_map=Definition.make_source(data.raw,data.metadata,Biome.WINTER);saved_world.map_biome=Biome.WINTER;manager.select_slot(2)
 check(manager.save_game(saved_world)==OK,"ordinary private compressed save accepts version2 authored source")
 saved_world.map_biome=Biome.DESERT;saved_world.authored_map={};check(manager.load_game(saved_world)==OK,"ordinary private save loads through validator and world serializer")
 var deadline:int=Time.get_ticks_msec()+120000
 while saved_world.is_world_loading() and Time.get_ticks_msec()<deadline:await process_frame
 check(saved_world.map_biome==Biome.WINTER and saved_world.authored_map.version==2 and saved_world._snapshot_rotations(false).get("__biome")==Biome.WINTER,"load restores source palette before chunk reconstruction")
 var protected:Dictionary=saved_world.serialize();var corrupt:Dictionary=protected.duplicate(true);corrupt.authored_map.biome="unknown.v1"
 check(saved_world.deserialize(corrupt)!=OK and saved_world.serialize()==protected and saved_world.map_biome==Biome.WINTER,"malformed biome restore is rejected before any live world mutation")
 var legacy:Dictionary=saved_world.serialize();legacy.authored_map=Definition.make_source(data.raw,data.metadata)
 check(saved_world.deserialize(legacy)==OK and saved_world.map_biome==Biome.DEFAULT and not saved_world._snapshot_rotations(false).has("__biome"),"legacy world load clears a previous nondefault palette")
 scene.free();change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var factors:Array=[0.75,1.0,1.25,1.5] if capture else [1.0]
 for factor:float in factors:
  if capture:
   var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false);await frames(4)
  for index:int in [1,2]:
   var menu:Node=current_scene;var editor:Node=menu.get_node("TerrainEditor");editor.open_editor();editor.draft.configure(data.raw,data.metadata);editor.refresh()
   editor.draft.apply_cells([{"cell":Vector3i(48,20,48),"material":1}]);editor.layer.value=20;editor.origin_x.value=44;editor.origin_z.value=44
   var top:=Vector3i(70,63,70);editor.draft.apply_cells([{"cell":top,"material":1}]);editor.draft.set_biome(Biome.WINTER)
   check(editor.canvas._cell_color(top,1)==Biome.top_color(Biome.WINTER) and editor.canvas._cell_color(Vector3i(52,19,52),1)==editor.canvas.COLORS[1],"layer palette treats world ceiling as air and preserves covered soil")
   editor.draft.undo();editor.draft.undo();editor.refresh()
   await select_biome(editor,index);var biome:String=Biome.IDS[index];check(editor.draft.biome_snapshot()==biome and editor.draft.can_undo(),"palette selection is a real history edit")
   editor.draft.undo();check(editor.draft.biome_snapshot()==Biome.DEFAULT,"Undo restores summer independently of terrain stroke");editor.draft.redo();editor.refresh()
   var folder:String=ProjectSettings.globalize_path("res://output/biome-roundtrip-"+str(Time.get_ticks_usec()));DirAccess.make_dir_recursive_absolute(folder);var path:String=folder+"/mapa.json";var files:Node=editor.get_node("TerrainFileTool");files.dialog.current_dir=folder
   files.open_picker(true);editor.draft.set_biome(Biome.DEFAULT);editor.refresh();files.selected_file(path)
   check(Project.read_file(path).get("biome")==biome,"deferred export writes frozen palette despite newer edits")
   if index==2:
    var browser:Node=editor.get_node("MapProjectBrowser");browser.open_browser();browser.set_directory(folder);deadline=Time.get_ticks_msec()+1200000
    while browser.busy and Time.get_ticks_msec()<deadline:await process_frame
    check(not browser.busy and browser.entries.size()==1,"catalog recognizes supported version3 biome project")
    if browser.busy or browser.entries.size()!=1:finish();return
    browser.listing.select(0);browser.select_entry(0)
    if capture:await click(browser.load_button)
    else:browser.load_selected()
   else:files.open_picker(false);files.selected_file(path)
   check(editor.draft.biome_snapshot()==biome and editor.authoring.biome_selector.selected==index and not editor.draft.can_undo(),"file or catalog import restores palette and clears previous history")
   var raw:PackedByteArray=editor.draft.snapshot();var preview:Node=editor.get_node("MapPreview")
   if capture:
    check(root.get_visible_rect().encloses(editor.authoring.biome_selector.get_global_rect()) and root.get_visible_rect().encloses(editor.authoring.test_button.get_global_rect()),"biome and trial controls fit supported UI scale");await shot("biome-editor-"+str(index)+"-"+str(int(factor*100)));await click(preview.open_button)
   else:preview.open_preview()
   deadline=Time.get_ticks_msec()+1200000
   while preview.busy and Time.get_ticks_msec()<deadline:await process_frame
   check(not preview.busy and preview._ray_snapshot==raw,"biome preview retains exact picking terrain")
   var colors:PackedColorArray=preview.terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR];check(colors.has(Biome.top_color(biome)),"actual uploaded preview mesh contains chosen cap palette")
   if capture:await shot("biome-preview-"+str(index)+"-"+str(int(factor*100)));await click(preview.close_button)
   else:preview.close_preview()
   editor.draft.set_title("Biome trial");editor.refresh();var draft:RefCounted=editor.draft
   if capture:await click(editor.authoring.test_button)
   else:editor.authoring.test_map()
   var world:Node=await wait_world();check(world.game_session.active and world.voxels==raw and world.map_biome==biome and world.authored_map.biome==biome,"real trial uses exact terrain with portable biome")
   check(world._snapshot_rotations(false).get("__biome")==biome and manager.save_game(world)==ERR_UNAVAILABLE,"runtime remesh retains palette and trial still isolates ordinary saves")
   if capture:await shot("biome-trial-"+str(index)+"-"+str(int(factor*100)))
   var flow:Node=current_scene.get_node("GameFlowManager");flow.pause_game()
   if capture:await click(flow.get_node("PauseMenu/Center/Card/Content/MainMenu"))
   else:flow.return_to_menu()
   await frames(8);editor=current_scene.get_node("TerrainEditor")
   check(editor.visible and editor.draft==draft and draft.biome_snapshot()==biome and draft.can_undo(),"return restores exact same draft, palette and history")
 if capture:settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor)
 finish()
func finish()->void:
 paused=false;print("%s: biome project workflow (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
