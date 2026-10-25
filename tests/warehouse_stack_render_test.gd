extends SceneTree
## Optional Forward+ preview of four frozen objects of each resource category.
const Catalog = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	current_scene = scene
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_node("WorkerAI").hide()
	scene.get_node("HUD").hide()
	scene.get_node("MainHUD").hide()
	scene.get_node("PlayerController").set_process_input(false)
	scene.get_node("PlayerController").set_physics_process(false)
	var materials: Array[Catalog.BlockType] = [Catalog.BlockType.STONE, Catalog.BlockType.ORE, Catalog.BlockType.WOOD_LOG, Catalog.BlockType.WOOD_PLANK, Catalog.BlockType.SWORD]
	var names := ["Kamień", "Ruda", "Kłody", "Deski", "Miecze"]
	for i in range(5):
		var cell := Vector3i(3 + i * 2, 1, 11)
		world._register_block(cell, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	world._rebuild_static()
	for i in range(5):
		var cell := Vector3i(3 + i * 2, 1, 11)
		for slot in range(4):
			var body: Node = world.deposit_resource(materials[i], cell)
			_check(body != null and body.freeze and body.sleeping, "preview stack contains four frozen resources")
		var caption := Label3D.new()
		caption.text = names[i] + "\n4 / 4"
		caption.font_size = 38
		caption.pixel_size = 0.007
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.no_depth_test = true
		world.add_child(caption)
		caption.position = Vector3(cell) + Vector3(0.5, 0.35, 1.2)
	var rig: RTSCameraController = scene.get_node("CameraBase")
	rig.controls_enabled = false
	rig.set_view(world.to_global(Vector3(7.5, 1.75, 11.5)), 8.0, -30.0, 13.0, true)
	for frame in range(45):
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		_check(not picture.is_empty(), "GPU produced stack preview")
		_check(picture.save_png("res://output/warehouse-stacks.png") == OK, "preview exported")
	print("%s: warehouse stack render (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
