extends "res://tests/map_sculpt_test.gd"
func move(preview:Node,point:Vector3)->void:
 var motion:=InputEventMouseMotion.new();motion.position=local_point(preview,point);preview._view_input(motion)
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var data:Dictionary=fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
 var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_preview(preview)
 var feedback:Node=preview.terrain.get_parent().get_node_or_null("BrushFeedback")
 check(feedback!=null,"3D brush exposes visible prospective and staged terrain feedback before committing")
 if feedback==null:preview.close_preview();finish();return
 preview.center=Vector3(52.5,21,52.5);preview.distance=14;preview._update_camera();choose(preview.sculpt_mode,1);choose(preview.volume_brush,0)
 var revision:int=editor.draft.revision;move(preview,Vector3(52.5,22,52.5))
 check(feedback.instance_count==1 and preview._pending.is_empty() and editor.draft.revision==revision and editor.draft.snapshot()==data.raw,"hover previews exact prospective voxel without edits or history")
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=local_point(preview,Vector3(52.5,22,52.5));preview._view_input(down)
 check(feedback.instance_count==1 and editor.draft.snapshot()==data.raw,"held stroke shows pending cells while committed terrain remains unchanged")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up);await wait_stroke(preview)
 check(feedback.instance_count==0 and editor.draft.material_at(Vector3i(52,22,52))==2,"release clears feedback and commits exactly the visible stroke")
 preview._history(false);await wait_stroke(preview)
 for mode:int in [2,3]:
  choose(preview.sculpt_mode,mode);choose(preview.material_selector,2);move(preview,Vector3(52.5,22,52.5))
  check(feedback.instance_count==1 and editor.draft.snapshot()==data.raw,"erase and paint hover preview affected solids without modifying them")
 choose(preview.sculpt_mode,1);choose(preview.volume_brush,2);move(preview,Vector3(52.5,22,52.5))
 check(feedback.instance_count==6,"sphere preview clips existing support and shows only six air changes")
 var motion:=InputEventMouseMotion.new();motion.position=Vector2(-10000,-10000);preview._view_input(motion);check(feedback.instance_count==0,"hover miss removes stale feedback")
 choose(preview.sculpt_mode,4);check(feedback.instance_count==0,"marker mode clears terrain brush feedback")
 var cells:Array=[]
 for z:int in range(64):
  for x:int in range(64):cells.append(Vector3i(x,30,z))
 check(feedback.show_cells(cells,Color(0,1,0,0.3)) and feedback.instance_count==4096,"feedback accepts bounded full pending stroke")
 cells.append(Vector3i(64,30,0));check(not feedback.show_cells(cells,Color(0,1,0,0.3)) and feedback.instance_count==0,"oversized feedback refuses whole buffer without partial display")
 for invalid:Array in [[Vector3i(-1,0,0)],[Vector3.ZERO],[Vector3i(0,0,0),Vector3i(0,0,0)]]:
  check(not feedback.show_cells(invalid,Color(0,1,0,0.3)) and feedback.instance_count==0,"invalid or duplicate feedback cell is rejected atomically")
 check(feedback.get_world_3d()==preview.viewport.find_world_3d() and feedback.get_world_3d()!=root.find_world_3d(),"feedback belongs only to isolated editor render world")
 check(feedback.find_children("*","CollisionObject3D",true,false).is_empty(),"feedback creates no collision bodies or gameplay pick areas")
 check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata,"feedback limits and invalid input never mutate draft")
 feedback.show_cells([Vector3i(52,22,52)],Color(0,1,0,0.3));preview.close_preview();check(feedback.instance_count==0,"closing editor clears visible feedback")
 finish()
