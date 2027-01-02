extends "res://tests/editor_playtest_test.gd"
const Project=preload("res://scripts/system/map_project.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
func frames(count:int)->void:
 for i:int in range(count):await process_frame
func wait_generator(tool:Node,started_frame:int)->void:
 # A native click already pumps several frames and may finish cancellation.
 var deadline:int=Time.get_ticks_msec()+1200000
 while tool.busy and Time.get_ticks_msec()<deadline:await process_frame
 check(not tool.busy and Engine.get_process_frames()>started_frame,"private generation completes asynchronously while the scene continues processing frames")
func previous_project(editor:Node)->Dictionary:
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);raw[Grid.index_of(Vector3i(52,20,52))]=2;editor.draft.configure(raw,Draft.blank_definition(),{"mode":1,"profile":"training.v1"},"winter.v1");editor.draft.set_title("Poprzedni projekt");editor.draft.undo();editor.refresh()
 return {"terrain":editor.draft.snapshot(),"definition":editor.draft.definition_snapshot(),"rules":editor.draft.playtest_rules_snapshot(),"biome":editor.draft.biome_snapshot(),"revision":editor.draft.revision,"undo":editor.draft.can_undo(),"redo":editor.draft.can_redo()}
func unchanged(editor:Node,old:Dictionary)->bool:return editor.draft.snapshot()==old.terrain and editor.draft.definition_snapshot()==old.definition and editor.draft.playtest_rules_snapshot()==old.rules and editor.draft.biome_snapshot()==old.biome and editor.draft.revision==old.revision and editor.draft.can_undo()==old.undo and editor.draft.can_redo()==old.redo
func request(tool:Node)->void:
 if capture:await click(tool.button)
 else:tool.request_generation()
func confirm(tool:Node)->void:
 if capture:await click(tool.confirmation.get_ok_button())
 else:tool._confirm()
func run()->void:
 root.size=Vector2i(1280,720);var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings();var cursor:Vector2i=DisplayServer.mouse_get_position() if capture else Vector2i.ZERO
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var factors:Array=[0.75,1.0,1.25,1.5] if capture else [1.0]
 for factor:float in factors:
  if capture:
   var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false);await frames(4)
  var menu:Node=current_scene;var editor:Node=menu.get_node("TerrainEditor");editor.open_editor();check(editor.has_node("MapProjectGenerator"),"editor exposes procedural project authoring without starting a match")
  if not editor.has_node("MapProjectGenerator"):finish();return
  var tool:Node=editor.get_node("MapProjectGenerator");var old:Dictionary=previous_project(editor);menu._seed_input.text="-3";menu._layout.select(1);await request(tool)
  check(not tool.confirmation.visible and not tool.busy and unchanged(editor,old),"invalid menu seed cannot replace or start generation")
  menu._seed_input.text="";await request(tool);check(tool.confirmation.visible and tool.pending.seed>=1 and tool.pending.seed<=2147483647 and tool.confirmation.dialog_text.contains(str(tool.pending.seed)),"blank seed is resolved and displayed before confirmation")
  if capture:await click(tool.confirmation.get_cancel_button())
  else:tool._dismiss()
  check(not tool.confirmation.visible and tool.pending.is_empty() and unchanged(editor,old) and menu._seed_input.text.is_empty(),"declined confirmation preserves complete draft, Redo and ordinary menu seed")
  menu._seed_input.text="12345";await request(tool);await confirm(tool)
  check(tool.busy and tool.visible,"confirmed generation shows a modal progress view")
  if not tool.busy or not tool.visible:finish();return
  var started_frame:=Engine.get_process_frames()
  if capture:await click(tool.cancel_button)
  else:tool.cancel_generation()
  await wait_generator(tool,started_frame);check(unchanged(editor,old) and editor.visible and not tool.visible,"canceled worker preserves source, rules, revision and existing history")
  if not capture:
   await request(tool);tool._confirm();started_frame=Engine.get_process_frames();editor.draft.set_title("Nowsza zmiana");var revision:int=editor.draft.revision;await wait_generator(tool,started_frame)
   check(editor.draft.definition_snapshot().title=="Nowsza zmiana" and editor.draft.revision==revision and editor.draft.snapshot()==old.terrain,"stale successful worker cannot overwrite newer draft changes")
   old=previous_project(editor)
  await request(tool);check(tool.pending.seed==12345 and tool.pending.layout=="archipelago.v1","confirmation freezes exact current supported generator configuration")
  if capture:
   var controls:Array=[tool.confirmation.get_ok_button(),tool.confirmation.get_cancel_button()]
   for control:Control in controls:check(tool.confirmation.get_visible_rect().encloses(control.get_global_rect()),"confirmation actions fit supported UI scale")
   await shot("map-generate-confirm-"+str(int(factor*100)))
  menu._seed_input.text="424242";menu._layout.select(2);await confirm(tool)
  started_frame=Engine.get_process_frames()
  var key:=InputEventKey.new();key.pressed=true;key.ctrl_pressed=true;key.keycode=KEY_Z;check(not editor._history_shortcut(key) and unchanged(editor,old),"modal generation protects prior history from shortcuts")
  if capture:await shot("map-generate-progress-"+str(int(factor*100)))
  await wait_generator(tool,started_frame)
  var raw:PackedByteArray=editor.draft.snapshot();var metadata:Dictionary=editor.draft.definition_snapshot()
  check(Definition.inspect(raw,metadata).valid and metadata.title.contains("12345") and metadata.anchors.size()>=5,"successful frozen archipelago replaces draft with complete terrain and markers")
  if not Definition.inspect(raw,metadata).valid:finish();return
  check(editor.draft.biome_snapshot()=="summer.v1" and editor.draft.playtest_rules_snapshot()==null and not editor.draft.can_undo() and not editor.draft.can_redo(),"new generated project clears prior explicit override and old history")
  check(menu._seed_input.text=="424242" and menu._layout.selected==2 and editor.layer.value==metadata.crystal[1],"frozen generation neither rewrites newer ordinary menu settings nor hides starting layer")
  if capture:check(root.get_visible_rect().encloses(tool.button.get_global_rect()),"generation entry button fits supported UI scale");await shot("map-generated-editor-"+str(int(factor*100)))
  var files:Node=editor.get_node("TerrainFileTool");var path:String=ProjectSettings.globalize_path("res://output/generated-project-"+str(int(factor*100))+".json");files.open_picker(true);files.selected_file(path)
  editor.draft.configure(old.terrain,old.definition,old.rules);editor.refresh();files.open_picker(false);files.selected_file(path)
  check(editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==metadata and editor.draft.playtest_rules_snapshot()==null,"ordinary portable project file callbacks preserve all generated terrain and markers")
  if capture:
   var preview:Node=editor.get_node("MapPreview");await click(preview.open_button);var deadline:int=Time.get_ticks_msec()+1200000
   while preview.busy and Time.get_ticks_msec()<deadline:await process_frame
   check(not preview.busy and preview._ray_snapshot==raw and preview.marker_count>0,"generated source renders exact complete private terrain and markers in3D")
   await shot("map-generated-preview-"+str(int(factor*100)));await click(preview.close_button)
  editor.draft.set_title("Archipelag gotowy do próby");editor.refresh();metadata=editor.draft.definition_snapshot();var draft:RefCounted=editor.draft;var manager:Node=root.get_node("SaveManager");var slot:int=manager.active_slot
  if capture:await click(editor.authoring.test_button)
  else:editor.authoring.test_map()
  var world:Node=await wait_world();check(world.game_session.active and world.voxels==raw and world.get_workers().size()==4,"real generated-project trial starts from exact exported bytes and four authored civilians")
  if not world.game_session.active:finish();return
  check(manager.save_game(world)==ERR_UNAVAILABLE and manager.active_slot==slot,"generated trial cannot overwrite ordinary save slots")
  var flow:Node=current_scene.get_node("GameFlowManager");flow.pause_game()
  if capture:await click(flow.get_node("PauseMenu/Center/Card/Content/MainMenu"))
  else:flow.return_to_menu()
  await frames(8);menu=current_scene;editor=menu.get_node("TerrainEditor")
  check(editor.visible and editor.draft==draft and draft.snapshot()==raw and draft.definition_snapshot()==metadata and draft.can_undo() and draft.playtest_rules_snapshot()==null,"return preserves exact generated project and new authoring history")
  check(menu._seed_input.text=="424242" and menu._layout.selected==2,"trial return preserves ordinary menu settings independently of generated source")
 if capture:settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor)
 finish()
func finish()->void:
 paused=false;print("%s: generated project workflow (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
