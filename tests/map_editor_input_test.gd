extends "res://tests/terrain_editor_input_test.gd"
const Project=preload("res://scripts/system/map_project.gd")
const MapDraft=preload("res://scripts/system/map_draft.gd")
const Terrain=preload("res://scripts/system/terrain_document.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var editor:Node
var tools:Node
var files:Node
func click(control:Control)->void:
 if menu.get_node("Center/Card").is_ancestor_of(control):menu.get_node("Center/Card").ensure_control_visible(control)
 for i in range(3):await process_frame
 root.grab_focus();control.get_window().grab_focus();await process_frame
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center())
 Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 for i in range(3):await process_frame
func key(view:Viewport,code:Key,ctrl:bool=false,unicode:int=0)->void:
 var target:Dictionary=Native.route(view)
 for pressed:bool in [true,false]:Native.key(target,code,pressed,ctrl,unicode);await process_frame
func text(line:LineEdit,value:String)->void:
 await click(line);await key(line.get_viewport(),KEY_A,true)
 for letter:String in value:await key(line.get_viewport(),letter.to_upper().unicode_at(0) as Key,false,letter.unicode_at(0))
 await key(line.get_viewport(),KEY_ENTER)
 for i in range(3):await process_frame
func choose(filename:String)->void:
 var line:LineEdit=files.dialog.get_line_edit();await click(line);await key(line.get_viewport(),KEY_A,true)
 for letter:String in filename:await key(line.get_viewport(),letter.to_upper().unicode_at(0) as Key,false,letter.unicode_at(0))
 check(line.text==filename,"native project filename typing is exact")
 if files.dialog.file_mode==FileDialog.FILE_MODE_OPEN_FILE:await key(line.get_viewport(),KEY_ENTER)
 else:await click(files.dialog.get_ok_button())
 for i in range(3):await process_frame
func select_tool(index:int)->void:
 await click(tools.selector)
 var popup:PopupMenu=tools.selector.get_popup()
 check(popup.visible,"native authoring selector click opens popup")
 var steps:int=0
 while popup.get_focused_item()!=index and steps<=popup.item_count:
  await key(popup,KEY_DOWN);steps+=1
 print("MAP_TOOL_POPUP wanted=",index," focused=",popup.get_focused_item()," steps=",steps)
 await key(popup,KEY_ENTER)
 check(tools.selector.selected==index,"native option popup selects exact authoring tool")
func cell(x:int,z:int)->void:
 var rect:Rect2=editor.canvas.get_global_rect();var point:Vector2=rect.position+rect.size*Vector2((x-float(editor.origin_x.value)+0.5)/32.0,(z-float(editor.origin_z.value)+0.5)/32.0)
 var target:Dictionary=Native.route(editor.canvas.get_viewport(),point);Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 for i in range(3):await process_frame
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var original:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i in range(6):await process_frame
 menu=current_scene;editor=menu.get_node("TerrainEditor");tools=editor.get_node_or_null("MapEditorTools");files=editor.get_node("TerrainFileTool")
 check(tools!=null,"ordinary editor exposes native map metadata tools")
 if tools==null:finish();return
 var folder:String=ProjectSettings.globalize_path("res://output");files.dialog.current_dir=folder;menu._seed_input.text="42"
 for factor:float in [0.75,1.0,1.25,1.5]:
  diagnostic_scale=factor
  var values:Dictionary=original.duplicate(true);values.ui_scale=factor;values.window_mode=2;values.resolution=Vector2i(1280,720)
  check(settings.apply_settings(values,false)==OK,"supported full map editor scale applies")
  var blank:=PackedByteArray();blank.resize(Grid.VOLUME);editor.draft.configure(blank);editor.refresh()
  await click(editor.open_button)
  for control:Control in [tools.selector,tools.name_input,files.save_button,files.load_button,editor.close_button]:check(root.get_visible_rect().encloses(control.get_global_rect()),"metadata and file controls fit supported viewport")
  await text(tools.name_input,"Mapa "+str(int(factor*100)))
  check(editor.draft.definition_snapshot().title=="Mapa "+str(int(factor*100)),"native title typing commits to map project")
  await select_tool(0);await stroke(editor.canvas)
  await select_tool(1);await cell(50,50)
  await select_tool(2);await cell(51,50)
  await select_tool(6);await cell(52,50)
  var metadata:Dictionary=editor.draft.definition_snapshot()
  check(metadata.crystal==[50,20,50] and metadata.spawns[0]==[51,20,50] and metadata.trees==[[52,20,50]],"native marker choices edit exact crystal/start/tree cells")
  check(editor.draft.material_at(Vector3i(50,20,50))==2 and editor.draft.material_at(Vector3i(51,20,50))==2 and editor.draft.material_at(Vector3i(52,20,50))==0,"marker placement never paints terrain")
  for i in range(4):await click(editor.undo_button)
  check(editor.draft.material_at(Vector3i(50,20,50))==0 and editor.draft.definition_snapshot().crystal==null and editor.draft.definition_snapshot().spawns[0]==null and editor.draft.definition_snapshot().trees.is_empty(),"four native Undo actions reverse markers then preceding terrain")
  for i in range(4):await click(editor.redo_button)
  check(editor.draft.definition_snapshot()==metadata and editor.draft.material_at(Vector3i(50,20,50))==2,"native Redo restores mixed full map history")
  await select_tool(10);await cell(52,50)
  check(editor.draft.definition_snapshot().trees.is_empty() and editor.draft.material_at(Vector3i(50,20,50))==2,"native marker eraser leaves voxel stroke intact")
  await click(editor.undo_button)
  check(editor.draft.definition_snapshot()==metadata,"one native Undo restores erased metadata")
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/map-editor-markers-"+str(int(factor*100))+".png")==OK,"actual marker overlay image saved")
  var filename:String="native-project-"+str(int(factor*100))+".json"
  await click(files.save_button);await choose(filename)
  var saved:Dictionary=Project.read_file(folder+"/"+filename)
  check(saved.error==OK and saved.definition==metadata and saved.terrain==editor.draft.snapshot(),"native Save preserves complete unfinished map metadata and terrain")
  await cell(50,50)
  await click(files.load_button);await choose(filename)
  check(editor.draft.definition_snapshot()==metadata and not editor.draft.can_undo() and tools.name_input.text==metadata.title,"native Load restores metadata/title and resets old history")
  await click(editor.close_button)
  check(menu._seed_input.text=="42" and menu._center.visible,"map authoring preserves ordinary new-game seed")
 var legacy_raw:=PackedByteArray();legacy_raw.resize(Grid.VOLUME);legacy_raw[0]=1
 check(Terrain.write_file(legacy_raw,folder+"/old-terrain.json")==OK,"actual previous terrain file fixture prepared")
 await click(editor.open_button);await click(files.load_button);await choose("old-terrain.json")
 check(editor.draft.snapshot()==legacy_raw and editor.draft.definition_snapshot()==MapDraft.blank_definition(),"native legacy terrain import starts explicit blank metadata")
 settings.apply_settings(original,false);DisplayServer.warp_mouse(cursor)
 finish()
func finish()->void:
 print("%s: full map editor native input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
