class_name MapStartValidator
extends RefCounted
## Read-only preflight for the current prototype's four-civilian natural start.
## Contacts prove ordinary-graph access before construction, not a whole economy.
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")

static func inspect_start(world:VoxelWorldManager, expected_workers:int = 4) -> Dictionary:
 var result:Dictionary = {"ready":false,"valid":false,"issues":[],"warnings":[],"spawn_cells":[],"component_size":0,"wood_contacts":0,"fiber_contacts":0,"wood_contact":{},"fiber_contact":{},"stone_contact":{},"stone_access":"missing","stone_excavation_plan":{}}
 if not is_instance_valid(world):
  result.issues.append("NO_WORLD")
  return result
 var pf:VoxelPathfinder = world.get_node_or_null("VoxelPathfinder")
 if world.is_world_generating() or world.is_world_loading() or pf == null or pf._ordinary_pending:
  result.issues.append("WORLD_BUSY")
  return result
 result.ready = true
 result.seed = world.last_island_seed
 result.graph_revision = pf.graph_revision
 result.occupancy_revision = pf.occupancy_revision
 var workers:Array[WorkerAI] = world.get_workers()
 if workers.size() != expected_workers:result.issues.append("WORKER_COUNT")
 if workers.is_empty():
  result.issues.append("NO_WORKERS")
  return result
 var seen:Dictionary = {}
 var valid_spawns:bool = true
 for worker:WorkerAI in workers:
  var cell:Vector3i = worker.current_cell
  result.spawn_cells.append(cell)
  if seen.has(cell):
   if not result.issues.has("DUPLICATE_SPAWN"):result.issues.append("DUPLICATE_SPAWN")
  seen[cell] = true
  if not pf.is_walkable(cell):valid_spawns = false
 if not valid_spawns:
  result.issues.append("UNSUPPORTED_SPAWN")
  return result
 var start:int = I.index_of(workers[0].current_cell)
 if not pf.astar.has_point(start) or pf.astar.is_point_disabled(start):
  result.issues.append("NO_START_NODE")
  return result
 var distance:Dictionary = {start:0}
 var queue:Array[int] = [start]
 var index:int = 0
 while index < queue.size():
  var point:int = queue[index]
  index += 1
  for other:int in pf.astar.get_point_connections(point):
   if not distance.has(other) and not pf.astar.is_point_disabled(other):
    distance[other] = int(distance[point])+1
    queue.append(other)
 result.component_size = queue.size()
 for worker:WorkerAI in workers:
  if not distance.has(I.index_of(worker.current_cell)):
   result.issues.append("DISCONNECTED_SPAWN")
   break
 var actor:WorkerAI = workers[0]
 var closest:Dictionary = {"wood":2147483647,"fiber":2147483647}
 for tree:TreeEntity in world.get_trees():
  if not tree.is_available():continue
  var kind:String = "fiber" if tree.harvest_kind == "fiber_plant" else "wood"
  var best:Vector3i = Vector3i(-1,-1,-1)
  var steps:int = 2147483647
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in range(-1,2):
    var cell:Vector3i = tree.cell+direction+Vector3i.UP*dy
    var id:int = I.index_of(cell)
    if pf.is_walkable(cell) and distance.has(id) and int(distance[id]) < steps and actor._in_reach({"type":TaskManager.TaskType.CHOP_TREE,"target_cell":tree.cell,"tree":weakref(tree)},cell):
     steps = distance[id]
     best = cell
  if best.x >= 0:
   result[kind+"_contacts"] = int(result[kind+"_contacts"])+1
   if steps < int(closest[kind]):
    closest[kind] = steps
    result[kind+"_contact"] = {"target":tree.cell,"stand":best,"steps":steps,"entity_id":world.get_entity_id(tree)}
 # Natural stone needs a legal work contact as well as a reachable standing cell.
 for id:int in queue:
  var stand:Vector3i = I.cell_of(id)
  if not pf.is_walkable(stand):continue
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in range(3):
    var target:Vector3i = stand+direction+Vector3i.UP*dy
    if world.get_voxel_material(target) != C.BlockType.STONE:continue
    var task:Dictionary = {"type":TaskManager.TaskType.MINE,"target_cell":target}
    if actor._block_work_cell(task,stand) == target:
     # An exposed stone can be the sole step out of a previously dug pit.
     if not _keeps_exit(pf,stand,[target],workers):continue
     result.stone_contact = {"target":target,"stand":stand,"steps":distance[id]}
     break
   if not result.stone_contact.is_empty():break
  if not result.stone_contact.is_empty():break
 if result.wood_contacts == 0:result.issues.append("NO_WOOD_ACCESS")
 if not result.stone_contact.is_empty():
  result.stone_access = "direct"
 else:
  result.stone_excavation_plan = _stone_excavation_plan(world,pf,queue,distance,workers)
  if result.stone_excavation_plan.is_empty():result.issues.append("NO_STONE_ACCESS")
  else:
   result.stone_access = "excavation_required"
   result.warnings.append("STONE_REQUIRES_EXCAVATION")
 if result.fiber_contacts == 0:result.warnings.append("NO_FIBER_ACCESS")
 result.valid = result.issues.is_empty()
 return result

static func _keeps_exit(pf:VoxelPathfinder,stand:Vector3i,removed:Array[Vector3i],workers:Array[WorkerAI]) -> bool:
 for peer:WorkerAI in workers:
  if pf.find_path_avoiding_cells(stand,peer.current_cell,removed).is_empty():return false
 return true

## A bounded witness: clear adjacent top-soil A/B, then mine B's stone from A's
## still-solid lower floor. No copied or hypothetical AStar graph is published.
static func _stone_excavation_plan(world:VoxelWorldManager,pf:VoxelPathfinder,queue:Array[int],distance:Dictionary,workers:Array[WorkerAI]) -> Dictionary:
 var occupied:Dictionary = {}
 for worker:WorkerAI in workers:occupied[worker.current_cell] = true
 var actor:WorkerAI = workers[0]
 for point:int in queue:
  var first:Vector3i = I.cell_of(point)
  if first.y < 2 or occupied.has(first) or not pf.is_walkable(first) or world.get_voxel_material(first) != C.BlockType.DIRT:continue
  if absi(first.x-world.base_cell.x) <= 2 and absi(first.z-world.base_cell.z) <= 2:continue
  if world.get_voxel_material(first+Vector3i.DOWN) not in [C.BlockType.DIRT,C.BlockType.STONE]:continue
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   var second:Vector3i = first+direction
   if occupied.has(second) or not pf.is_walkable(second) or not distance.has(I.index_of(second)):continue
   if absi(second.x-world.base_cell.x) <= 2 and absi(second.z-world.base_cell.z) <= 2:continue
   if world.get_voxel_material(second) != C.BlockType.DIRT or world.get_voxel_material(second+Vector3i.DOWN) != C.BlockType.STONE:continue
   for approach:Vector3i in VoxelPathfinder.CARDINAL:
    var stand:Vector3i = first+approach
    if stand == second or not pf.is_walkable(stand) or not distance.has(I.index_of(stand)):continue
    if actor._block_work_cell({"type":TaskManager.TaskType.MINE,"target_cell":first},stand) != first:continue
    # Mining the two top supports can sever the only bridge to the settlement.
    # The lower floor can climb back to this adjacent original work stand;
    # require that stand to retain a path to every civilian without either top.
    var removed:Array[Vector3i]=[first,second]
    if not _keeps_exit(pf,stand,removed,workers):continue
    return {"targets":[first,second,second+Vector3i.DOWN],"first_stand":stand,"lower_stand":first+Vector3i.DOWN,"steps":distance[I.index_of(stand)]}
 return {}

## Explain the actual completed preflight; never infer whole-match playability.
static func failure_message(report:Dictionary)->String:
 if bool(report.get("valid",false)):return ""
 var repairs:Array[String]=[]
 for issue:String in report.get("issues",[]):
  var text:String
  match issue:
   "WORKER_COUNT","NO_WORKERS":text="Ustaw cztery starty cywilów."
   "DUPLICATE_SPAWN":text="Rozsuń nakładające się starty cywilów."
   "UNSUPPORTED_SPAWN","NO_START_NODE":text="Ustaw starty na wolnym, podpartym terenie."
   "DISCONNECTED_SPAWN":text="Połącz starty cywilów przejściem po terenie."
   "NO_WOOD_ACCESS":text="Dodaj drzewo dostępne dla cywilów."
   "NO_STONE_ACCESS":text="Zapewnij dostęp do kamienia."
   "NO_WORLD","WORLD_BUSY":text="Nie ukończono przygotowania terenu i nawigacji."
   _:text="Nie udało się sprawdzić startu mapy."
  if not repairs.has(text):repairs.append(text)
 if repairs.is_empty():repairs.append("Nie udało się sprawdzić startu mapy.")
 return "\n".join(repairs)+"\nPopraw projekt mapy i spróbuj ponownie."
