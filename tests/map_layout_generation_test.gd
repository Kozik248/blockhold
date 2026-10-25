extends SceneTree
const G=preload("res://scripts/world/voxel_generation_job.gd")
const L=preload("res://scripts/world/world_map_layout.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func masses(solid:Dictionary) -> Array[int]:
 var columns:Dictionary={}
 for id:int in solid:
  var cell:Vector3i=I.cell_of(id)
  columns[Vector2i(cell.x,cell.z)]=true
 var result:Array[int]=[]
 while not columns.is_empty():
  var queue:Array[Vector2i]=[columns.keys()[0]]
  columns.erase(queue[0])
  var cursor:int=0
  while cursor<queue.size():
   var cell:Vector2i=queue[cursor];cursor+=1
   for direction:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
    var next:Vector2i=cell+direction
    if columns.has(next):columns.erase(next);queue.append(next)
  result.append(queue.size())
 return result
func run() -> void:
 check(L.valid(L.SINGLE) and L.valid(L.ARCHIPELAGO),"both stable authored layout IDs are valid")
 for bad:Variant in [null,1,[],{},"archipelago.v2","single"]:check(not L.valid(bad),"unknown and non-string layouts are rejected")
 var rows:Array=[]
 for seed_value:int in [1,2,424242,2147483647]:
  var job:G=G.new();job.map_layout=L.ARCHIPELAGO;job.seed_value=seed_value
  job.fuel_enabled=true;job.orange_enabled=true;job.fiber_enabled=true
  job._generate_island_thread()
  var data:Dictionary=job.take_result()
  var islands:Array[int]=masses(data.solid_ids)
  check(islands.size()==5 and islands.all(func(size:int):return size>500),"five substantial separate footprints survive full generation for seed "+str(seed_value))
  check(data.anchors.size()==20,"each island has four actual solid core anchors")
  check(I.compute_detached(data.voxels,data.anchors,false).is_empty(),"no unsupported detached terrain survives generation")
  check(Vector2(data.base.x-64,data.base.z-64).length()<10.0,"normal settlement starts on central island")
  check(not data.trees.is_empty() and data.fiber_plants.size()==24 and not data.chunks.is_empty(),"normal resources and geometry are generated without fixture injections")
  rows.append({"seed":seed_value,"island_footprints":islands,"anchors":data.anchors.size(),"base":data.base,"trees":data.trees.size(),"fiber":data.fiber_plants.size()})
 var file:FileAccess=FileAccess.open("res://output/map-layout-generation.json",FileAccess.WRITE);file.store_string(JSON.stringify(rows,"  "));file.close()
 print("%s: authored map layouts (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
