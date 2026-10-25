extends "res://tests/world_seed_session_test.gd"
const L=preload("res://scripts/world/world_map_layout.gd")
const F=preload("res://tests/natural_start_fixture.gd")
const V=preload("res://scripts/system/map_start_validator.gd")
func run() -> void:
 check(change_scene_to_file("res://scenes/main_menu.tscn")==OK,"normal title opens")
 for frame:int in range(4):await process_frame
 var menu:Node=current_scene
 var option:OptionButton=menu.get_node("Center/Card/Content/MapLayout")
 check(option.item_count==3 and option.get_item_metadata(option.selected)==L.SINGLE,"existing single island remains the initial menu choice")
 option.select(2)
 menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input").text="2"
 menu.get_node("Center/Card/Content/Mode").select(1)
 menu.start_game()
 var world:VoxelWorldManager=await wait_world()
 check(world.map_layout=="siege.v1" and world.last_island_seed==2 and world.game_session.mode==1,"actual Invasion generation receives selected layout, seed and mode")
 var flow:Node=current_scene.get_node("GameFlowManager");flow.pause_game()
 var report:Dictionary=V.inspect_start(world)
 check(report.valid and world.get_workers().size()==4,"central start has four normal civilians and legal first-resource access")
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var spawn:Vector3i=world._island_enemy_spawn()
 var route:Array[Vector3i]=pf.find_path_from_occupied_start(spawn,world.base_cell)
 check(spawn.x>80 and route.any(func(cell:Vector3i):return cell.x==64 and cell.z>=60 and cell.z<=67),"normal Invasion spawn lies on eastern plateau and its real route crosses the bottleneck")
 check(not pf.find_path_from_occupied_start(spawn,world.base_cell).is_empty(),"normal invasion spawn remains connected to the settlement on the primary island")
 var manager:Node=root.get_node("SaveManager")
 check(manager.select_slot(2) and manager.save_game(world)==OK,"actual isolated manual save accepts siege")
 check(manager.slot_summary(2).map_layout=="siege.v1","validated save details distinguish equal seeds with different layouts")
 var saved:Dictionary=manager.read_save().data.world
 var terrain:PackedByteArray=world.voxels.duplicate()
 var actor:WorkerAI=world.get_workers()[0]
 for bad:Variant in ["unknown.v1",null,17,{}]:
  var broken:Dictionary=saved.duplicate(true);broken.map_layout=bad
  check(world.deserialize(broken)==ERR_FILE_CORRUPT and is_instance_valid(actor) and world.voxels==terrain and world.map_layout=="siege.v1","invalid layout is rejected before live world teardown")
 world.map_layout=L.SINGLE
 check(manager.load_game(world)==OK and world.map_layout=="siege.v1","normal compressed Load restores map identity")
 while world.is_world_loading():await process_frame
 check(world.voxels==terrain,"Load preserves exact generated terrain")
 world.get_home_crystal().take_damage(10000)
 check(flow.state==flow.State.GAME_OVER,"actual crystal defeat exposes restart")
 flow.restart_game()
 world=await wait_world()
 check(world.map_layout=="siege.v1" and world.last_island_seed==2 and world.game_session.mode==1 and world.voxels==terrain,"actual restart reproduces chosen siege, seed and mode")
 var legacy:Dictionary=world.serialize();legacy.erase("map_layout")
 check(world.deserialize(legacy)==OK and world.map_layout==L.SINGLE,"older checkpoint without optional layout remains loadable with legacy default")
 await F.close(self)
 print("%s: map layout session (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
