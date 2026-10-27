extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func design(caption:String,rotation:int=0)->Dictionary:
 return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.LARGE_BLOCK),"rotation":rotation}]}
func _initialize()->void:call_deferred("_run")
func click(tool:Node,button:Button)->void:
 tool.panel.show();tool.scroll.ensure_control_visible(button)
 await process_frame;await process_frame
 var point:=button.get_global_rect().get_center()
 check(tool.scroll.get_global_rect().has_point(point) and not button.disabled,"clicked action visible and enabled")
 root.warp_mouse(point);await process_frame
 var motion:=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;root.push_input(motion,true)
 for pressed:bool in [true,false]:
  var e:=InputEventMouseButton.new();e.position=point;e.global_position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;root.push_input(e,true);await process_frame;await physics_frame;await process_frame
func _run()->void:
 root.size=Vector2i(1280,720)
 var original_cursor:=DisplayServer.mouse_get_position()
 var scene:=F.create(self);current_scene=scene
 var world:=scene.get_node("VoxelWorldManager") as VoxelWorldManager;world.enable_controls=true
 var player:=scene.get_node("PlayerController") as PlayerController
 await process_frame;await process_frame;await physics_frame
 var tool=player.get_node("BlueprintLibraryTool")
 var a:=design("Wieża");var b:=design("Brama");var c:=design("Most")
 tool.designs=[a];tool.load_error=OK;tool.captured=c.entries.duplicate(true);tool.name_edit.text="Most";tool._refresh()
 check(L.write_file([a,b])==OK,"external project exists before actual Save click")
 await click(tool,tool.save_button)
 check(tool.designs==[a,b,c] and L.read_file().get("designs")==[a,b,c],"actual Save preserves externally added project")
 tool.designs=[a,b];tool._refresh();tool.names.select(0);check(L.write_file([b,a,c])==OK,"external reorder before actual Delete click")
 await click(tool,tool.delete_button)
 check(tool.designs==[b,c] and L.read_file().get("designs")==[b,c],"actual Delete removes selected identity after reorder")
 tool.designs=[a,b];tool._refresh();tool.names.select(0);var changed:=design("Wieża",1);check(L.write_file([changed,b,c])==OK,"external replacement before Delete")
 var bytes:=FileAccess.get_file_as_bytes(L.PATH);await click(tool,tool.delete_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and tool.designs==[changed,b,c],"actual Delete conflict preserves replacement and refreshes list")
 check(tool.details.text.contains("Wybierz ponownie"),"conflict explains next action")
 await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("res://output/blueprint-stale-conflict.png")
 tool.captured=c.entries.duplicate(true);tool.name_edit.text="Nowy";tool._refresh()
 var file:=FileAccess.open(L.PATH,FileAccess.WRITE);file.store_string("{broken-external-library");file.close();bytes=FileAccess.get_file_as_bytes(L.PATH)
 await click(tool,tool.save_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and tool.captured==c.entries,"actual Save preserves corrupt file and captured design")
 check(tool.load_error!=OK and tool.save_button.disabled and tool.delete_button.disabled and tool.import_button.disabled,"corruption locks all library writes")
 check(tool.details.text.contains("Plik zachowano"),"corruption explanation visible")
 await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("res://output/blueprint-stale-corrupt.png")

 # Test-owned recovery bytes must survive a failed real Save and permit retry only after explicit cleanup.
 check(L.write_file([a,b])==OK,"valid library restored before recovery fixture")
 tool.designs=[a,b];tool.load_error=OK;tool.captured=c.entries.duplicate(true);tool.name_edit.text="Nowy";tool._refresh()
 file=FileAccess.open(L.PATH+".tmp",FileAccess.WRITE);file.store_string("test-owned recovery");file.close();bytes=FileAccess.get_file_as_bytes(L.PATH)
 await click(tool,tool.save_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and FileAccess.get_file_as_string(L.PATH+".tmp")=="test-owned recovery","actual Save preserves library and preexisting recovery bytes")
 check(tool.captured==c.entries and not tool.save_button.disabled,"failed write retains captured layout and retry action")
 check(tool.details.text.contains("Układ pozostaje"),"write failure explains that captured layout remains")
 tool.scroll.ensure_control_visible(tool.details);await process_frame;await process_frame
 await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("res://output/blueprint-recovery-blocked.png")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH+".tmp"))
 await click(tool,tool.save_button)
 check(L.read_file().get("designs",[]).size()==3 and tool.captured.is_empty() and not FileAccess.file_exists(L.PATH+".tmp"),"actual retry after explicit test-owned recovery cleanup succeeds")

 scene.queue_free();await process_frame;await process_frame;DisplayServer.warp_mouse(original_cursor)
 print("%s: stale library input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
