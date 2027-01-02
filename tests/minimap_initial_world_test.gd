extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 root.size=Vector2i(1280,720)
 var scene:Node3D=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var map:Control=scene.get_node("MainHUD").minimap
 var frames:int=0
 while map._image.get_pixel(3,1).is_equal_approx(map.VOID) and frames<17000:frames+=1;await process_frame
 check(not map._image.get_pixel(3,1).is_equal_approx(map.VOID),"old actual map has a rendered occupied column before replacement")
 map._refresh_markers()
 world.voxels.fill(C.BlockType.AIR);world.block_states.clear()
 for z:int in range(80,89):
  for x:int in range(80,89):world._register_block(Vector3i(x,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
 world._register_block(Vector3i(4,0,100),C.BlockType.DIRT,0,C.BlockType.DIRT)
 F.sync(world);world.base_cell=Vector3i(84,0,84);world.get_home_crystal().cell=world.base_cell
 var actor:WorkerAI=world.get_workers()[0];check(actor.reset_to(world.base_cell),"fixture places original actor on supported replacement island")
 var source_hash:int=hash(world.voxels);var actor_id:int=world.get_entity_id(actor);var task_count:int=world.get_task_manager().tasks.size()
 world.world_reset.emit()
 check(map._image.get_pixel(3,1).is_equal_approx(map.VOID),"new world reset immediately removes stale terrain from previous map")
 check(map._markers.size()==2 and map._markers.all(func(marker:Dictionary):return absf(marker.position.x-84.5)<1.0 and absf(marker.position.z-84.5)<1.0),"new world publishes only actual restored actor/crystal markers before another timer tick")
 map._process(0.0)
 check(map.last_column_count>0 and map.last_column_count<=64,"initial visible work retains the existing per-slice column bound")
 check(map._image.get_pixel(84,84).is_equal_approx(C.terrain_color(C.BlockType.STONE)),"first bounded slice reveals actual home terrain without scanning all earlier rows")
 frames=0;var bounded:bool=true
 while map.refresh_pending() and frames<17000: # Every frame scans at least one of the 16384 columns.
  await process_frame;bounded=bounded and map.last_column_count<=64;frames+=1
 check(not map.refresh_pending() and bounded,"background refresh still finishes under the existing column budget")
 check(map._image.get_pixel(4,100).is_equal_approx(C.terrain_color(C.BlockType.DIRT)) and map._image.get_pixel(3,1).is_equal_approx(map.VOID),"background completion reads distant real terrain and preserves cleared old columns")
 check(hash(world.voxels)==source_hash and world.get_entity_id(actor)==actor_id and world.get_task_manager().tasks.size()==task_count,"visual refresh never changes terrain, stable actor identity or simulation tasks")
 if DisplayServer.get_name()!="headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(84,0,84)),45,-65,16,true)
  for frame:int in range(5):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/minimap-initial-world.png")==OK,"actual native frame shows completed replacement minimap")
 print("%s: minimap initial world (%d checks,%d failures)"%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
