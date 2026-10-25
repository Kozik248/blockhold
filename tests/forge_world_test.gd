extends SceneTree
## World transactions: full Forge collision, exact salvage and rack inventory.
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const FORGE := Vector3i(7, 1, 7)
const RACK := Vector3i(5, 1, 8)
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	return scene


func _live(world: Node, material: C.BlockType) -> Array[Node]:
	var found: Array[Node] = []
	for body: Node in world.get_node("Debris").get_children():
		if not body.picked_up and not body.is_queued_for_deletion() and body.material_id == material:
			found.append(body)
	return found


func _run() -> void:
	await _test_forge_geometry_and_payment()
	_test_multi_cost_collapse()
	_test_charged_rack_destruction()
	_test_reset_inventory()
	print("%s: forge world (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_forge_geometry_and_payment() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var nav: Node = world.get_node("VoxelPathfinder")
	_check(world.place_blueprint(FORGE, C.BlockType.FORGE), "forge accepts a supported blueprint")
	_check(not world.request_craft(FORGE), "a ghost forge is not a production station")
	for wrong in [C.BlockType.STONE, [C.BlockType.STONE], [C.BlockType.STONE, C.BlockType.ORE], [C.BlockType.STONE, C.BlockType.STONE, C.BlockType.STONE], [C.BlockType.WOOD_PLANK, C.BlockType.WOOD_PLANK]]:
		_check(not world.commit_build(FORGE, wrong) and world.has_blueprint(FORGE),
			"incorrect type or quantity cannot materialize a forge: %s" % str(wrong))
	_check(world.commit_build(FORGE, [C.BlockType.STONE, C.BlockType.STONE]), "exactly two stones finalize a forge")
	_check(world.get_block_state(FORGE).materials == [C.BlockType.STONE, C.BlockType.STONE], "building records the complete paid material list")
	_check(world.is_crafting_station(FORGE), "completed forge enables production")
	_check(not nav.is_walkable(FORGE) and not nav._siege_support_available(FORGE),
		"forge top is unavailable to both civilian and siege navigation")
	_check(not nav.is_walkable(FORGE + Vector3i.DOWN), "forge occupies worker headroom above its foundation")
	await physics_frame
	await physics_frame
	var corner := Vector3(FORGE) + Vector3(0.03, 1.0, 0.03)
	var query := PhysicsRayQueryParameters3D.create(world.to_global(corner + Vector3.UP), world.to_global(corner + Vector3.DOWN), 2)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, corner.y),
		"Jolt collider fills the forge cell even in decorative gaps")
	_check(world.is_solid_at(corner - Vector3.UP * 0.02), "reach geometry agrees with the full forge collider")
	world.request_remove_voxel(FORGE)
	world._physics_process(1.0 / 60.0)
	var salvage := _live(world, C.BlockType.STONE)
	_check(salvage.size() == 2, "mining a forge returns exactly its two paid stones")
	_check(salvage.size() == 2 and salvage[0].global_position.distance_to(salvage[1].global_position) > 0.42,
		"two pieces of forge salvage spawn without overlap")
	_check(nav.is_walkable(FORGE + Vector3i.DOWN), "removing the forge restores its underlying passage")
	world.request_remove_voxel(FORGE)
	world._physics_process(1.0 / 60.0)
	_check(_live(world, C.BlockType.STONE).size() == 2, "repeated demolition cannot duplicate a forge's payment")
	scene.free()


func _test_multi_cost_collapse() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.place_blueprint(FORGE, C.BlockType.FORGE)
	world.commit_build(FORGE, [C.BlockType.STONE, C.BlockType.STONE])
	world.request_remove_voxel(FORGE + Vector3i.DOWN)
	world._physics_process(0.1)
	_check(world.get_voxel_material(FORGE) == C.BlockType.AIR, "forge disconnects when its foundation is mined")
	_check(_live(world, C.BlockType.STONE).size() == 3, "collapse returns two forge stones plus one mined foundation")
	world._physics_process(0.1)
	_check(_live(world, C.BlockType.STONE).size() == 3, "completed collapse wave cannot release its inventory twice")
	scene.free()


func _built_rack(world: Node) -> Node:
	world.place_blueprint(RACK, C.BlockType.WEAPON_RACK)
	world.commit_build(RACK, C.BlockType.WOOD_PLANK)
	return world.get_rack_at(RACK)


func _test_charged_rack_destruction() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var rack: Node = _built_rack(world)
	_check(rack != null and not rack.has_equipment() and not rack.get_node("Sword").visible,
		"a built rack begins empty in both its inventory and its visuals")
	_check(RackFixture.supply(world, rack), "rack receives one real sword via a supply receipt")
	_check(rack.has_equipment() and rack.get_node("Sword").visible, "a delivered sword is displayed by the rack")
	world.request_remove_voxel(RACK)
	world._physics_process(0.1)
	_check(_live(world, C.BlockType.SWORD).size() == 1 and _live(world, C.BlockType.WOOD_PLANK).size() == 1,
		"demolishing a stocked rack returns one sword and one structural plank")
	_check(world.get_rack_at(RACK) == null and not rack.has_equipment(), "removed rack cannot equip a worker")
	world.request_remove_voxel(RACK)
	world._physics_process(0.1)
	_check(_live(world, C.BlockType.SWORD).size() == 1, "rack demolition cannot repeat its equipment refund")
	world.place_blueprint(RACK, C.BlockType.WEAPON_RACK)
	world.commit_build(RACK, C.BlockType.WOOD_PLANK)
	var replacement: Node = world.get_rack_at(RACK)
	_check(replacement != null and replacement != rack and replacement.charges == 0,
		"replacement rack has a fresh instance and no inherited equipment")
	scene.free()


func _test_reset_inventory() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var rack: Node = _built_rack(world)
	_check(RackFixture.supply(world, rack), "reset fixture starts with a stored sword")
	world._generate_demo()
	_check(world.get_rack_at(RACK) == null and _live(world, C.BlockType.SWORD).is_empty(),
		"map reset removes both the previous rack and its inventory without a refund leak")
	world.preset = 5
	world._generate_demo()
	_check(world.get_weapon_rack().charges == 0, "legacy combat demo also starts with an empty rack")
	scene.free()
