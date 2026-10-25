extends "res://tests/forestry_zone_physics_test.gd"
const Validator = preload("res://scripts/system/save_state_validator.gd")
func _run() -> void:
 await scenario(false)
 await scenario(true)
 print("%s: fiber forestry pending pool (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
func scenario(load_pending: bool) -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 world._register_block(Vector3i(3,0,5),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 world.spawn_tree(Vector3i(7,0,7),"fiber_plant")
 Fixture.sync(world)
 var unrelated := world.spawn_debris(C.BlockType.ORE,world.to_global(Vector3(9.5,1.5,9.5)))
 var unrelated_id: int = world.get_resource_id(unrelated)
 var marker := _zone(world)
 var marker_id: int = world.get_entity_id(marker)
 var worker := world.get_workers()[0] as WorkerAI
 worker.move_speed = 7.0
 world.get_debris_pool().activations_per_frame = 0
 worker.command_assign_marker(marker)
 var removed := await _until(func(): return world.tree_at(Vector3i(7,0,7)) == null)
 _check(removed,"normal forestry crew gathers plant before blocked pool activates")
 var pending: Array = world.get_debris_pool().serialize_pending().filter(func(row: Dictionary): return row.material_id == 208)
 _check(pending.size() == 2,"fiber batch queues exactly two original physical resources")
 var ids: Array[int] = []
 for record: Dictionary in pending: ids.append(record.resource_id)
 _check(ids.size() == 2 and ids[0] != ids[1],"two pending drops own distinct identities")
 var saved := world.serialize()
 _check(Validator.validate(saved) == OK,"pending two-drop state validates")
 if load_pending:
  _check(world.deserialize(saved) == OK,"ordinary Load restores pending fibers and crew")
  marker = world.resolve_entity(marker_id) as TaskMarker3D
  _check(marker != null and marker.get_assigned_worker_count() == 1,"explicit forestry crew survives Load")
 world.get_debris_pool().activations_per_frame = 8
 var stored := await _until(func(): return world.serialize().debris.filter(func(row: Dictionary): return row.material_id == 208 and row.stored).size() == 2)
 _check(stored,"batch completes after two activations and crew hauls both fibers to real storage")
 var final := world.serialize()
 _check(final.debris.any(func(row: Dictionary): return row.resource_id == unrelated_id and not row.stored and row.material_id == C.BlockType.ORE),"forestry recovery never steals unrelated ore in the same zone")
 _check(Validator.validate(final) == OK and world.get_debris_pool().pending_material_counts().get(208,0) == 0,"no pending phantom resource remains")
 for id: int in ids:
  _check(final.debris.filter(func(row: Dictionary): return row.resource_id == id and row.material_id == 208).size() == 1,"original pending fiber retains exclusive ownership")
 if not stored: printerr("FIBER MARKER TRACE load_pending="+str(load_pending)+": ",world.get_task_manager().tasks," crew=",marker.assigned_workers)
 scene.free()
