extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const Request=preload("res://scripts/system/group_route_request.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func compare(nav:VoxelPathfinder,start:Vector3i,goal:Vector3i,avoid:Array[Vector3i]=[])->void:
 var expected:Array[Vector3i]=nav.find_path_from_occupied_start(start,goal,avoid)
 if expected.is_empty() and not avoid.is_empty():expected=nav.find_path_from_occupied_start(start,goal)
 var revision:int=nav.graph_revision
 var request:RefCounted=Request.new();request.configure(nav,start,goal,avoid)
 var bounded:bool=true
 for tick:int in range(32):
  if request.complete:break
  var before:int=nav.ordinary_path_search_count
  var work:int=request.advance(nav)
  bounded=bounded and work<=1 and nav.ordinary_path_search_count-before<=1
 check(request.complete and bounded,"one route-search step never bursts multiple native queries")
 check(request.route==expected,"yielded route exactly matches existing cost-selected path and tie order")
 check(nav.graph_revision==revision,"incremental search never changes graph or reservations")
func run()->void:
 var scene:Node3D=F.create(self);var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 for start:Vector3i in [Vector3i(3,0,3),Vector3i(14,0,14),Vector3i(-1,0,0)]:
  for goal:Vector3i in [Vector3i(3,0,3),Vector3i(15,0,15),Vector3i(128,0,0)]:compare(nav,start,goal)
 world._register_block(Vector3i(3,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var occupied:Array[Vector3i]=[Vector3i(3,0,3)];nav.set_stockpile_occupancy(occupied)
 check(nav.is_stockpile_blocked(occupied[0]) and not nav.astar.has_point(I.index_of(occupied[0])),"controlled real occupancy mask removes the occupied node from transit")
 for goal:Vector3i in [Vector3i(15,0,15),Vector3i(3,0,3),Vector3i(1,0,1),Vector3i(15,0,3),Vector3i(3,0,15)]:compare(nav,occupied[0],goal)
 check(not nav.astar.has_point(I.index_of(occupied[0])),"escape never reconnects the occupied node")
 var avoided:Array[Vector3i]=[Vector3i(2,0,3),Vector3i(4,0,3),Vector3i(3,0,2),Vector3i(3,0,4)]
 compare(nav,occupied[0],Vector3i(15,0,15),avoided)
 var blocked_goal:Array[Vector3i]=[Vector3i(15,0,15)]
 compare(nav,Vector3i(14,0,14),Vector3i(15,0,15),blocked_goal)
 var access:Array[Vector3i]=[Vector3i(14,0,15),Vector3i(15,0,14)]
 compare(nav,Vector3i(12,0,12),Vector3i(15,0,15),access)
 for cell:Vector3i in [Vector3i(2,0,3),Vector3i(4,0,3),Vector3i(3,0,2),Vector3i(3,0,4)]:
  for y:int in [1,2]:world._register_block(cell+Vector3i.UP*y,C.BlockType.STONE,0,C.BlockType.STONE)
 F.sync(world);nav.set_stockpile_occupancy(occupied)
 compare(nav,occupied[0],Vector3i(15,0,15))
 nav._ordinary_pending=true;compare(nav,Vector3i(14,0,14),Vector3i(15,0,15));nav._ordinary_pending=false
 scene.free()
 print("%s: incremental exact route request (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
