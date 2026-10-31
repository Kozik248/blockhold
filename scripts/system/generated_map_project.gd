extends RefCounted
## Owns a procedural authoring job. Reuses existing Blockhold terrain/resource parameters.
## Produces no Nodes, meshes, saved matches or reference-game assets.
const Job=preload("res://scripts/world/voxel_generation_job.gd")
const Layouts=preload("res://scripts/world/world_map_layout.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Blocks=preload("res://scripts/economy/block_catalog.gd")
const Directions=[Vector3i.RIGHT,Vector3i.LEFT,Vector3i.FORWARD,Vector3i.BACK]
var job:RefCounted=Job.new()
var _configured:bool=false
var _started:bool=false
var _mutex:=Mutex.new()
func configure(seed:Variant,layout:Variant)->Error:
 if typeof(seed)!=TYPE_INT or seed<1 or seed>2147483647 or not Layouts.valid(layout):return ERR_INVALID_PARAMETER
 _mutex.lock()
 if _started:_mutex.unlock();return ERR_BUSY
 job.seed_value=seed;job.map_layout=layout
 job.orange_enabled=Blocks.Economy.material_for_key("orange_crystal")==int(Blocks.BlockType.ORANGE_CRYSTAL)
 job.fuel_enabled=Blocks.Economy.material_for_key("fuel_crystal")==int(Blocks.BlockType.FUEL_CRYSTAL)
 job.fiber_enabled=Blocks.Economy.material_for_key("plant_fiber")>0
 _configured=true;_mutex.unlock();return OK
func cancel()->void:job.cancel()
func _bad(error:Error,reason:String)->Dictionary:return {"error":error,"reason":reason}
func run()->Dictionary:
 _mutex.lock()
 if _started:_mutex.unlock();return _bad(ERR_BUSY,"ALREADY_STARTED")
 if not _configured:_mutex.unlock();return _bad(ERR_UNCONFIGURED,"NO_CONFIGURATION")
 _started=true;_mutex.unlock()
 if job.is_cancelled():return _bad(ERR_SKIP,"CANCELED")
 job.generate_island(job.seed_value)
 if job.is_cancelled():return _bad(ERR_SKIP,"CANCELED")
 job._plan_trees_and_base()
 if job.is_cancelled():return _bad(ERR_SKIP,"CANCELED")
 job._plan_fuel_outcrops();job._plan_orange_outcrops()
 if job.is_cancelled():return _bad(ERR_SKIP,"CANCELED")
 var base:Vector3i=job.base_cell;var occupied:Dictionary={}
 for cell:Vector3i in job.tree_cells:occupied[cell]=true
 for cell:Vector3i in job.fiber_cells:occupied[cell]=true
 var starts:Array=[]
 for direction:Vector3i in Directions:
  var cell:Vector3i=base+direction
  if not _free(cell,occupied):return _bad(ERR_CANT_CREATE,"START_MARKERS")
  starts.append(_coordinate(cell))
 var enemy:Vector3i=_enemy(base,occupied,starts)
 if job.is_cancelled():return _bad(ERR_SKIP,"CANCELED")
 var definition:Dictionary={"title":Layouts.title(job.map_layout)+" · seed "+str(job.seed_value),"crystal":_coordinate(base),"spawns":starts,"trees":_coordinates(job.tree_cells),"fiber_plants":_coordinates(job.fiber_cells),"anchors":_coordinates(job.island_anchors),"enemy_spawn":_coordinate(enemy)}
 var inspected:Dictionary=Definition.inspect(job.voxels,definition)
 if not inspected.valid:return _bad(ERR_CANT_CREATE,str(inspected.issues[0]))
 return {"error":OK,"seed":job.seed_value,"layout":job.map_layout,"terrain":job.voxels.duplicate(),"definition":definition}
func _coordinate(cell:Vector3i)->Array:return [cell.x,cell.y,cell.z]
func _coordinates(cells:Array[Vector3i])->Array:
 var result:Array=[]
 for cell:Vector3i in cells:result.append(_coordinate(cell))
 return result
func _free(cell:Vector3i,occupied:Dictionary)->bool:
 if not Grid.contains(cell) or cell.y+2>=Grid.SIZE_Y or occupied.has(cell) or job.get_voxel_material(cell) not in [1,2,3,4]:return false
 return job.get_voxel_material(cell+Vector3i.UP)==0 and job.get_voxel_material(cell+Vector3i.UP*2)==0
func _enemy(base:Vector3i,occupied:Dictionary,starts:Array)->Vector3i:
 var best:=Vector3i(-1,-1,-1);var best_distance:float=-1
 var queue:Array[Vector3i]=[base];var seen:Dictionary={Vector2i(base.x,base.z):true};var head:int=0;var tops:Dictionary={}
 while head<queue.size():
  if job.is_cancelled():return Vector3i(-1,-1,-1)
  var cell:Vector3i=queue[head];head+=1
  var distance:float=Vector3(cell).distance_squared_to(Vector3(base))
  if cell!=base and _coordinate(cell) not in starts and distance>best_distance:best=cell;best_distance=distance
  for direction:Vector3i in Directions:
   var xz:=Vector2i(cell.x+direction.x,cell.z+direction.z)
   if seen.has(xz) or xz.x<0 or xz.y<0 or xz.x>=Grid.SIZE_X or xz.y>=Grid.SIZE_Z:continue
   if not tops.has(xz):tops[xz]=job._top_cell(xz.x,xz.y)
   var next:Vector3i=tops[xz]
   if not _free(next,occupied) or absi(next.y-cell.y)>1:continue
   seen[xz]=true;queue.append(next)
 return best
