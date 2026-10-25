extends "res://tests/fiber_production_physics_test.gd"
func ui_click(button:Control, viewport:Viewport) -> void:
 # Keyboard focus uses the real parent ScrollContainer follow_focus policy.
 button.grab_focus()
 for frame in range(4):await process_frame
 check(viewport.get_visible_rect().encloses(button.get_global_rect()),"focused save action is inside actual viewport before real click")
 var ancestor := button.get_parent()
 while ancestor != null:
  # A CanvasLayer modal has its own canvas and escapes the row scroll clip.
  if ancestor is CanvasLayer:break
  if ancestor is ScrollContainer:
   # A scale change may move a button which already owns focus. Reveal it
   # through the real scroll container before testing its mouse interaction.
   ancestor.ensure_control_visible(button)
   for frame in range(4):await process_frame
   check(ancestor.get_global_rect().has_point(button.get_global_rect().get_center()) and ancestor.get_global_rect().grow(1.0).encloses(button.get_global_rect()),"real click center is inside scroll clip; bounds allow integer-scroll rounding below one logical pixel")
   break
  ancestor = ancestor.get_parent()
 var point := button.get_global_rect().get_center()
 var move := InputEventMouseMotion.new()
 move.position = point
 viewport.push_input(move,true)
 for pressed in [true,false]:
  var event := InputEventMouseButton.new()
  event.position = point
  event.button_index = MOUSE_BUTTON_LEFT
  event.pressed = pressed
  viewport.push_input(event,true)
  await process_frame
 for frame in range(3):await process_frame
func exercise(row:Node, manager:Node) -> void:
 for scale_value in [0.75,1.0,1.25,1.5]:
  var settings := root.get_node("SettingsManager")
  var values:Dictionary = settings.get_settings()
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK,"settings apply each supported UI scale")
  row.slot_option.select(2)
  row.slot_option.item_selected.emit(2)
  for frame in range(3):await process_frame
  await ui_click(row.details_button,root)
  check(row.details_dialog.visible and row.name_input.editable and row.details_label.text.contains("Sprawdzony zapis"),"real Details click opens validated selected checkpoint")
  check(root.get_visible_rect().encloses(row.details_dialog.get_global_rect()),"slot details fit actual viewport at every scale " + str(scale_value) + " view=" + str(root.get_visible_rect()) + " panel=" + str(row.details_dialog.get_global_rect()))
  row.name_input.text = "Zamek nad rzeką "+str(scale_value)
  await ui_click(row.details_confirm,root)
  check(not row.details_dialog.visible and manager.get_slot_name(2) == "Zamek nad rzeką "+str(scale_value) and row.slot_option.get_item_text(2) == manager.get_slot_name(2),"real confirm click persists entered fixture name and refreshes selected label")
 row.open_details()
 for frame in range(3):await process_frame
 var was_paused := paused
 for pressed in [true,false]:
  var key := InputEventKey.new()
  key.keycode = KEY_ESCAPE
  key.pressed = pressed
  root.push_input(key,true)
  await process_frame
 check(not row.details_dialog.visible and paused == was_paused,"real Escape closes only slot information and preserves current pause state")
 check(manager.set_slot_name(2,"Ż".repeat(48)) == OK,"long valid Polish label is supported")
 for frame in range(3):await process_frame
 row.details_button.grab_focus()
 for frame in range(4):await process_frame
 check(root.get_visible_rect().encloses(row.get_global_rect()) and row.get_global_rect().encloses(row.details_button.get_global_rect()),"long label cannot push slot actions outside menu")
 row.slot_option.select(0)
 row.slot_option.item_selected.emit(0)
 await ui_click(row.details_button,root)
 check(row.details_dialog.visible and not row.name_input.editable and row.details_confirm.text == "Zamknij","autosave information remains read-only")
 await ui_click(row.details_confirm,root)
func run() -> void:
 root.size = Vector2i(1280,720)
 var scene := Fixture.create(self)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var manager := root.get_node("SaveManager")
 manager.select_slot(2)
 check(manager.save_game(world) == OK,"actual checkpoint exists before slot UI interactions")
 var original_bytes := FileAccess.get_file_as_bytes(manager.slot_path(2))
 var flow := scene.get_node("GameFlowManager")
 check(flow.pause_game(),"normal pause exposes save controls")
 for frame in range(3):await process_frame
 await exercise(flow.save_options,manager)
 check(paused and FileAccess.get_file_as_bytes(manager.slot_path(2)) == original_bytes,"renaming and inspection preserve paused world and original checkpoint bytes")
 paused = false
 current_scene = null
 scene.free()
 await change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(3):await process_frame
 await exercise(current_scene.save_options,manager)
 check(FileAccess.get_file_as_bytes(manager.slot_path(2)) == original_bytes,"title-screen inspection also never rewrites checkpoint")
 current_scene.save_options.slot_option.select(2)
 current_scene.save_options.slot_option.item_selected.emit(2)
 await ui_click(current_scene.save_options.details_button,root)
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/save-slot-details.png") == OK,"GPU captures real slot information dialog")
 print("%s: save slot details UI (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
