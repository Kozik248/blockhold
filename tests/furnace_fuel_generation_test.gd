extends SceneTree
const Job = preload("res://scripts/world/voxel_generation_job.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func run() -> void:
 var before := Job.new()
 before.fiber_enabled = true
 before.generate_island(12345)
 before._plan_trees_and_base()
 var after := Job.new()
 after.fiber_enabled = true
 after.fuel_enabled = true
 after.generate_island(12345)
 after._plan_trees_and_base()
 after._plan_fuel_outcrops()
 check(after.fuel_cells.size() >= 7 and after.fuel_cells.size() <= 24,"normal new-world planner produces bounded fuel for both recipes")
 check(before.base_cell == after.base_cell and before.tree_cells == after.tree_cells and before.fiber_cells == after.fiber_cells,"fuel changes no base, tree or fiber RNG decision")
 var changed: Array[int] = []
 for id in range(I.VOLUME):
  if before.voxels[id] != after.voxels[id]:changed.append(id)
 check(changed.size() == after.fuel_cells.size() and changed.all(func(id:int):return before.voxels[id] == C.BlockType.AIR and after.voxels[id] == C.BlockType.FUEL_CRYSTAL),"fuel only adds explicit supported outcrops without changing old terrain values")
 check(after.fuel_cells.all(func(cell:Vector3i):return before.get_voxel_material(cell-Vector3i.UP) == C.BlockType.DIRT and cell-Vector3i.UP not in before.fiber_cells and cell-Vector3i.UP not in before.tree_cells),"outcrops avoid plants and trees and retain real ground support")
 var background := Job.new()
 background.seed_value = 12345
 background.fiber_enabled = true
 background.fuel_enabled = true
 var task := WorkerThreadPool.add_task(background._generate_island_thread,true,"Fuel generation QA")
 while not WorkerThreadPool.is_task_completed(task):await process_frame
 WorkerThreadPool.wait_for_task_completion(task)
 var result := background.take_result()
 check(not result.is_empty() and result.voxels == after.voxels and result.base == after.base_cell and result.trees == after.tree_cells and result.fiber_plants == after.fiber_cells,"real worker generation and synchronous planning agree exactly")
 var scene := Fixture.create(self,false)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 for z in range(1,17):
  for x in range(1,17):
   for y in range(1,5):Fixture.set_cell(world,Vector3i(x,y,z),C.BlockType.DIRT)
 world.base_cell.y = 4
 world.get_home_crystal().cell = world.base_cell
 world.get_home_crystal().reset_crystal(true)
 for worker:WorkerAI in world.get_workers():worker.reset_to(Vector3i(3,4,3))
 world._spawn_fuel_outcrops()
 Fixture.sync(world)
 check(world.voxels.count(C.BlockType.FUEL_CRYSTAL) >= 7,"ordinary synchronous new-world hook creates actual mineable voxels")
 var saved := world.serialize()
 check(Validator.validate(saved) == OK,"new natural fuel saves without counterfeit build ownership")
 check(world.deserialize(saved) == OK and world.voxels == saved.voxels,"normal Load preserves exact fuel voxels without refill")
 var bad := saved.duplicate(true)
 var id: int = bad.voxels.find(C.BlockType.FUEL_CRYSTAL)
 bad.voxels[id] = C.BlockType.IRON_INGOT
 check(world.deserialize(bad) != OK and world.voxels == saved.voxels,"processed ingot cannot masquerade as natural unowned terrain")
 var old := saved.duplicate(true)
 for index in range(old.voxels.size()):
  if old.voxels[index] == C.BlockType.FUEL_CRYSTAL:old.voxels[index] = C.BlockType.AIR
 check(world.deserialize(old) == OK and world.voxels.count(C.BlockType.FUEL_CRYSTAL) == 0,"pre-fuel world loads unchanged rather than receiving new deposits")
 scene.free()
 print("%s: furnace fuel generation (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
