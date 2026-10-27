extends SceneTree
const Nav=preload("res://scripts/world/voxel_pathfinder.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var failures:int=0
var checks:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var a=Vector3i(4,5,5);var b=Vector3i(6,5,5)
 var data=PackedByteArray();data.resize(I.VOLUME);data.fill(C.BlockType.AIR)
 data[I.index_of(a)]=C.BlockType.DIRT;data[I.index_of(b)]=C.BlockType.DIRT
 var nav=Nav.new();root.add_child(nav);nav.set_process(false);nav.allow_gap_jumps=true;nav.rebuild(data)
 check(not nav.find_path(a,b).is_empty(),"initial graph contains actual jump link")
 for limit:int in [96,1]:
  nav.synchronous_update_limit=limit
  for y:int in [5,6,7]:
   var blocker=Vector3i(5,y,5)
   nav.set_tree_occupancy([blocker]);nav.flush_updates()
   check(not nav.can_step(a,b),"tree mask blocks live jump clearance")
   check(nav.find_path(a,b).is_empty(),"tree occupancy removes cached jump edge")
   nav.rebuild(data)
   check(nav.find_path(a,b).is_empty(),"full rebuild agrees with incremental tree clearance")
   nav.set_tree_occupancy([]);nav.flush_updates()
   check(not nav.find_path(a,b).is_empty(),"tree removal restores jump and cached unreachable query")
   nav.rebuild(data)
 # Force the raw-batch sliced path with multiple independent edited voxels.
 nav.synchronous_update_limit=1
 for y:int in [6,7]:
  var blocker=Vector3i(5,y,5);var remote=Vector3i(20,1,20)
  var edited=data.duplicate();edited[I.index_of(blocker)]=C.BlockType.STONE;edited[I.index_of(remote)]=C.BlockType.DIRT
  nav.update_cells(edited,[blocker,remote])
  check(nav.is_update_pending() and nav.find_path(a,b).is_empty(),"partial jump graph publishes no route")
  nav.flush_updates()
  check(not nav.can_step(a,b) and not nav.astar.are_points_connected(I.index_of(a),I.index_of(b)),"sliced midpoint edit removes invalid direct jump edge including high arc obstacle")
  var replacement:Array[Vector3i]=nav.find_path(a,b)
  var legal:bool=true
  for index in range(1,replacement.size()):
   if not nav.can_step(replacement[index-1],replacement[index]):legal=false
  check(legal,"any replacement route traverses only currently valid steps")
  nav.update_cells(data,[blocker,remote]);nav.flush_updates()
  check(nav.can_step(a,b) and not nav.find_path(a,b).is_empty(),"sliced removal restores jump")
 nav.free()
 print("%s: dynamic gap clearance (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
