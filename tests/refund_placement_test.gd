extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok: bool,message: String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func bounds(material: int,point: Vector3) -> AABB:
 var half := (C.resource_shape(material as C.BlockType) as BoxShape3D).size*0.5+Vector3.ONE*0.01
 return AABB(point-half,half*2.0)
func run() -> void:
 var scene := Fixture.create(self,false)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 var local_seed := Vector3(8.5,1.2,8.5)
 var seed := world.to_global(local_seed)
 var materials: Array = []
 var origins: Array = []
 for i in range(64):materials.append(C.BlockType.STONE);origins.append(seed)
 var first_bounds: Array[AABB] = []
 var second_bounds: Array[AABB] = []
 var next_id: int = world._entity_registry.next_id
 var first := world.plan_refund_positions(materials,origins,first_bounds)
 var second := world.plan_refund_positions(materials,origins,second_bounds)
 check(first.size() == 64 and first == second,"independent calls deterministically plan the full bounded receipt")
 check(first_bounds == second_bounds and first_bounds.size() == 64,"caller owns a fresh reservation array on each independent call")
 check(first.all(func(p:Vector3):return p.y < 2.0),"all sixty-four outputs use low connected supports in open space")
 var separate := true
 for i in range(first_bounds.size()):
  for j in range(i):
   if first_bounds[i].intersects(first_bounds[j]):separate = false
 check(separate,"all planned physical colliders are disjoint")
 var shared: Array[AABB] = []
 var a := world.plan_refund_positions([C.BlockType.STONE],[seed],shared)
 var b := world.plan_refund_positions([C.BlockType.WOOD_PLANK],[seed],shared)
 check(shared.size() == 2 and a.size() == 1 and b.size() == 1 and not shared[0].intersects(shared[1]),"shared snapshot reservations keep separate tasks disjoint")
 var invalid_bounds: Array[AABB] = []
 check(world.plan_refund_positions([],[],invalid_bounds).is_empty(),"empty receipt needs no placement")
 check(world.plan_refund_positions([2],[],invalid_bounds).is_empty(),"mismatched receipt rejects")
 check(world.plan_refund_positions([2],[Vector3(NAN,0,0)],invalid_bounds).is_empty(),"nonfinite origin rejects")
 materials.append(2);origins.append(seed)
 check(world.plan_refund_positions(materials,origins,invalid_bounds).is_empty() and invalid_bounds.is_empty(),"oversized receipt rejects without mutating reservations")
 check(world._entity_registry.next_id == next_id and world.get_node("Debris").get_child_count() == 0,"value planning allocates no physical identity or body")
 world._register_block(Vector3i(8,0,8),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 var occupied := world.deposit_resource(C.BlockType.STONE)
 check(occupied != null,"existing physical stock body funds obstacle check")
 var safe_bounds: Array[AABB] = []
 var safe := world.plan_refund_positions([2,2],[seed,seed],safe_bounds)
 check(safe.size() == 2 and safe.all(func(p:Vector3):return Vector3i(world.to_local(p).floor()) != Vector3i(8,1,8)),"planner avoids pallet support")
 var occupied_box := bounds(2,occupied.position)
 check(safe_bounds.all(func(box:AABB):return not box.intersects(occupied_box)),"planner avoids existing physical resource bounds")
 var pending_bounds: Array[AABB] = []
 world.get_node("VoxelPathfinder")._ordinary_pending = true
 var fallback := world.plan_refund_positions([2,2],[seed,seed],pending_bounds)
 check(fallback.size() == 2 and pending_bounds.size() == 2,"unfinished graph preserves bounded physical fallback instead of losing outputs")
 world.get_node("VoxelPathfinder")._ordinary_pending = false
 world.position = Vector3(30,5,7)
 var shifted_bounds: Array[AABB] = []
 var shifted := world.plan_refund_positions([2],[world.to_global(local_seed)],shifted_bounds)
 check(shifted.size() == 1 and world.to_local(shifted[0]).y < 2.0 and shifted[0].x > 30,"planner returns world positions after a translated world origin")
 scene.free()
 print("%s: refund placement contracts (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
