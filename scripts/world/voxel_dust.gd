class_name VoxelDust
extends Node3D
## Kosmetyczny, jednorazowy efekt. Nie ma kolizji ani fizycznych surowców.
## Configure PRZED add_child: one-shot uruchamia się dopiero w _ready().

enum Kind { BREAK, BUILD, HIT }
var kind: Kind = Kind.BREAK
var tint := Color("afc8cc")
var extent := Vector3.ONE
var _remaining := 0.95
static var _dust_mesh: QuadMesh
static var _shard_mesh: BoxMesh


func configure(color: Color, effect_kind: Kind = Kind.BREAK, size := Vector3.ONE) -> void:
	tint = color
	kind = effect_kind
	extent = size


func _ready() -> void:
	var subtle := kind != Kind.BREAK
	var dust := _burst("Dust", 8 if subtle else 16, 0.45 if subtle else 0.7, false)
	_burst("Shards", 5 if subtle else 8, 0.35 if subtle else 0.55, true)
	dust.finished.connect(queue_free)
	if kind == Kind.BUILD:
		_build_flash()
	# finished zależy od GPU; timer fizyki usuwa efekt także w headless
	# i po wyjściu poza ekran. Obie ścieżki kończą się queue_free().
	_remaining = dust.lifetime + 0.25


func _physics_process(delta: float) -> void:
	_remaining -= delta
	if _remaining <= 0.0:
		set_physics_process(false)
		queue_free()


func _burst(node_name: String, count: int, seconds: float, shards: bool) -> GPUParticles3D:
	var burst := GPUParticles3D.new()
	burst.name = node_name
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = count
	burst.lifetime = seconds
	burst.local_coords = false
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.visibility_aabb = AABB(-extent * 0.5 - Vector3.ONE * 2.0, extent + Vector3.ONE * 4.0)
	burst.draw_pass_1 = _particle_mesh(shards)
	if kind == Kind.BUILD:
		# Nowy blok jest już solidny: emitujemy ponad jego górną ścianą,
		# aby krótki błysk nie został schowany we wnętrzu geometrii.
		burst.position.y = extent.y * 0.5 + 0.08
	if not shards:
		burst.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extent * (0.2 if kind == Kind.HIT else 0.35)
	process.direction = Vector3.UP
	process.spread = 100.0 if shards else 70.0
	process.initial_velocity_min = 0.65 if shards else 0.35
	process.initial_velocity_max = 2.0 if shards else 1.1
	process.gravity = Vector3(0, -4.0 if shards else -0.4, 0)
	process.scale_min = 0.6
	process.scale_max = 1.5
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.color = tint if shards else tint.lightened(0.3)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.95 if shards else 0.65))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	burst.process_material = process
	add_child(burst)
	burst.restart()
	burst.emitting = true
	return burst


static func _particle_mesh(shards: bool) -> Mesh:
	if shards:
		if _shard_mesh == null:
			_shard_mesh = BoxMesh.new()
			_shard_mesh.size = Vector3.ONE * 0.075
			_shard_mesh.material = _draw_material()
		return _shard_mesh
	if _dust_mesh == null:
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2.ONE * 0.38
		var material := _draw_material()
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0))
		var texture := GradientTexture2D.new()
		texture.width = 32
		texture.height = 32
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		material.albedo_texture = texture
		_dust_mesh.material = material
	return _dust_mesh


static func _draw_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _build_flash() -> void:
	# Osobna nakładka: nie skalujemy ArrayMesh świata ani jego kolizji.
	var flash := MeshInstance3D.new()
	flash.name = "BuildFlash"
	var box := BoxMesh.new()
	box.size = extent * 1.015
	var material := _draw_material()
	material.albedo_color = Color(tint, 0.24)
	box.material = material
	flash.mesh = box
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flash)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * 1.08, 0.3).from(Vector3.ONE * 1.02)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.3)

