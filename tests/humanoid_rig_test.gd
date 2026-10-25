extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	var body := worker.get_node("MeshInstance3D") as MeshInstance3D
	_check(body.has_node("HumanoidRig"), "ordinary worker scene creates the articulated humanoid instead of a capsule")
	if not body.has_node("HumanoidRig"):
		scene.free()
		print("FAIL: humanoid rig (%d checks, %d failures)." % [checks,failures])
		quit(1)
		return
	var rig: Node3D = body.get_node("HumanoidRig")
	var collider := worker.get_node("CollisionShape3D") as CollisionShape3D
	var collision_rest := collider.transform
	_check(body.mesh is BoxMesh and rig.skeleton.get_bone_count() == 6, "model has a torso and six actual Skeleton3D bones")
	_check(rig.limbs.mesh.get_surface_count() == 1 and rig.limbs.skin.get_bind_count() == 6 and rig.limbs.extra_cull_margin >= 0.5, "all moving limbs use one skinned mesh and six binds")
	_check(collider.shape is CapsuleShape3D and is_equal_approx(collider.shape.radius,0.28) and is_equal_approx(collider.shape.height,1.7), "physical capsule keeps its authored dimensions")
	_check(rig.find_children("*","CollisionObject3D",true,false).is_empty(), "cosmetic bones add no collision or navigation bodies")
	rig.pose(0.0,false,0.0,false,false)
	var updates: int = rig.pose_updates
	for repeat in range(120): rig.pose(0.0,false,0.0,false,false)
	_check(rig.pose_updates == updates, "unchanged idle pose does not dirty the skeleton every tick")
	var before := worker.serialize()
	worker._feedback.update_motion(true,0.12)
	var left: Quaternion = rig.skeleton.get_bone_pose_rotation(4)
	var right: Quaternion = rig.skeleton.get_bone_pose_rotation(5)
	_check(left.get_euler().x * right.get_euler().x < 0.0, "walk pose alternates real leg bones")
	_check(worker.serialize() == before and collider.transform == collision_rest, "posing limbs changes no logical state, inventory IDs or collider")
	worker._feedback.reset_pose()
	_check(rig.skeleton.get_bone_pose_rotation(4).is_equal_approx(Quaternion.IDENTITY), "reset returns legs to bind rotation")
	_check(worker.move_to(Vector3i(7,0,3)), "worker begins an ordinary native Jolt path")
	var start := worker.global_position
	for tick in range(12):
		await physics_frame
		await process_frame
	_check(worker.global_position.x > start.x and absf(worker._feedback._facing - PI*0.5) < 0.01, "actual movement faces the visual model along the route")
	_check(collider.transform == collision_rest and worker.global_basis.is_equal_approx(Basis.IDENTITY), "visual facing leaves the authoritative body transform and collision orientation unchanged")
	worker.abort_task("test stop")
	_check(rig.skeleton.get_bone_pose_rotation(4).is_equal_approx(Quaternion.IDENTITY) and worker._feedback._facing == 0.0, "interrupt clears limb phase and transient facing")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK, "normal snapshot restores with reconstructed visual rig")
	worker = world.get_workers()[0]
	worker.set_physics_process(false)
	body = worker.get_node("MeshInstance3D")
	rig = body.get_node("HumanoidRig")
	_check(rig.skeleton.get_bone_count() == 6 and not saved.workers[0].has("skeleton"), "animation remains derived visual state rather than a new save payload")
	var logical := worker.serialize()
	worker._feedback.set_working(true)
	worker._feedback._set_lean(deg_to_rad(worker.work_tilt_degrees) * 0.5)
	_check(rig.skeleton.get_bone_pose_rotation(2).get_euler().x < -0.5, "work cycle moves actual arm bones")
	_check(worker.serialize() == logical, "work animation alone cannot advance or create a production task")
	worker._feedback.reset_pose()
	# Cargo pose reads existing cargo but cannot create or transfer any resource.
	worker.carried_material = C.BlockType.STONE
	worker._show_carried_resource()
	var cargo_id := worker.get_carried_resource_id()
	worker._feedback.update_motion(false,0.0)
	_check(rig.skeleton.get_bone_pose_rotation(2).get_euler().x < -0.8 and worker.get_carried_resource_id() == cargo_id, "hands hold existing cargo without modifying its identity")
	worker.carried_material = C.BlockType.AIR
	worker._carry_visual.hide()
	worker._feedback.reset_pose()
	var knight := Fixture.extra_worker(world,Vector3i(6,0,3))
	knight.set_physics_process(false)
	knight.role = WorkerAI.Role.KNIGHT
	knight._apply_role_visual()
	knight.role_changed.emit(knight.role)
	var knight_rig: Node3D = knight.get_node("MeshInstance3D/HumanoidRig")
	_check(knight_rig.style == "knight" and knight.get_node("Sword").visible and knight.get_node("Shield").visible, "class refresh updates armor palette alongside existing weapon visuals")
	var second := Fixture.extra_worker(world,Vector3i(8,0,3))
	second.set_physics_process(false)
	var second_rig: Node3D = second.get_node("MeshInstance3D/HumanoidRig")
	_check(rig.limbs.mesh == second_rig.limbs.mesh and rig.skeleton != second_rig.skeleton, "instances share immutable mesh resources but own independent skeletons")
	worker._feedback.update_motion(true,0.10)
	_check(second_rig.skeleton.get_bone_pose_rotation(4).is_equal_approx(Quaternion.IDENTITY), "one worker's animation cannot move another worker's bones")
	worker._feedback.reset_pose()
	var shared: Material = second.get_node("MeshInstance3D").material_override
	_check(body.material_override == shared, "civilian role materials are shared until a local effect needs a copy")
	worker.take_damage(1)
	_check(body.material_override != shared and second.get_node("MeshInstance3D").material_override == shared and shared.albedo_color == Color(0.12,0.7,0.4), "one worker's hit cannot recolor its shared civilian neighbors")
	await create_timer(0.25).timeout
	_check(body.material_override == shared, "completed flash restores shared role material and batching")
	worker.take_damage(1)
	worker.role = WorkerAI.Role.KNIGHT
	worker._apply_role_visual()
	worker.role_changed.emit(worker.role)
	var new_role_material: Material = body.material_override
	await create_timer(0.25).timeout
	_check(body.material_override == new_role_material and body.material_override.albedo_color == Color(0.28,0.48,0.95), "old flash completion cannot restore stale colors over a newer class")
	world.get_enemy_spawner().spawn_cell = Vector3i(10,0,3)
	var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
	_check(enemy != null, "native enemy fixture spawns")
	if enemy != null:
		enemy.set_physics_process(false)
		_check(enemy.get_node("MeshInstance3D/HumanoidRig").style == "hostile" and enemy.health == enemy.max_health, "enemy has a distinct hostile model without changing its combat stats")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,800)
		scene.get_node("MainHUD").hide()
		scene.get_node("HUD").hide()
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(6,0.8,3)),20,-25,9,true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/humanoid-rig.png") == OK, "GPU captures actual civilian, knight and hostile skeletons in the game world")
	scene.free()
	await process_frame
	print("%s: humanoid rig (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
