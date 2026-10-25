extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Vision = preload("res://scripts/combat/unit_line_of_sight.gd")
const G = preload("res://scripts/world/segment_geometry.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _expected(world: VoxelWorldManager, gate: Vector3i, start: Vector3, finish: Vector3) -> float:
	# Engine intersection of each actual collider, independent of the tracer.
	var nearest := INF
	var delta := finish-start
	var axis := delta.abs().max_axis_index()
	for box: AABB in world.get_cell_collision_boxes(gate):
		if box.has_point(start): return 0.0
		var point: Variant = box.intersects_segment(start,finish)
		if point != null: nearest = minf(nearest,(point[axis]-start[axis])/delta[axis])
	return nearest
func _line(scene: Node3D, world: VoxelWorldManager, start: Vector3, finish: Vector3) -> void:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0,0.15,0.1)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,material)
	mesh.surface_add_vertex(world.to_global(start))
	mesh.surface_add_vertex(world.to_global(finish))
	mesh.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	scene.add_child(instance)
func _gate_case(rotation: int) -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var gate := Vector3i(8,1,8)
	world._register_block(gate,C.BlockType.GATE,rotation,C.BlockType.WOOD_PLANK,[6,6,6])
	Fixture.sync(world)
	var placement := C.placement_transform(C.BlockType.GATE,rotation,gate)
	var start := placement*Vector3(0.5,0.85,-5.5)
	var finish := placement*Vector3(0.5,0.85,5.5)
	var before_id: int = world._entity_registry.next_id
	var health: float = world.get_workers()[0].health
	var result := Vision.first_contact(world,start,finish)
	_check(result.valid and result.hit and result.anchor == gate and absf(result.t-_expected(world,gate,start,finish)) < 0.00001,"swept segment hits nearest actual closed gate face at rotation %d"%rotation)
	_check(result.point.is_equal_approx(start.lerp(finish,result.t)),"contact point reconstructed in local world coordinates %d"%rotation)
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":true})).accepted == 1,"ordinary command opens tested portal %d"%rotation)
	result = Vision.first_contact(world,start,finish)
	_check(result.valid and not result.hit and result.t == -1.0,"open portal center remains empty despite occupied prefab cells %d"%rotation)
	for x: float in [0.075,0.925]:
		var post_start := placement*Vector3(x,0.85,-5.5)
		var post_finish := placement*Vector3(x,0.85,5.5)
		result = Vision.first_contact(world,post_start,post_finish)
		_check(result.hit and result.anchor == gate and absf(result.t-_expected(world,gate,post_start,post_finish)) < 0.00001,"fast segment cannot tunnel through thin rotated post %d/%s"%[rotation,x])
	var raised_start := placement*Vector3(0.5,1.85,-5.5)
	var raised_finish := placement*Vector3(0.5,1.85,5.5)
	_check(Vision.first_contact(world,raised_start,raised_finish).hit,"raised segment contacts actual top beam %d"%rotation)
	var corner_start := placement*Vector3(0.14,0.85,-0.005)
	var corner_finish := placement*Vector3(0.16,0.85,0.015)
	_check(Vision.first_contact(world,corner_start,corner_finish).hit,"sub-centimeter corner crossing retained %d"%rotation)
	var old := world.transform
	world.transform = Transform3D(Basis(Vector3.UP,0.37).scaled(Vector3(1.1,0.9,1.2)),Vector3(17,0,-13))
	var local_start := world.to_local(world.to_global(raised_start))
	var local_finish := world.to_local(world.to_global(raised_finish))
	_check(Vision.first_contact(world,local_start,local_finish).hit,"world translation rotation and scale preserve local contact %d"%rotation)
	world.transform = old
	for iteration in range(100): Vision.first_contact(world,start,finish)
	_check(world._entity_registry.next_id == before_id and world.get_workers()[0].health == health,"queries allocate no authoritative IDs and apply no damage %d"%rotation)
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK,"normal world checkpoint accepts unchanged geometry schema %d"%rotation)
	_check(not Vision.first_contact(world,start,finish).hit and Vision.first_contact(world,raised_start,raised_finish).hit,"restored portal retains empty center and beam contact %d"%rotation)
	if DisplayServer.get_name() != "headless" and rotation == 0:
		root.size = Vector2i(1280,720)
		var hit := Vision.first_contact(world,raised_start,raised_finish)
		_line(scene,world,raised_start,hit.point)
		scene.get_node("CameraBase").set_process(false)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5,1.2,8.5)),40.0,-24.0,14.0,true)
		scene.get_node("MainHUD").set_status("Otwarta brama: przejście pod belką pozostaje wolne.")
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/segment-contact.png") == OK,"GPU captures real portal and line ending at actual beam")
	scene.free()
func _selection_case() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var player := scene.get_node("PlayerController") as PlayerController
	var first := world.get_workers()[0] as WorkerAI
	first.reset_to(Vector3i(4,0,3))
	var second := Fixture.extra_worker(world,Vector3i(4,0,6))
	second.autonomy_enabled = false
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.0
	camera.far = 40.0
	scene.add_child(camera)
	camera.global_position = world.to_global(Vector3(4.5,1.85,14.5))
	camera.look_at(first.global_position+Vector3.UP*0.85)
	camera.make_current()
	await physics_frame
	await process_frame
	await physics_frame
	var screen := camera.unproject_position(first.global_position+Vector3.UP*0.85)
	var before_id: int = world._entity_registry.next_id
	_check(first.collision_layer == 0 and second.collision_layer == 0,"native actors remain outside masked raycast layers")
	_check(player._pick_capsule_actor(screen,[first,second]) == second and player._pick_capsule_actor(screen,[second,first]) == second,"live picking selects closest mask-zero capsule independent of candidate order")
	camera.far = 3.0
	_check(player._pick_capsule_actor(screen,[first,second]) == null,"live picker excludes capsules beyond finite camera segment")
	camera.far = 40.0
	var collider := second.get_node("CollisionShape3D") as CollisionShape3D
	collider.transform = Transform3D(Basis.from_euler(Vector3(0.3,0.2,0.1)).scaled(Vector3.ONE*1.3),Vector3(0,0.85,0))
	await physics_frame
	_check(player._pick_capsule_actor(screen,[first,second]) == second,"live picker accepts actual rotated uniformly scaled capsule transform")
	var local_start := Vector3(0,0,2)
	var local_finish := Vector3(0,0,-2)
	var shape := collider.shape as CapsuleShape3D
	var fraction := G.transformed_capsule_entry(collider.to_global(local_start),collider.to_global(local_finish),shape,collider.global_transform)
	_check(absf(fraction-(2.0-shape.radius)/4.0) < 0.00001,"real actor capsule yields first contact in world segment fraction")
	_check(world._entity_registry.next_id == before_id,"live picking and transformed query allocate no IDs")
	scene.free()
func _run() -> void:
	for rotation in range(4): await _gate_case(rotation)
	await _selection_case()
	print("%s: segment contact physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
