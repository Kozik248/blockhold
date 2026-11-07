extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func run()->void:
 var scene:Node3D=F.create(self)
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 check(nav.has_method("find_path_point_count_from_occupied_start"),"exact count-only route preflight is available")
 if nav.has_method("find_path_point_count_from_occupied_start"):
  for start:Vector3i in [Vector3i(3,0,3),Vector3i(1,0,1),Vector3i(16,0,16),Vector3i(-1,0,3),Vector3i(3,1,3)]:
   for goal:Vector3i in [Vector3i(3,0,3),Vector3i(15,0,15),Vector3i(1,1,1),Vector3i(128,0,3)]:
    check(int(nav.call("find_path_point_count_from_occupied_start",start,goal))==nav.find_path_from_occupied_start(start,goal).size(),"exact count matches original supported, invalid and same-cell routes")
  world._register_block(Vector3i(3,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
  var occupied:Array[Vector3i]=[Vector3i(3,0,3)]
  nav.set_stockpile_occupancy(occupied)
  check(nav.is_stockpile_blocked(occupied[0]),"actual occupancy mask enables occupied-start branch")
  for goal:Vector3i in [Vector3i(15,0,15),Vector3i(3,0,3)]:
   check(int(nav.call("find_path_point_count_from_occupied_start",Vector3i(3,0,3),goal))==nav.find_path_from_occupied_start(Vector3i(3,0,3),goal).size(),"occupied escape preserves exact cost-selected route length")
  for z:int in range(1,17):
   for y:int in [1,2]:world._register_block(Vector3i(8,y,z),C.BlockType.STONE,0,C.BlockType.STONE)
  F.sync(world)
  var from:=Vector3i(2,0,4);var to:=Vector3i(12,0,4)
  check(int(nav.call("find_path_point_count_from_occupied_start",from,to))==0,"disconnected count is zero")
  var searches:int=nav.ordinary_path_search_count
  check(nav.find_path(from,to).is_empty() and nav.ordinary_path_search_count==searches,"count-only misses share existing full-route unreachable cache")
  nav._ordinary_pending=true
  check(int(nav.call("find_path_point_count_from_occupied_start",from,to))==0 and nav.ordinary_path_search_count==searches,"partial graph never searches or publishes count")
  nav._ordinary_pending=false
  world._remove_block(Vector3i(8,1,4),[],[]);world._remove_block(Vector3i(8,2,4),[],[]);F.sync(world)
  var route:Array[Vector3i]=nav.find_path(from,to)
  check(not route.is_empty() and int(nav.call("find_path_point_count_from_occupied_start",from,to))==route.size(),"graph revision clears old misses for exact newly opened route")
 scene.free()
 print("%s: exact group path counts (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
