extends "res://tests/map_sculpt_test.gd"
static func model_fixture()->Dictionary:
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for x:int in range(48,57):
  for z:int in range(48,57):raw[Grid.index_of(Vector3i(x,20,z))]=2
 var data:Dictionary=Draft.blank_definition();data.title="Modele projektu";data.crystal=[52,20,52];data.spawns=[[50,20,52],[54,20,52],[52,20,50],[52,20,54]];data.trees=[[49,20,49]];data.fiber_plants=[[55,20,49]];data.anchors=[[52,20,52]];data.enemy_spawn=[55,20,55]
 return {"raw":raw,"metadata":data}
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var data:Dictionary=model_fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
 var before_groups:int=get_nodes_in_group("voxel_trees").size();var revision:int=editor.draft.revision
 var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_preview(preview)
 var objects:Node=preview.terrain.get_parent().get_node_or_null("MapObjectPreview")
 check(objects!=null,"orbit view can preview existing Blockhold tree, fiber, crystal and civilian art without gameplay entities")
 if objects==null:preview.close_preview();finish();return
 check(objects.object_count==7 and objects.mesh_instance_count==18 and objects.get_child_count()==12,"seven authored objects share twelve mesh groups and eighteen mesh instances")
 check(objects.visible and preview.model_toggle.button_pressed and not preview.model_toggle.disabled,"orbit defaults to visible object art with explicit toggle")
 check(get_nodes_in_group("voxel_trees").size()==before_groups and objects.find_children("*","CollisionObject3D",true,false).is_empty(),"preview art creates neither resource entities nor physics/pick objects")
 for child:Node in objects.get_children():check(child is MultiMeshInstance3D and child.get_script()==null,"object rendering contains only inert mesh groups")
 check(objects.get_world_3d()==preview.viewport.find_world_3d() and objects.get_world_3d()!=root.find_world_3d(),"object art stays inside private authoring render world")
 check(objects.has_bounds and objects.bounds.end.y>23.8 and preview._fit_bounds.encloses(objects.bounds),"camera bounds include full tree crowns and object extents")
 check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata and editor.draft.revision==revision,"object preview never alters terrain, marker metadata or history")
 check(preview.markers.multimesh.visible_instance_count==2 and preview._annotation_count==2,"object art hides redundant pins while keeping anchor and enemy-entry annotations")
 preview.model_toggle.button_pressed=false;check(not objects.visible and preview.marker_count==9,"toggle hides object art without losing marker pins")
 check(preview.markers.multimesh.visible_instance_count==-1,"hiding object art restores every metadata pin")
 preview.model_toggle.button_pressed=true;choose(preview.sculpt_mode,4);check(not objects.visible and preview.model_toggle.disabled,"editing uses unobscured pins and disables orbit-only object art")
 choose(preview.sculpt_mode,0);check(objects.visible and not preview.model_toggle.disabled,"returning to orbit restores selected art visibility")
 editor.draft.set_marker("enemy_spawn",Vector3i(100,30,100));editor.refresh();preview._request_rebuild();await wait_stroke(preview)
 check(preview._fit_bounds.end.x>=100.5 and preview._fit_bounds.end.z>=100.5 and preview._fit_bounds.end.y>32.0,"logical marker snapshot includes distant annotation in fit without renderer readback")
 preview._history(false);await wait_stroke(preview);check(editor.draft.definition_snapshot()==data.metadata,"distant annotation Undo restores exact fixture metadata")
 var original_mesh:Mesh=objects._prototypes("trees")[0].mesh;var found:bool=false
 for child:MultiMeshInstance3D in objects.get_children():
  if child.multimesh.mesh==original_mesh:found=true
 check(found,"tree preview shares actual existing scene mesh resources instead of duplicating art")
 editor.draft.set_marker("trees",Vector3i(55,20,55));editor.refresh();preview._request_rebuild();await wait_stroke(preview);check(objects.object_count==8 and objects.mesh_instance_count==20,"shared metadata edit rebuilds only inert object instances at new positions")
 preview._history(false);await wait_stroke(preview);check(objects.object_count==7,"shared Undo restores preview object counts")
 var empty:=PackedByteArray();empty.resize(Grid.VOLUME);editor.draft.configure(empty);editor.refresh();preview.close_preview();preview.open_preview();await wait_preview(preview)
 check(objects.object_count==0 and objects.get_child_count()==0 and not objects.has_bounds,"empty draft releases object groups and has no phantom models")
 preview.close_preview();finish()
