extends "res://tests/map_preview_test.gd"
const Project=preload("res://scripts/system/map_project.gd")
func choose(control:OptionButton,index:int)->void:control.select(index);control.item_selected.emit(index)
func local_point(preview:Node,point:Vector3)->Vector2:return preview.camera.unproject_position(point)*preview.surface.size/Vector2(preview.viewport.size)
func wait_stroke(preview:Node)->void:
 var deadline:int=Time.get_ticks_msec()+1200000
 while (preview.busy or preview._rebuild_requested) and Time.get_ticks_msec()<deadline:await process_frame
 check(not preview.busy and not preview._rebuild_requested,"completed strokes and coalesced geometry rebuild finish in order")
 for i in range(2):await physics_frame
func sculpt(preview:Node,point:Vector3)->void:
 var before:PackedByteArray=preview.editor.draft.snapshot()
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=local_point(preview,point);preview._view_input(down)
 for i in range(2):await physics_frame
 check(preview._last_cell.x>=0,"held gesture resolves camera ray against exact displayed voxel snapshot")
 check(preview.editor.draft.snapshot()==before,"3D stroke stages edits without mutating draft while held")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up)
 await wait_stroke(preview)
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var data:Dictionary=fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
 var preview:Node=editor.get_node("MapPreview");check(preview.open_preview()==OK,"3D sculpt view opens");await wait_preview(preview)
 for i in range(2):await physics_frame
 check(preview.terrain.get_world_3d()==preview.viewport.find_world_3d() and preview.viewport.find_world_3d()!=root.find_world_3d(),"authoring view uses actual independent rendering world")
 check(preview._ray_snapshot==data.raw,"picking owns exact immutable displayed terrain snapshot")
 choose(preview.sculpt_mode,1);choose(preview.volume_brush,0)
 var pose:Vector3=preview.camera.position
 await sculpt(preview,Vector3(52.5,22,52.5))
 check(editor.draft.material_at(Vector3i(52,22,52))==2 and editor.draft.snapshot().count(2)==data.raw.count(2)+1,"add places exactly one voxel outside actual hit face")
 check(preview.camera.position.is_equal_approx(pose),"sculpt rebuild preserves current camera pose")
 preview._history(false);await wait_preview(preview);check(editor.draft.snapshot()==data.raw,"3D Undo uses same atomic draft ledger")
 preview._history(true);await wait_preview(preview);check(editor.draft.material_at(Vector3i(52,22,52))==2,"3D Redo restores volume")
 preview._history(false);await wait_preview(preview)
 for i in range(2):await physics_frame
 choose(preview.volume_brush,2);choose(preview.sculpt_mode,1);await sculpt(preview,Vector3(52.5,22,52.5))
 check(editor.draft.snapshot().count(2)==data.raw.count(2)+6 and editor.draft.material_at(Vector3i(52,21,52))==1,"sphere adds six air cells while preserving existing dirt below")
 preview._history(false);await wait_preview(preview)
 for i in range(2):await physics_frame
 choose(preview.volume_brush,0);choose(preview.sculpt_mode,3);choose(preview.material_selector,2);await sculpt(preview,Vector3(52.5,22,52.5))
 check(editor.draft.material_at(Vector3i(52,21,52))==3 and editor.draft.snapshot().count(3)==data.raw.count(3)+1,"paint changes actual hit voxel without adding air cells")
 preview._history(false);await wait_preview(preview)
 for i in range(2):await physics_frame
 choose(preview.sculpt_mode,2);await sculpt(preview,Vector3(52.5,22,52.5))
 check(editor.draft.material_at(Vector3i(52,21,52))==0 and editor.draft.material_at(Vector3i(52,20,52))==2,"erase removes selected surface voxel and preserves lower floor")
 preview.close_preview();editor.undo_button.pressed.emit();check(editor.draft.snapshot()==data.raw,"layer-view Undo reverses last 3D operation")
 editor.redo_button.pressed.emit();check(editor.draft.material_at(Vector3i(52,21,52))==0,"layer-view Redo reapplies 3D operation")
 editor.undo_button.pressed.emit();check(editor.draft.definition_snapshot()==data.metadata,"3D terrain history preserves all marker metadata")
 editor.material_buttons[0].button_pressed=true;editor._select(0);preview.open_preview();await wait_preview(preview);choose(preview.sculpt_mode,1)
 check(editor.selected_material!=0,"adding after layer eraser chooses displayed solid material")
 preview._stroke_material=2;choose(preview.volume_brush,5);choose(preview.sculpt_mode,1)
 var unchanged:PackedByteArray=editor.draft.snapshot()
 for x:int in range(4,124):preview._append_target(Vector3i(x,40,64))
 check(preview._stroke_overflow and preview._pending.is_empty(),"oversized 3D gesture drops bounded preview buffer before allocation grows")
 preview._commit_pending();check(editor.draft.snapshot()==unchanged and preview.status.text.contains("zbyt duże"),"oversized 3D gesture refuses whole action without partial edits")
 var encoded:Dictionary=Project.make(editor.draft.snapshot(),editor.draft.definition_snapshot());var decoded:Dictionary=Project.decode(encoded)
 check(decoded.error==OK and decoded.terrain==data.raw and decoded.definition==data.metadata,"sculpted/undone draft remains portable through existing project format")
 choose(preview.volume_brush,0);choose(preview.material_selector,1);choose(preview.sculpt_mode,1)
 for i in range(2):await physics_frame
 for x:int in [51,53]:
  var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=local_point(preview,Vector3(x+0.5,22,52.5));preview._view_input(down)
  var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up)
 await wait_stroke(preview)
 check(editor.draft.material_at(Vector3i(51,22,52))==2 and editor.draft.material_at(Vector3i(53,22,52))==2 and editor.draft.snapshot().count(2)==data.raw.count(2)+2,"two complete clicks before next physics step retain both distinct strokes")
 preview._history(false);await wait_preview(preview)
 check(editor.draft.material_at(Vector3i(51,22,52))==2 and editor.draft.material_at(Vector3i(53,22,52))==0,"first Undo removes only later rapid stroke")
 preview._history(false);await wait_preview(preview);check(editor.draft.snapshot()==data.raw,"second Undo removes earlier rapid stroke")
 preview.close_preview();finish()
