extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## --headless --path . --script res://tests/visual_feedback_test.gd
## Wariant renderowany: pomiń --headless i dodaj -- --capture.

const Worker = preload("res://scripts/ai/worker_ai.gd")
const Dust = preload("res://scripts/world/voxel_dust.gd")
var _checks := 0
var _failures := 0
var _capture := false


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _run() -> void:
	await _test_mining()
	await _test_collapse()
	await _test_build()
	await _test_animation()
	await _test_damage()
	await _test_budget_and_reset()
	print("%s: visual feedback (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _manual_worker_tick(worker: Node, delta: float) -> void:
	# CharacterBody3D.get_gravity/move_and_slide wymagają dostępnego stanu
	# solvera. Przy Jolt na osobnym wątku test też musi wejść w tick fizyki.
	await physics_frame
	worker._physics_process(delta)


func _fixture(preset: int = 3) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = preset
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	return scene


func _view(scene: Node, center: Vector3, size: float = 15.0) -> void:
	scene.get_node("CameraBase").set_view(center, 40.0, -35.0, size, true)


func _save(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://output/juice-%s.png" % name)
	_check(result == OK, "rendered %s frame exported" % name)


func _test_mining() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.position = Vector3(30, 7, -20)
	var cell := Vector3i(9, 1, 5)
	var expected: Vector3 = world.to_global(Vector3(cell) + Vector3.ONE * 0.5)
	world.request_remove_voxel(cell)
	world.request_remove_voxel(cell)
	_check(world.get_node("Effects").get_child_count() == 0, "request alone does not emit speculative dust")
	world._physics_process(1.0 / 60.0)
	var effects: Node = world.get_node("Effects")
	_check(effects.get_child_count() == 1, "duplicate removal emits exactly one burst after a real removal")
	var effect: Node = effects.get_child(0)
	_check(effect.global_position.is_equal_approx(expected), "dust follows the destroyed voxel in a translated world")
	_check(effect.tint == BlockCatalog.ORE and world.get_voxel_material(cell) == Catalog.BlockType.AIR, "ore-colored dust accompanies the committed world change")
	_check(effect.get_node("Dust").one_shot and effect.get_node("Dust").explosiveness == 1.0
		and effect.get_node("Shards").one_shot, "both GPU emitters are explosive one-shots")
	_check(effect.find_children("*", "CollisionObject3D", true, false).is_empty(), "dust has no physical collision or resource body")
	world.request_remove_voxel(cell)
	world._physics_process(1.0 / 60.0)
	_check(effects.get_child_count() == 1, "removing air does not emit another burst")
	_view(scene, expected, 10.0)
	await create_timer(0.13).timeout
	await _save("mine")
	await create_timer(1.0).timeout
	_check(effects.get_child_count() == 0, "effect self-removes without a GPU completion callback in headless")
	scene.free()


func _test_collapse() -> void:
	var scene := _fixture(0)
	var world: Node = scene.get_node("VoxelWorldManager")
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world._physics_process(0.05)
	_check(world.get_node("Effects").get_child_count() == world.feedback_effects_per_tick, "collapse respects the per-tick burst budget")
	var upper := false
	for effect in world.get_node("Effects").get_children():
		upper = upper or effect.position.y > 1.0
	_check(upper and not world._pending.is_empty(), "falling voxels emit dust while remaining collapse waves stay queued")
	_check(world.get_node("Debris").get_child_count() > 0, "particle budget does not suppress physical collapse debris")
	_view(scene, world.to_global(Vector3(8.5, 5, 8.5)), 22.0)
	await create_timer(0.35).timeout
	await _save("collapse")
	scene.free()


func _test_build() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var cell := Vector3i(7, 1, 7)
	_check(world.place_blueprint(cell), "construction fixture accepts a supported blueprint")
	_check(world.get_node("Effects").get_child_count() == 0, "planning a blueprint is not a completed building flash")
	_check(not world.commit_build(cell, Catalog.BlockType.ORE) and world.get_node("Effects").get_child_count() == 0,
		"wrong payment creates neither a solid block nor a flash")
	_check(world.commit_build(cell, Catalog.BlockType.STONE), "valid payment commits the block")
	var effect: Node = world.get_node("Effects").get_child(0)
	_check(effect.kind == Dust.Kind.BUILD and effect.has_node("BuildFlash"), "successful construction emits gold particles and a temporary flash")
	_check(world.get_voxel_material(cell) == Catalog.BlockType.STONE and not world.has_blueprint(cell)
		and world.get_node("VoxelPathfinder").is_walkable(cell), "build effect preserves occupancy and navigation updates")
	_view(scene, world.to_global(Vector3(cell) + Vector3(0.5, 0.0, 0.5)), 11.0)
	await create_timer(0.1).timeout
	await _save("build")
	var plate := Vector3i(7, 1, 8)
	_check(world.place_blueprint(plate, BlockCatalog.BlockType.STOCKPILE) and world.commit_build(plate, BlockCatalog.BlockType.WOOD_PLANK),
		"functional building also commits with its specific cost")
	var plate_effect: Node = world.get_node("Effects").get_child(world.get_node("Effects").get_child_count() - 1)
	_check(is_equal_approx(plate_effect.extent.y, BlockCatalog.STOCKPILE_HEIGHT)
		and is_equal_approx(plate_effect.position.y, plate.y + BlockCatalog.STOCKPILE_HEIGHT * 0.5),
		"flat warehouse flash follows its actual height and center")
	scene.free()


func _test_animation() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var visual: MeshInstance3D = worker.get_node("MeshInstance3D")
	var collider: CollisionShape3D = worker.get_node("CollisionShape3D")
	var rest := visual.transform
	var collision_rest := collider.transform
	worker.autonomy_enabled = false
	worker.carried_material = Catalog.BlockType.STONE
	worker._show_carried_resource()
	var carry: MeshInstance3D = worker.get_node("CarriedResource")
	var carry_rest := carry.position
	_check(worker.move_to(Vector3i(7, 0, 2)), "worker starts a real navigation route")
	var before: Vector3 = worker.global_position
	await _manual_worker_tick(worker, 0.08)
	_check(worker.global_position.distance_to(before) > 0.0 and visual.position.y > rest.origin.y,
		"actual forward movement bobs the visible capsule")
	# Kontakt Jolt uwzględnia safe_margin, więc origin nie musi być dokładnie
	# 1.0. Sprawdzamy przyczynowo, że sama zmiana pozy animacji nie rusza ciała.
	var physical_pose: Transform3D = worker.global_transform
	worker._feedback.update_motion(true, 0.02)
	_check(worker.global_transform.is_equal_approx(physical_pose) and collider.transform.is_equal_approx(collision_rest),
		"bobbing preserves logical feet and the collision transform")
	_check(is_equal_approx(carry.position.y - carry_rest.y, visual.position.y - rest.origin.y)
		and carry.scale.is_equal_approx(Vector3.ONE * 0.875), "carried resource follows the step without losing its configured scale")
	_view(scene, worker.global_position + Vector3.UP * 0.3, 9.0)
	await _save("walk")
	worker.abort_task("test: stop movement")
	_check(visual.transform.is_equal_approx(rest) and carry.position.is_equal_approx(carry_rest), "movement interrupt instantly restores resting offsets")
	worker.reset_to(Vector3i(8, 0, 5))
	worker.autonomy_enabled = true
	world.request_mine(Vector3i(9, 1, 5))
	worker.command_assign_marker(world.get_task_markers()[0])
	for _tick in range(10):
		await _manual_worker_tick(worker, 0.1)
		if worker.state == Worker.State.WORKING:
			break
	_check(worker.state == Worker.State.WORKING, "real mining job enters WORKING")
	var work_tween: Tween = worker._feedback._work_tween
	await _manual_worker_tick(worker, 0.01)
	_check(worker._feedback._work_tween == work_tween, "repeated work ticks reuse a single looping Tween")
	var work_feet: Vector3 = worker.global_position
	await create_timer(0.13).timeout
	_check(visual.rotation.x > 0.0 and visual.rotation.x <= deg_to_rad(worker.work_tilt_degrees) + 0.001,
		"physics Tween visibly leans the working capsule")
	_check(worker.global_position.is_equal_approx(work_feet) and collider.transform.is_equal_approx(collision_rest),
		"working tilt does not move the unit or its collider")
	_view(scene, worker.global_position + Vector3.UP * 0.3, 10.0)
	await _save("work")
	world.request_remove_voxel(Vector3i(8, 0, 5))
	world._physics_process(1.0 / 60.0)
	_check(worker.state != Worker.State.WORKING and visual.transform.is_equal_approx(rest), "destroyed work access cancels the tilt immediately")
	await create_timer(0.15).timeout
	_check(visual.transform.is_equal_approx(rest) and not work_tween.is_valid(), "killed work loop cannot reapply rotation after the interrupt")
	worker.reset_to(Vector3i(7, 0, 5))
	worker.state = Worker.State.WORKING
	await create_timer(0.1).timeout
	worker.take_damage(10000)
	_check(worker.state == Worker.State.DEAD and visual.transform.is_equal_approx(rest), "death also stops and resets a working animation")
	scene.free()


func _test_damage() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.get_home_crystal().reset_crystal(true)
	var spawner: Node = world.get_enemy_spawner()
	spawner.spawn_cell = Vector3i(8, 0, 4)
	var enemy: Node = spawner.spawn_enemy()
	enemy.set_physics_process(false)
	spawner.spawn_cell = Vector3i(10, 0, 4)
	var untouched: Node = spawner.spawn_enemy()
	untouched.set_physics_process(false)
	var enemy_mesh: MeshInstance3D = enemy.get_node("MeshInstance3D")
	var second_mesh: MeshInstance3D = untouched.get_node("MeshInstance3D")
	var original := (second_mesh.get_active_material(0) as StandardMaterial3D).albedo_color
	enemy.take_damage(20)
	_check(enemy.health == 60 and enemy_mesh.get_active_material(0).albedo_color != original, "valid enemy damage emits a visible hit flash without changing damage")
	_check(second_mesh.get_active_material(0).albedo_color == original, "hit material does not recolor other instances of the shared enemy mesh")
	_check(world.get_node("Effects").get_child_count() == 1, "one valid hit produces one impact burst")
	enemy.take_damage(0)
	_check(world.get_node("Effects").get_child_count() == 1, "rejected damage does not produce a misleading hit")
	var worker: Node = world.get_node("WorkerAI")
	worker.role = Worker.Role.KNIGHT
	worker._apply_role_visual()
	worker.take_damage(20)
	_check(worker.health == 80 and worker.get_node("MeshInstance3D").material_override.albedo_color == Color(1, 0.3, 0.3),
		"knight receives the same local hit flash")
	_view(scene, enemy.global_position + Vector3.UP * 0.3, 10.0)
	await _save("hit")
	await create_timer(0.25).timeout
	_check(enemy_mesh.get_active_material(0).albedo_color.is_equal_approx(original), "hit flash returns to its original material color")
	_check(worker.get_node("MeshInstance3D").material_override.albedo_color.is_equal_approx(Color(0.28, 0.48, 0.95)),
		"knight flash returns to the knight class color")
	scene.free()


func _test_budget_and_reset() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.feedback_effects_per_tick = 2
	world.max_feedback_effects = 3
	world._physics_process(1.0 / 60.0)
	var created := 0
	for x in range(8):
		if world.spawn_voxel_feedback(Vector3i(x, 1, 1), Catalog.BlockType.STONE) != null:
			created += 1
	_check(created == 2, "large bursts respect the per-tick creation budget")
	world._physics_process(1.0 / 60.0)
	world.spawn_voxel_feedback(Vector3i(4, 1, 1), Catalog.BlockType.STONE)
	_check(world.spawn_voxel_feedback(Vector3i(5, 1, 1), Catalog.BlockType.STONE) == null
		and world.get_node("Effects").get_child_count() == 3, "next tick cannot exceed the global active effect limit")
	world.visual_feedback_enabled = false
	_check(world.spawn_hit_feedback(Vector3.ZERO) == null, "cosmetic feedback can be disabled independently")
	world._generate_demo()
	for effect in world.get_node("Effects").get_children():
		_check(effect.is_queued_for_deletion(), "world reset retires old particle effects")
	await process_frame
	_check(world.get_node("Effects").get_child_count() == 0, "old-world effects are gone after reset")
	scene.free()

