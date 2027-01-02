extends RefCounted
static func start(tree:SceneTree,seed_value:int,map_layout:String="single.v1") -> VoxelWorldManager:
 var scene:Node3D = load("res://scenes/main.tscn").instantiate()
 var world:VoxelWorldManager = scene.get_node("VoxelWorldManager")
 world.generate_on_ready = false
 world.enable_controls = false
 world.island_seed = seed_value
 world.map_layout = map_layout
 tree.root.add_child(scene)
 tree.current_scene = scene
 for frame in range(5):await tree.process_frame
 var flow:Node = scene.get_node("GameFlowManager")
 if not flow.start_new_game():return null
 var deadline:int = Time.get_ticks_msec()+1200000
 while (world.is_world_generating() or not world.game_session.active) and Time.get_ticks_msec()<deadline:await tree.process_frame
 for frame in range(15):await tree.physics_frame
 var pf:VoxelPathfinder = world.get_node("VoxelPathfinder")
 while pf._ordinary_pending and Time.get_ticks_msec()<deadline:await tree.physics_frame
 flow.pause_game()
 return world
## BLOCKHOLD_SEED_PART="2/5" leaves every fifth seed from the second one, so parallel processes can share the list.
static func selected_seeds(seeds:Array) -> Array:
 var part:PackedStringArray=OS.get_environment("BLOCKHOLD_SEED_PART").split("/")
 if part.size()!=2:return seeds
 return range(int(part[0])-1,seeds.size(),int(part[1])).map(func(index:int):return seeds[index])
static func close(tree:SceneTree) -> void:
 tree.paused = false
 var music:Node = tree.root.get_node_or_null("MusicDirector")
 if music != null:
  music.automatic = false
  music.stop_immediately()
 var scene:Node = tree.current_scene
 tree.current_scene = null
 if is_instance_valid(scene):scene.free()
 # Let the audio mixer release its final WAV playback before engine shutdown.
 await tree.create_timer(0.1,true,false,true).timeout
