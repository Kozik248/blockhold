extends Node3D
## Światło jest wspólne dla sceny, mgła występuje tylko POD latającą wyspą.
## world_reset ponownie dopasowuje objętość po regeneracji i zmianie presetu.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const VoidFogShader := preload("res://scripts/world/void_fog.gdshader")

@export_range(0.0, 0.1, 0.001) var void_fog_density := 0.025
@export_range(0.25, 0.65, 0.01) var fog_top_fraction := 0.5
@export_range(1.1, 2.5, 0.1) var fog_horizontal_span := 1.5

var _world: Node3D
var _environment: Environment
var _fog: FogVolume
var _graphics_settings := {"ssao": true, "volumetric_fog": true}
var _graphics_capabilities := {"ssao": true, "volumetric_fog": true}


func _ready() -> void:
	var environment_node := get_node("../WorldEnvironment") as WorldEnvironment
	# Oddzielny Resource dla każdej instancji Main (np. restart i testy).
	_environment = environment_node.environment.duplicate(true) as Environment
	environment_node.environment = _environment
	_fog = FogVolume.new()
	_fog.name = "VoidFog"
	_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var fog_material := ShaderMaterial.new()
	fog_material.shader = VoidFogShader
	fog_material.set_shader_parameter("density", void_fog_density)
	_fog.material = fog_material
	add_child(_fog)
	_world = get_node("../VoxelWorldManager") as Node3D
	_world.connect("world_reset", _on_world_reset)
	configure_for_world(_world)
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		settings.register_lighting(self)


func _on_world_reset() -> void:
	configure_for_world(_world)


func configure_for_world(world: Node3D) -> void:
	if _fog == null or _environment == null or world == null:
		return
	var island_active := int(world.get("preset")) == 7
	_apply_environment_options(island_active)
	# Globalna gęstość zero: szczyt, pracownicy i kamera nie toną we mgle.
	_environment.volumetric_fog_density = 0.0
	var dimensions := Vector3(Integrity.DIMENSIONS)
	var sun := get_node_or_null("../Sun") as DirectionalLight3D
	if sun != null:
		# Cover the overview camera as well as the far edge of a 128-wide island.
		sun.directional_shadow_max_distance = maxf(160.0, maxf(dimensions.x, dimensions.z) * 2.5)
	var top_y := dimensions.y * fog_top_fraction
	var bottom_y := -dimensions.y * 0.5
	_fog.size = Vector3(dimensions.x * fog_horizontal_span,
		top_y - bottom_y, dimensions.z * fog_horizontal_span)
	_fog.global_position = world.to_global(Vector3(dimensions.x * 0.5,
		(top_y + bottom_y) * 0.5, dimensions.z * 0.5))
	var fog_material := _fog.material as ShaderMaterial
	fog_material.set_shader_parameter("density", void_fog_density)
	# Długość obejmuje wyspę również podczas oglądania jej z daleka.
	_environment.volumetric_fog_length = maxf(160.0, dimensions.length() * 1.6)


func apply_graphics_settings(values: Dictionary, capabilities: Dictionary) -> void:
	# Manager wywołuje to też podczas prawdziwej pauzy. Tylko ta klasa posiada
	# lokalny Resource Environment i może ustalić, czy świat ma mgłę wyspy.
	_graphics_settings = values.duplicate()
	_graphics_capabilities = capabilities.duplicate()
	if _world != null:
		_apply_environment_options(int(_world.get("preset")) == 7)


func _apply_environment_options(island_active: bool) -> void:
	_environment.ssao_enabled = bool(_graphics_settings.get("ssao", true)) \
		and bool(_graphics_capabilities.get("ssao", true))
	var fog_enabled := island_active and bool(_graphics_settings.get("volumetric_fog", true)) \
		and bool(_graphics_capabilities.get("volumetric_fog", true))
	_fog.visible = fog_enabled
	_environment.volumetric_fog_enabled = fog_enabled


func _exit_tree() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		settings.unregister_lighting(self)
