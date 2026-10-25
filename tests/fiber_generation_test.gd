extends SceneTree
const Job = preload("res://scripts/world/voxel_generation_job.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  if failures < 15: printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 for seed_value in [1,42,1337]:
  var job := Job.new()
  job.generate_island(seed_value)
  job._plan_trees_and_base()
  var terrain: PackedByteArray = job.voxels.duplicate()
  var trees: Array[Vector3i] = job.tree_cells.duplicate()
  var base: Vector3i = job.base_cell
  check(job.fiber_cells.is_empty(),"legacy pure generator requires explicit content flag")
  job.fiber_enabled = true
  job._plan_fiber_plants()
  var plants: Array[Vector3i] = job.fiber_cells.duplicate()
  check(plants.size() >= 10 and plants.size() <= 24,"normal seed has enough real harvests for two Loom products "+str(seed_value))
  check(job.voxels == terrain and job.tree_cells == trees and job.base_cell == base,"plant planning preserves terrain/tree RNG results and base")
  job._plan_fiber_plants()
  check(job.fiber_cells == plants,"same patch is deterministic and idempotent")
  var pathfinder := VoxelPathfinder.new()
  root.add_child(pathfinder)
  pathfinder.rebuild(job.voxels)
  var occupied: Array[Vector3i] = []
  for support: Vector3i in trees:
   for height in range(1,4): occupied.append(support+Vector3i.UP*height)
  for support: Vector3i in plants: occupied.append(support+Vector3i.UP)
  pathfinder.set_tree_occupancy(occupied)
  pathfinder.flush_updates()
  for index in range(plants.size()):
   var plant := plants[index]
   check(job.get_voxel_material(plant) == C.BlockType.DIRT and plant not in trees and plant != base,"plant has its own soil support outside all trunks/base")
   var approach := false
   for direction: Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
    var neighbor: Vector3i = job._top_cell(plant.x+direction.x,plant.z+direction.z)
    if not pathfinder.find_path(base,neighbor).is_empty(): approach = true
   check(approach,"actual ordinary A* reaches harvest side after all plants are present "+str(plant))
   for other in range(index):
    check(maxi(absi(plant.x-plants[other].x),absi(plant.z-plants[other].z)) > 1,"distinct plants keep a walking gap")
  pathfinder.free()
 print("%s: fiber generation (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
