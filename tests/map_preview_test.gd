extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func frames(count:int=4)->void:
 for i in range(count):await process_frame
func wait_preview(preview:Node)->void:
 var deadline:int=Time.get_ticks_msec()+1200000
 while preview.busy and Time.get_ticks_msec()<deadline:await process_frame
 check(not preview.busy and preview.thread==null,"background preview geometry completes cleanly")
func fixture()->Dictionary:
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for x in range(48,57):
  for z in range(48,57):raw[Grid.index_of(Vector3i(x,20,z))]=2
 for x in range(50,55):
  for z in range(50,55):raw[Grid.index_of(Vector3i(x,21,z))]=1
 raw[Grid.index_of(Vector3i(75,20,75))]=3
 var metadata:Dictionary=Draft.blank_definition();metadata.title="Przestrzenny szkic";metadata.crystal=[52,21,52];metadata.trees=[[49,20,49]];metadata.anchors=[[52,20,52]]
 return {"raw":raw,"metadata":metadata}
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor()
 check(editor.has_node("MapPreview"),"editor exposes isolated 3D preview")
 if not editor.has_node("MapPreview"):finish();return
 var preview:Node=editor.get_node("MapPreview");var data:Dictionary=fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
 var revision:int=editor.draft.revision
 check(preview.open_preview()==OK and preview.visible and preview.busy,"preview opens and starts pure geometry worker")
 check(preview.open_preview()==ERR_BUSY,"duplicate geometry jobs are refused while active")
 check(preview.viewport.find_world_3d()!=root.find_world_3d(),"preview owns independent rendering world")
 check(preview.snapshot_revision==revision,"preview records authoring revision")
 var far:=Vector3i(100,30,100);check(editor.draft.apply_cells([{"cell":far,"material":2}]).accepted,"later authoring edit accepted independently")
 await wait_preview(preview)
 var bounds:AABB=preview.terrain.mesh.get_aabb()
 check(bounds.position==Vector3(48,20,48) and bounds.end==Vector3(76,22,76),"background snapshot includes layered terrain and distant island without later edit")
 check(preview.marker_count==3 and preview.markers.multimesh.instance_count==3,"unfinished metadata produces only three non-null marker instances")
 check(preview.terrain.mesh.get_surface_count()==2,"stone/dirt and ore produce actual separate mesh surfaces")
 check(preview.camera.position.distance_to(preview.center)>0 and is_finite(preview.distance),"whole draft obtains finite fitted camera")
 var projected:Rect2;var first:bool=true;var inside:bool=true
 for index:int in range(8):
  var point:Vector2=preview.camera.unproject_position(preview._fit_bounds.get_endpoint(index))
  inside=inside and Rect2(Vector2(-2,-2),Vector2(preview.viewport.size)+Vector2(4,4)).has_point(point)
  if first:projected=Rect2(point,Vector2.ZERO);first=false
  else:projected=projected.expand(point)
 check(inside,"fitted camera contains all eight actual draft bounds corners")
 check(projected.size.x>preview.viewport.size.x*0.55 or projected.size.y>preview.viewport.size.y*0.55,"fit uses viewport aspect and field of view instead of tiny conservative sphere")
 var old_center:Vector3=preview.center;var pan_down:=InputEventMouseButton.new();pan_down.button_index=MOUSE_BUTTON_MIDDLE;pan_down.pressed=true;preview._view_input(pan_down)
 var motion:=InputEventMouseMotion.new();motion.relative=Vector2(40,-20);preview._view_input(motion)
 var pan_up:=InputEventMouseButton.new();pan_up.button_index=MOUSE_BUTTON_MIDDLE;preview._input(pan_up)
 check(preview.center.distance_to(old_center)>0.1 and not preview.panning,"middle drag pans camera target and releases")
 preview.fit_map();check(preview.center.is_equal_approx(old_center),"fit restores terrain center after pan")
 check(editor.draft.material_at(far)==2 and editor.draft.can_undo(),"preview preserves later edit and its history")
 preview.close_preview();check(not preview.visible and editor.visible and preview.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"closing preview preserves editor and stops offscreen rendering")
 check(preview.open_preview()==OK,"reopening builds newest authoring snapshot");await wait_preview(preview)
 check(preview.terrain.mesh.get_aabb().end==Vector3(101,31,101),"reopened preview includes edit made after previous snapshot")
 preview.close_preview();editor.draft.undo();editor.refresh()
 check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata,"read-only preview leaves real Undo and metadata intact")
 var blank:=PackedByteArray();blank.resize(Grid.VOLUME);editor.draft.configure(blank);editor.refresh();check(preview.open_preview()==OK,"empty draft is previewable");await wait_preview(preview)
 check(preview.terrain.mesh.get_surface_count()==0 and preview.marker_count==0 and preview.status.text.contains("pusty"),"empty project has explicit message and no phantom geometry")
 preview.close_preview();editor.draft.configure(data.raw,data.metadata);editor.refresh();check(preview.open_preview()==OK,"new worker starts before scene replacement")
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 check(current_scene.get_node("TerrainEditor").get_node("MapPreview").thread==null,"scene exit joins old worker and new preview starts cleanly")
 finish()
func finish()->void:
 print("%s: authoring 3D preview (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
