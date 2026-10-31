extends "res://tests/map_sculpt_test.gd"
func key(code:Key,shift:bool=false)->InputEventKey:
 var event:=InputEventKey.new();event.keycode=code;event.pressed=true;event.ctrl_pressed=true;event.shift_pressed=shift;return event
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var data:Dictionary=fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
 check(editor.has_method("_history_shortcut"),"map editor supports shared Undo/Redo keyboard shortcuts")
 if not editor.has_method("_history_shortcut"):finish();return
 editor.undo_button.grab_focus();editor.draft.apply_cells([{"cell":Vector3i(60,20,60),"material":2}]);var edited:PackedByteArray=editor.draft.snapshot()
 check(editor._history_shortcut(key(KEY_Z)) and editor.draft.snapshot()==data.raw,"Ctrl+Z undoes the layer stroke")
 check(editor._history_shortcut(key(KEY_Y)) and editor.draft.snapshot()==edited,"Ctrl+Y restores the layer stroke")
 editor._history_shortcut(key(KEY_Z));check(editor._history_shortcut(key(KEY_Z,true)) and editor.draft.snapshot()==edited,"Ctrl+Shift+Z restores the shared stroke")
 for field:String in ["pressed","ctrl_pressed"]:
  var event:InputEventKey=key(KEY_Z);event.set(field,false);check(not editor._history_shortcut(event) and editor.draft.snapshot()==edited,"release or plain key never changes map history")
 for field:String in ["echo","alt_pressed","meta_pressed"]:
  var event:InputEventKey=key(KEY_Z);event.set(field,true);check(not editor._history_shortcut(event) and editor.draft.snapshot()==edited,"repeat or extra modifier never changes map history")
 editor.authoring.name_input.grab_focus();await frames(2)
 check(not editor._history_shortcut(key(KEY_Z)) and editor.draft.snapshot()==edited,"text-field Undo is reserved for text editing")
 editor.undo_button.grab_focus();var files:Node=editor.get_node("TerrainFileTool");files.active=true
 check(not editor._history_shortcut(key(KEY_Z)) and editor.draft.snapshot()==edited,"file operation blocks map shortcut")
 files.cancel();var browser:Node=editor.get_node("MapProjectBrowser");browser.show()
 check(not editor._history_shortcut(key(KEY_Z)) and editor.draft.snapshot()==edited,"project browser blocks underlying map shortcut")
 browser.hide();var preview:Node=editor.get_node("MapPreview");preview.open_preview();await wait_preview(preview);preview.undo_button.grab_focus()
 check(editor._history_shortcut(key(KEY_Z)),"3D uses shared Undo shortcut");await wait_stroke(preview)
 check(editor.draft.snapshot()==data.raw and preview._ray_snapshot==data.raw,"3D Undo refreshes displayed/pick snapshot")
 check(editor._history_shortcut(key(KEY_Z,true)),"3D uses shared Redo shortcut");await wait_stroke(preview)
 check(editor.draft.snapshot()==edited and preview._ray_snapshot==edited,"3D Redo refreshes displayed/pick snapshot")
 preview.busy=true;check(not editor._history_shortcut(key(KEY_Z)) and editor.draft.snapshot()==edited,"busy rebuild prevents duplicate history requests");preview.busy=false
 preview.close_preview();editor.close_editor();check(not editor._history_shortcut(key(KEY_Z)),"hidden editor never changes map history")
 finish()
