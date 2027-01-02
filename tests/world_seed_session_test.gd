extends SceneTree
const Flow = preload("res://scripts/system/game_flow_manager.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(value:bool,text:String) -> void:
 checks += 1
 if not value:failures += 1;printerr("FAIL: "+text)
func wait_world() -> Node:
 for frame in range(3):await process_frame
 var world := current_scene.get_node("VoxelWorldManager")
 var deadline := Time.get_ticks_msec()+1200000
 while (world.is_world_generating() or world.is_world_loading() or not world.game_session.active) and Time.get_ticks_msec() < deadline:await process_frame
 check(world.game_session.active and not world.is_world_generating() and not world.is_world_loading(),"real selected island finishes background generation")
 return world
func run() -> void:
 check(change_scene_to_file("res://scenes/main_menu.tscn") == OK,"normal title opens")
 for frame in range(4):await process_frame
 var menu := current_scene
 var input:LineEdit = menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input")
 var manager := root.get_node("SaveManager")
 manager._pending_data = {"fixture":"keep pending load until actual Start"}
 for text in ["0","-1","abc","2147483648","12345678901"]:
  input.text = text
  menu.start_game()
  check(current_scene == menu and not menu._switching and manager._pending_data.has("fixture"),"invalid seed cannot switch scenes or discard pending load")
  check(menu.get_node("Center/Card/Content/Spacer/Error").visible and input.editable,"invalid seed gives editable retry and visible explanation")
 input.text = "12345"
 menu.get_node("Center/Card/Content/Mode").select(1)
 menu.start_game()
 var world := await wait_world()
 check(world.island_seed == 12345 and world.last_island_seed == 12345 and world.game_session.seed_value == 12345 and world.game_session.mode == 1,"normal menu passes explicit seed through actual Invasion generation and session")
 check(not manager.has_pending_load(),"successful Start clears previous pending load only after validation")
 var terrain:PackedByteArray = world.voxels.duplicate()
 var base:Vector3i = world.base_cell
 var flow := current_scene.get_node("GameFlowManager")
 flow.pause_game()
 check(manager.select_slot(2) and manager.save_game(world) == OK,"selected island writes actual compressed checkpoint")
 var saved:Dictionary = manager.read_save().data.world
 check(saved.island_seed == 12345 and saved.last_island_seed == 12345 and saved.game_session.seed == 12345,"checkpoint preserves configured and resolved seed without new format")
 world.island_seed = 17
 check(manager.load_game(world) == OK and world.island_seed == 12345,"normal Load restores the selected seed rather than current menu input")
 world.get_home_crystal().take_damage(10000)
 check(flow.state == Flow.State.GAME_OVER and paused,"actual crystal destruction opens restart flow")
 flow.restart_game()
 world = await wait_world()
 check(world.island_seed == 12345 and world.last_island_seed == 12345 and world.game_session.seed_value == 12345 and world.game_session.mode == 1,"real Restart keeps manual map seed and selected mode")
 check(world.voxels == terrain and world.base_cell == base,"restart reproduces exact voxel terrain and start base from the chosen seed")
 flow = current_scene.get_node("GameFlowManager")
 flow.pause_game()
 flow.return_to_menu()
 for frame in range(4):await process_frame
 menu = current_scene
 check(menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input").text.is_empty(),"new title defaults to the existing random map choice")
 menu.start_game()
 world = await wait_world()
 check(world.island_seed == 0 and world.last_island_seed >= 1 and world.last_island_seed <= 2147483647 and world.game_session.seed_value == world.last_island_seed,"blank seed resolves a real random island through unchanged session RNG")
 print("%s: selected world seed (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
