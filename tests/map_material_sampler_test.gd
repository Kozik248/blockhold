extends "res://tests/map_sculpt_test.gd"
func sample(preview:Node,point:Vector3)->void:
 var before:int=preview.editor.selected_material;var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=local_point(preview,point);preview._view_input(down)
 check(preview.editor.selected_material==before,"held material sample waits for release")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up);await frames(2)
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var data:Dictionary=fixture();editor.draft.configure(data.raw,data.metadata);editor.draft.set_title("Historia do zachowania");editor.draft.undo();editor.refresh();var revision:int=editor.draft.revision
 var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_preview(preview)
 check(preview.sculpt_mode.item_count>5 and preview.sculpt_mode.get_item_text(5).contains("Pobierz"),"3D editor can sample an existing terrain material without editing it")
 if preview.sculpt_mode.item_count<=5:preview.close_preview();finish();return
 choose(preview.sculpt_mode,5);preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera()
 await sample(preview,Vector3(52.5,22,52.5))
 check(editor.selected_material==1 and preview.material_selector.selected==0 and editor.material_buttons[1].button_pressed,"sampling displayed dirt synchronizes layer and3D palettes")
 check(not preview.volume_brush.visible and not preview.objects.visible,"sampling has no volume brush or object obstruction")
 preview.center=Vector3(75.5,20,75.5);preview.distance=8;preview._update_camera();await sample(preview,Vector3(75.5,21,75.5))
 check(editor.selected_material==3 and preview.material_selector.selected==2,"sampling a separate ore cell selects its exact material")
 check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata and editor.draft.revision==revision and editor.draft.can_redo(),"repeated material samples preserve terrain metadata revision and Redo")
 check(preview._sample_hit(Vector2(-1,-1))==0 and preview._sample_hit(Vector2(NAN,0))==0,"outside or nonfinite sample coordinates never select a material")
 preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera();editor.draft.apply_cells([{"cell":Vector3i(52,21,52),"material":2}])
 await sample(preview,Vector3(52.5,22,52.5));check(editor.selected_material==1 and editor.draft.material_at(Vector3i(52,21,52))==2,"sampling reads exact displayed snapshot rather than a newer unrendered draft")
 editor.draft.undo();editor.refresh();preview._request_rebuild();await wait_stroke(preview)
 var before:int=editor.selected_material;var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=local_point(preview,Vector3(75.5,21,75.5));preview._view_input(down)
 var cancel:=InputEventAction.new();cancel.action="ui_cancel";cancel.pressed=true;preview._input(cancel)
 check(not preview.visible and editor.visible and editor.selected_material==before and preview._sample_pending==0,"Escape cancels held sample and returns to layer without selecting")
 var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;preview._input(up)
 check(editor.draft.snapshot()==data.raw and editor.draft.can_redo(),"late sample release never consumes shared history")
 finish()
