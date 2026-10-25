extends "res://tests/furnace_fuel_generation_test.gd"
func run() -> void:
 var before := Job.new()
 before.fiber_enabled = true
 before.fuel_enabled = true
 before.generate_island(12345)
 before._plan_trees_and_base()
 before._plan_fuel_outcrops()
 var after := Job.new()
 after.fiber_enabled = true
 after.fuel_enabled = true
 after.orange_enabled = true
 after.generate_island(12345)
 after._plan_trees_and_base()
 after._plan_fuel_outcrops()
 after._plan_orange_outcrops()
 check(after.orange_cells.size() >= 30 and after.orange_cells.size() <= 96,"bounded authored deposits fund a thirty-crystal backpack on controlled seed")
 check(before.base_cell == after.base_cell and before.tree_cells == after.tree_cells and before.fiber_cells == after.fiber_cells and before.fuel_cells == after.fuel_cells,"new resource changes no old base tree fiber or fuel placement")
 var changed: Array[int] = []
 for id in range(I.VOLUME):
  if before.voxels[id] != after.voxels[id]:changed.append(id)
 check(changed.size() == after.orange_cells.size() and changed.all(func(id:int):return before.voxels[id] == C.BlockType.AIR and after.voxels[id] == C.BlockType.ORANGE_CRYSTAL),"orange adds only supported new outcrops without replacing an old terrain or fuel value")
 check(after.orange_cells.all(func(cell:Vector3i):return before.get_voxel_material(cell-Vector3i.UP) == C.BlockType.DIRT and cell-Vector3i.UP not in before.fiber_cells and cell-Vector3i.UP not in before.tree_cells),"every outcrop has real support and avoids living plants")
 var background := Job.new()
 background.seed_value = 12345
 background.fiber_enabled = true
 background.fuel_enabled = true
 background.orange_enabled = true
 var task := WorkerThreadPool.add_task(background._generate_island_thread,true,"Orange generation QA")
 while not WorkerThreadPool.is_task_completed(task):await process_frame
 WorkerThreadPool.wait_for_task_completion(task)
 var result := background.take_result()
 check(not result.is_empty() and result.voxels == after.voxels and result.base == after.base_cell and result.trees == after.tree_cells and result.fiber_plants == after.fiber_cells,"actual worker generation matches synchronous old and new resources exactly")
 var scene := Fixture.create(self,false)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 for z in range(1,35):
  for x in range(1,35):
   for y in range(1,5):Fixture.set_cell(world,Vector3i(x,y,z),C.BlockType.DIRT)
 world.base_cell.y = 4
 world.get_home_crystal().cell = world.base_cell
 world.get_home_crystal().reset_crystal(true)
 for worker:WorkerAI in world.get_workers():worker.reset_to(Vector3i(3,4,3))
 world._spawn_orange_outcrops()
 Fixture.sync(world)
 check(world.voxels.count(C.BlockType.ORANGE_CRYSTAL) >= 30,"ordinary new-world hook creates actual mineable deposits")
 var saved := world.serialize()
 check(Validator.validate(saved) == OK and world.deserialize(saved) == OK and world.voxels == saved.voxels,"new natural resource saves and loads without refill or fabricated construction owner")
 var bad := saved.duplicate(true)
 var index: int = bad.voxels.find(C.BlockType.ORANGE_CRYSTAL)
 bad.voxels[index] = C.BlockType.ALCHEMIST_BACKPACK
 check(world.deserialize(bad) != OK and world.voxels == saved.voxels,"manufactured backpack cannot masquerade as unowned natural terrain")
 var old := saved.duplicate(true)
 for id in range(old.voxels.size()):
  if old.voxels[id] == C.BlockType.ORANGE_CRYSTAL:old.voxels[id] = C.BlockType.AIR
 check(world.deserialize(old) == OK and world.voxels.count(C.BlockType.ORANGE_CRYSTAL) == 0,"legacy map remains empty rather than receiving new resource deposits on Load")
 scene.free()
 print("%s: orange crystal generation (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
