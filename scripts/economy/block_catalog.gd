class_name BlockCatalog
extends Node
const Economy = preload("res://scripts/economy/economy_catalog.gd")
## Scene registry initialized once on the main thread. Runtime workers receive
## immutable value snapshots; gameplay never scans prefab Nodes for metadata.
## Persistent byte IDs: never renumber these when editing scenes or save formats.
## Trees are separate entities; GOLD is the historical demo support, not a trunk.
enum BlockType {
	AIR = 0,
	DIRT = 1,
	STONE = 2,
	ORE = 3,
	GOLD = 4,
	WOOD_LOG = 5,
	WOOD_PLANK = 6,
	SWORD = 7,
	# Byte 8 remains reserved; large blocks occupy two cells with the same ID.
	LARGE_BLOCK = 9,
	STOCKPILE = 10,
	STAIRS = 11,
	WEAPON_RACK = 12,
	CHOPPING_BLOCK = 13,
	FORGE = 14,
	LABORATORY = 206,
	ORANGE_CRYSTAL = 225,
	ALCHEMIST_BACKPACK = 226,
	ALCHEMIST_BONNET = 227,
	ROPE_BRIDGE = 205,
	MACHINE_SHOP = 204,
	CROSSBOW = 222,
	CROSSBOW_POUCH = 223,
	CROSSBOW_KEPI = 224,
	ANVIL = 203,
	SHIELD = 219,
	HELMET = 220,
	COG = 221,
	POLEAXE = 217,
	KETTLE_HAT = 218,
	FURNACE = 202,
	FUEL_CRYSTAL = 214,
	IRON_INGOT = 215,
	GLASS_INGOT = 216,
	WORKBENCH = 201, # New station; no reuse of historical custom IDs.
	LOOM = 200, # Builtin extension; historical CUSTOM=15 is unchanged.
	GATE = 240,
	GATE_OPEN = 241,
	CUSTOM = 15, # First extension ID; authored prefabs can still use 15..255.
}
const SMALL: BlockType = BlockType.STONE # Compatibility aliases for old scripts.
const BRICK: BlockType = BlockType.LARGE_BLOCK
const STOCKPILE: BlockType = BlockType.STOCKPILE
const STOCKPILE_HEIGHT := 0.15
const STAIRS: BlockType = BlockType.STAIRS
const WEAPON_RACK: BlockType = BlockType.WEAPON_RACK
const CHOPPING_BLOCK: BlockType = BlockType.CHOPPING_BLOCK
const FORGE: BlockType = BlockType.FORGE
const WOOD_LOG: BlockType = BlockType.WOOD_LOG
const WOOD_PLANK: BlockType = BlockType.WOOD_PLANK
const SWORD: BlockType = BlockType.SWORD
const RESOURCE_TO_MATERIAL := [BlockType.STONE, BlockType.ORE, BlockType.WOOD_LOG,
	BlockType.WOOD_PLANK, BlockType.SWORD]
const DEFAULT_CATALOG := "res://scenes/block_catalog.tscn"
const BUILD_CATEGORY_ORDER := ["Kamień", "Drewno", "Funkcjonalne"]
const ROTATION_COUNT := 4
const STONE := Color("8cabb5")
const STONE_LIGHT := Color("afc8cc")
const GREEN := Color("426950")
const GREEN_LIGHT := Color("60845a")
const WOOD := Color("714b32")
const WOOD_LIGHT := Color("a3794a")
const METAL := Color("ccdadd")
const FUEL := Color("eaa541")
const GOLD := Color("d4af61")
const EARTH := Color("8c7950")
const ORE := Color("bf8952")
const PLANK := Color("dbb77e")
@export var block_scenes: Array[PackedScene] = []
static var BUILDABLE_IDS: Array[BlockType] = []
static var _definitions: Dictionary[BlockType, Dictionary] = {}
static var _build_categories: Array[String] = []
static var _build_category_ids: Dictionary[String, Array] = {}
static var _build_sections: Dictionary[String, Dictionary] = {}
static var _initialized := false
static var registry_revision: int = 0
static var last_errors := PackedStringArray()
static var _terrain_materials: Dictionary[BlockType, StandardMaterial3D] = {}
static var _resource_materials: Dictionary[BlockType, StandardMaterial3D] = {}
static var _resource_meshes: Dictionary[BlockType, Mesh] = {}
static var _resource_shapes: Dictionary[BlockType, Shape3D] = {}
static var _resource_revision := -1
static var _build_materials: Dictionary[BlockType, Array] = {}
static var _build_materials_revision := -1


func _ready() -> void:
	rebuild_registry(block_scenes)


static func _ensure() -> void:
	if not _initialized:
		if OS.get_thread_caller_id() != OS.get_main_thread_id():
			push_error("BlockCatalog must be initialized on the main thread; workers use snapshot_mesher_definitions().")
			return
		reload_defaults()


static func reload_defaults() -> bool:
	var scene := load(DEFAULT_CATALOG) as PackedScene
	if scene == null:
		return false
	var catalogue := scene.instantiate()
	var scenes: Array[PackedScene] = catalogue.block_scenes.duplicate()
	catalogue.free()
	return rebuild_registry(scenes)


static func rebuild_registry(scenes: Array[PackedScene]) -> bool:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		push_error("BlockCatalog scene extraction is restricted to the main thread.")
		return false
	var collected: Dictionary[BlockType, Dictionary] = {}
	last_errors = PackedStringArray()
	for scene: PackedScene in scenes:
		var record := _read_scene(scene)
		if record.is_empty():
			continue
		var block_type := int(record.id) as BlockType
		if collected.has(block_type):
			last_errors.append("Duplicate block ID %d: %s" % [int(record.id), scene.resource_path])
		else:
			collected[block_type] = record
	if not last_errors.is_empty() or collected.is_empty():
		for message: String in last_errors:
			push_error("BlockCatalog: " + message)
		if collected.is_empty():
			push_error("BlockCatalog: no valid definitions.")
		return false
	_definitions = collected
	BUILDABLE_IDS.clear()
	for id: BlockType in _definitions:
		if _definitions[id].get("build_visible", true): BUILDABLE_IDS.append(id)
	_rebuild_build_groups()
	_initialized = true
	registry_revision += 1
	return true


static func register_scene(scene: PackedScene) -> bool:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		push_error("BlockCatalog scene registration is restricted to the main thread.")
		return false
	_ensure()
	last_errors = PackedStringArray()
	var record := _read_scene(scene)
	if record.is_empty() or _definitions.has(record.get("id", -1)):
		if not record.is_empty():
			last_errors.append("Duplicate block ID %d" % int(record.id))
		return false
	var block_type := int(record.id) as BlockType
	_definitions[block_type] = record
	if record.get("build_visible", true): BUILDABLE_IDS.append(block_type)
	_rebuild_build_groups()
	registry_revision += 1
	return true


static func _read_scene(scene: PackedScene) -> Dictionary:
	# Lazy load avoids a preload cycle: BlockDefinition exports our enum type.
	var definition_script: GDScript = load("res://scripts/economy/block_definition.gd")
	var result: Dictionary = definition_script.read_scene(scene)
	if result.has("error"):
		last_errors.append("%s: %s" % [scene.resource_path if scene != null else "<null scene>", str(result.error)])
		return {}
	# Resolve optional editor metadata once. Legacy and custom prefabs without
	# labels still receive a deterministic place in the build selector.
	var category := str(result.get("build_category", "")).strip_edges()
	if category.is_empty():
		var cost: Dictionary = result.cost
		if result.is_functional:
			category = "Funkcjonalne"
		elif cost.has(BlockType.STONE):
			category = "Kamień"
		elif cost.has(BlockType.WOOD_PLANK):
			category = "Drewno"
		else:
			category = "Kamień"
	var subcategory := str(result.get("build_subcategory", "")).strip_edges()
	if subcategory.is_empty():
		subcategory = "Inne" if result.is_functional else "Podstawowe"
	result.build_category = category
	result.build_subcategory = subcategory
	var recipes := Economy.recipes_for_station(int(result.id), scene.resource_path)
	result.craft_recipes = recipes
	var recipe: Dictionary = recipes[0] if not recipes.is_empty() else {}
	if not recipe.is_empty():
		result.craft_inputs = Economy.legacy_inputs(recipe)
		result.craft_output = Economy.material_for_key(recipe.outputs[0].resource)
		result.craft_output_count = int(recipe.outputs[0].quantity)
		result.craft_seconds = _recipe_seconds(recipe)
		result.craft_work_units = int(recipe.get("work_units",0))
		result.recipe_key = str(recipe.key)
		result.recipe_version = int(recipe.version)
	return result


static func _rebuild_build_groups() -> void:
	_build_categories.clear()
	_build_category_ids.clear()
	_build_sections.clear()
	for block_type: BlockType in BUILDABLE_IDS:
		var record: Dictionary = _definitions[block_type]
		var category: String = record.build_category
		var subcategory: String = record.build_subcategory
		if not _build_category_ids.has(category):
			_build_category_ids[category] = []
			_build_sections[category] = {}
		_build_category_ids[category].append(block_type)
		if not _build_sections[category].has(subcategory):
			_build_sections[category][subcategory] = []
		_build_sections[category][subcategory].append(block_type)
	for category: String in BUILD_CATEGORY_ORDER:
		if _build_category_ids.has(category):
			_build_categories.append(category)
	for category: String in _build_category_ids:
		if not _build_categories.has(category):
			_build_categories.append(category)


static func buildable_ids() -> Array[BlockType]:
	_ensure()
	return BUILDABLE_IDS.duplicate()


## Build selector metadata comes from the cached prefab registry. Returned
## arrays are copies; callers can filter them without modifying the catalogue.
static func build_category(block_type: BlockType) -> String:
	_ensure()
	return str(_definitions.get(block_type, {}).get("build_category", ""))


static func build_subcategory(block_type: BlockType) -> String:
	_ensure()
	return str(_definitions.get(block_type, {}).get("build_subcategory", ""))


static func build_categories() -> Array[String]:
	_ensure()
	return _build_categories.duplicate()


static func build_subcategories(category: String) -> Array[String]:
	_ensure()
	var sections: Array[String] = []
	sections.assign((_build_sections.get(category, {}) as Dictionary).keys())
	return sections


static func build_ids_in_category(category: String, subcategory: String = "") -> Array[BlockType]:
	_ensure()
	var ids: Array[BlockType] = []
	if subcategory.is_empty():
		ids.assign(_build_category_ids.get(category, []))
	else:
		ids.assign((_build_sections.get(category, {}) as Dictionary).get(subcategory, []))
	return ids


static func is_buildable(block_type: BlockType) -> bool:
	_ensure()
	return _definitions.has(block_type)


static func definition(block_type: BlockType) -> Dictionary:
	_ensure()
	return (_definitions.get(block_type, {}) as Dictionary).duplicate(true)


static func get_scene(block_type: BlockType) -> PackedScene:
	_ensure()
	return _definitions.get(block_type, {}).get("scene") as PackedScene


static func is_functional(block_type: BlockType) -> bool:
	_ensure()
	return bool(_definitions.get(block_type, {}).get("is_functional", false))


static func navigation_obstacle(block_type: BlockType) -> bool:
	_ensure()
	return bool(_definitions.get(block_type, {}).get("nav_obstacle", false))


static func walk_surface_height(block_type: BlockType) -> float:
	_ensure()
	return float(_definitions.get(block_type, {}).get("walk_surface_height", 1.0))


static func instantiate_preview(block_type: BlockType) -> Node3D:
	var scene := get_scene(block_type)
	if scene == null:
		return null
	var wrapper := Node3D.new()
	wrapper.name = "PrefabPreview"
	wrapper.process_mode = Node.PROCESS_MODE_DISABLED
	var instance := scene.instantiate() as Node3D
	_sanitize_preview(instance)
	instance.position += _definitions[block_type].anchor_offset
	wrapper.add_child(instance)
	wrapper.set_meta("block_id", block_type) # Stable metadata key used by previews.
	return wrapper


static func _sanitize_preview(node: Node) -> void:
	for child: Node in node.get_children():
		_sanitize_preview(child)
	for info: Dictionary in node.get_signal_list():
		for connection: Dictionary in node.get_signal_connection_list(info.name):
			node.disconnect(info.name, connection.callable)
	for group: StringName in node.get_groups():
		node.remove_from_group(group)
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is CollisionObject3D:
		node.collision_layer = 0
		node.collision_mask = 0
	if node is CollisionShape3D:
		node.disabled = true
	if node is Area3D:
		node.monitoring = false
		node.monitorable = false
	if node is RigidBody3D:
		node.freeze = true
		node.sleeping = true
	if node is Timer:
		node.autostart = false
		node.stop()
	if node is AnimationPlayer:
		node.autoplay = ""
		node.stop()
	if node is GPUParticles3D or node is CPUParticles3D:
		node.emitting = false
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		node.autoplay = false
		node.stop()
	if node is Light3D:
		node.visible = false
	node.set_script(null)


static func snapshot_mesher_definitions() -> Dictionary:
	_ensure()
	var snapshot: Dictionary[BlockType, Dictionary] = {}
	for id: BlockType in _definitions:
		var data: Dictionary = _definitions[id]
		snapshot[id] = {
			"is_functional": data.is_functional, "greedy_cube": data.greedy_cube,
			"dimensions": data.dimensions, "surfaces": data.surfaces.duplicate(true),
			"collision_faces": data.collision_faces.duplicate(), "color": data.color,
		}
	return snapshot


static func mesh_material(block_type: BlockType, material_index: int) -> Material:
	_ensure()
	var materials: Array = _definitions.get(block_type, {}).get("materials", [])
	return materials[material_index] if material_index >= 0 and material_index < materials.size() else null


static func display_name(block_type: BlockType) -> String:
	_ensure()
	return str(_definitions.get(block_type, {}).get("name", "Nieznany blok"))


static func build_cost(block_type: BlockType) -> Dictionary[BlockType, int]:
	_ensure()
	var cost: Dictionary[BlockType, int] = {}
	cost.assign(_definitions.get(block_type, {}).get("cost", {}))
	return cost


static func build_material(block_type: BlockType) -> BlockType:
	var cost := build_cost(block_type)
	return int(cost.keys()[0]) as BlockType if not cost.is_empty() else BlockType.AIR


static func build_materials(block_type: BlockType) -> Array[int]:
	# Kolejka pyta o koszt każdego projektu w każdym przeglądzie, więc listę
	# składników rozwijamy raz na typ i raz na rewizję katalogu.
	_ensure()
	if _build_materials_revision != registry_revision:
		_build_materials_revision = registry_revision
		_build_materials.clear()
	if not _build_materials.has(block_type):
		var materials: Array[int] = []
		var cost := build_cost(block_type)
		for material_id: BlockType in cost:
			for _index in range(int(cost[material_id])):
				materials.append(material_id)
		_build_materials[block_type] = materials
	var result: Array[int] = []
	result.assign(_build_materials[block_type])
	return result


static func cost_text(block_type: BlockType) -> String:
	var parts := PackedStringArray()
	var cost := build_cost(block_type)
	for material_id: BlockType in cost:
		parts.append("%d × %s" % [int(cost[material_id]), resource_name(material_id)])
	return " + ".join(parts) if not parts.is_empty() else "Brak receptury"


static func resource_name(material_id: BlockType) -> String:
	return Economy.name_for_material(int(material_id))


## An explicit unknown/foreign key never falls back to another product.
## An empty key retains the prefab's legacy/default recipe.
static func craft_recipe_keys(block_type: BlockType) -> Array[String]:
	_ensure()
	var result: Array[String] = []
	for recipe: Dictionary in _definitions.get(block_type, {}).get("craft_recipes", []):
		result.append(str(recipe.key))
	return result


static func _craft_definition(block_type: BlockType, recipe_key: String) -> Dictionary:
	_ensure()
	var definition: Dictionary = _definitions.get(block_type, {})
	if recipe_key.is_empty():
		return definition
	for recipe: Dictionary in definition.get("craft_recipes", []):
		if recipe.key == recipe_key:
			return {"craft_inputs": Economy.legacy_inputs(recipe),
				"craft_output": Economy.material_for_key(recipe.outputs[0].resource),
				"craft_output_count": int(recipe.outputs[0].quantity),
				"craft_seconds": _recipe_seconds(recipe), "craft_work_units": int(recipe.get("work_units",0))}
	return {}


static func craft_inputs(block_type: BlockType, recipe_key: String = "") -> Array[int]:
	_ensure()
	var inputs: Array[int] = []
	inputs.assign(_craft_definition(block_type, recipe_key).get("craft_inputs", []))
	return inputs


static func craft_output_material(block_type: BlockType, recipe_key: String = "") -> BlockType:
	_ensure()
	return int(_craft_definition(block_type, recipe_key).get("craft_output", BlockType.AIR)) as BlockType


static func craft_output_count(block_type: BlockType, recipe_key: String = "") -> int:
	_ensure()
	return int(_craft_definition(block_type, recipe_key).get("craft_output_count", 0))


static func craft_seconds(block_type: BlockType = BlockType.CHOPPING_BLOCK, recipe_key: String = "") -> float:
	_ensure()
	return float(_craft_definition(block_type, recipe_key).get("craft_seconds", 2.0 if recipe_key.is_empty() else 0.0))


static func craft_text(block_type: BlockType, recipe_key: String = "") -> String:
	var counts: Dictionary[BlockType, int] = {}
	for input: int in craft_inputs(block_type, recipe_key):
		var material := input as BlockType
		counts[material] = int(counts.get(material, 0)) + 1
	if counts.is_empty():
		return "Brak receptury"
	var parts := PackedStringArray()
	for material: BlockType in counts:
		parts.append("%d %s" % [int(counts[material]), resource_name(material)])
	var output := craft_output_material(block_type, recipe_key)
	var output_name := "deski" if output == BlockType.WOOD_PLANK and craft_output_count(block_type, recipe_key) == 2 else resource_name(output)
	return "%s → %d %s" % [" + ".join(parts), craft_output_count(block_type, recipe_key), output_name]


static func resource_material(block_type: BlockType) -> BlockType:
	# Functional IDs describe an object, not an index in the raw-resource palette.
	if is_resource_material(block_type):
		return block_type
	return build_material(block_type)


static func is_resource_material(material_id: BlockType) -> bool:
	# IDs 1/4 remain valid for old PoC fixtures. Natural island drops are 2/3/5.
	return not Economy.key_for_material(int(material_id)).is_empty()


const ORANGE_CRYSTAL_COLOR := Color(1.0,0.46,0.08,1.0)

static func terrain_color(material_id: BlockType) -> Color:
	match material_id:
		BlockType.DIRT: return EARTH
		BlockType.STONE: return STONE
		BlockType.ORE: return ORE
		BlockType.GOLD: return GOLD
		BlockType.FUEL_CRYSTAL: return FUEL
		BlockType.ORANGE_CRYSTAL: return ORANGE_CRYSTAL_COLOR
		BlockType.ALCHEMIST_BACKPACK: return Color("636d45")
		BlockType.ALCHEMIST_BONNET: return Color("d7cf99")
		BlockType.CROSSBOW: return Color("876440")
		BlockType.CROSSBOW_POUCH: return Color("566f82")
		BlockType.CROSSBOW_KEPI: return Color("426a89")
		BlockType.SHIELD: return Color("8697a0")
		BlockType.HELMET: return Color("adb8be")
		BlockType.COG: return Color("87959d")
		BlockType.POLEAXE: return Color("8e999d")
		BlockType.KETTLE_HAT: return Color("a5afb2")
		BlockType.IRON_INGOT: return Color("9ba9ad")
		BlockType.GLASS_INGOT: return Color("8cdad9")
		BlockType.WOOD_LOG: return WOOD
		BlockType.WOOD_PLANK: return PLANK
		BlockType.SWORD: return METAL
	match Economy.key_for_material(int(material_id)):
		"plant_fiber": return Color(0.79,0.77,0.59)
		"rope": return Color(0.66,0.46,0.25)
		"fabric": return Color(0.87,0.82,0.66)
		"bow": return Color(0.43,0.24,0.10)
		"quiver": return Color(0.53,0.32,0.16)
		"cap": return Color(0.69,0.62,0.40)
	return STONE_LIGHT if is_resource_material(material_id) else Color.TRANSPARENT


static func terrain_material(material_id: BlockType) -> StandardMaterial3D:
	# Separate ore surfaces retain metalness even when a chunk uses vertex colors.
	if not _terrain_materials.has(material_id):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.28 if material_id == BlockType.ORE else 0.9
		material.metallic = 0.72 if material_id == BlockType.ORE else 0.0
		_terrain_materials[material_id] = material
	return _terrain_materials[material_id]


static func resource_visual_material(material_id: BlockType) -> StandardMaterial3D:
	_sync_resource_definitions()
	if not _resource_materials.has(material_id):
		var material := StandardMaterial3D.new()
		material.albedo_color = terrain_color(material_id)
		material.roughness = 0.27 if material_id in [BlockType.ORE, BlockType.GOLD, BlockType.SWORD] else 0.82
		material.metallic = 0.8 if material_id in [BlockType.ORE, BlockType.GOLD, BlockType.SWORD] else 0.0
		_resource_materials[material_id] = material
	return _resource_materials[material_id]


static func resource_mesh(material_id: BlockType) -> Mesh:
	_sync_resource_definitions()
	if _resource_meshes.has(material_id):
		return _resource_meshes[material_id]
	var mesh: Mesh
	if material_id == BlockType.WOOD_LOG:
		mesh = _create_log_mesh()
	elif material_id == BlockType.SWORD:
		mesh = _create_sword_mesh()
	elif material_id == BlockType.WOOD_PLANK:
		var plank := BoxMesh.new()
		plank.size = Vector3(0.38, 0.12, 0.38)
		plank.material = resource_visual_material(material_id)
		mesh = plank
	elif material_id in [BlockType.ORANGE_CRYSTAL,BlockType.ALCHEMIST_BACKPACK,BlockType.ALCHEMIST_BONNET]:
		mesh = _create_laboratory_resource_mesh(material_id)
	elif material_id in [BlockType.CROSSBOW,BlockType.CROSSBOW_POUCH,BlockType.CROSSBOW_KEPI]:
		mesh = _create_machine_shop_resource_mesh(material_id)
	elif material_id in [BlockType.SHIELD,BlockType.HELMET,BlockType.COG]:
		mesh = _create_anvil_resource_mesh(material_id)
	elif material_id in [BlockType.POLEAXE,BlockType.KETTLE_HAT]:
		mesh = _create_halberdier_resource_mesh(material_id)
	elif material_id in [BlockType.FUEL_CRYSTAL,BlockType.IRON_INGOT,BlockType.GLASS_INGOT]:
		mesh = _create_furnace_resource_mesh(material_id)
	elif Economy.key_for_material(int(material_id)) in ["bow","quiver","cap"]:
		mesh = _create_workbench_resource_mesh(material_id)
	elif Economy.key_for_material(int(material_id)) in ["plant_fiber","rope","fabric"]:
		mesh = _create_fiber_resource_mesh(material_id)
	elif material_id in [BlockType.ORE, BlockType.GOLD]:
		var ore := SphereMesh.new()
		ore.radius = 0.2
		ore.height = 0.4
		ore.radial_segments = 6
		ore.rings = 3
		ore.material = resource_visual_material(material_id)
		mesh = ore
	else:
		var stone := BoxMesh.new()
		stone.size = Economy.resource_for_material(int(material_id)).get("collider_size",Vector3.ONE * 0.4)
		stone.material = resource_visual_material(material_id)
		mesh = stone
	_resource_meshes[material_id] = mesh
	return mesh


static func resource_shape(material_id: BlockType) -> Shape3D:
	_sync_resource_definitions()
	if not _resource_shapes.has(material_id):
		var shape := BoxShape3D.new()
		# Conservative boxes prevent rolling logs from endlessly waking stockpiles.
		# Magazyn wyrównuje orientację i układa stos według wysokości shape.
		shape.size = Economy.resource_for_material(int(material_id)).get("collider_size", Vector3.ONE * 0.4)
		_resource_shapes[material_id] = shape
	return _resource_shapes[material_id]


static func _sync_resource_definitions() -> void:
	Economy.group_count() # Initializes the catalogue before comparing its revision.
	if _resource_revision == Economy.revision: return
	_resource_meshes.clear()
	_resource_shapes.clear()
	_resource_materials.clear()
	_resource_revision = Economy.revision


static func _create_sword_mesh() -> ArrayMesh:
	# Centered and lying flat, with one shared surface for debris and carried
	# equipment. The entire shape fits a centered stockpile column.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(surface, AABB(Vector3(-0.035, -0.025, -0.08), Vector3(0.07, 0.05, 0.27)), METAL)
	_append_box(surface, AABB(Vector3(-0.11, -0.04, -0.10), Vector3(0.22, 0.08, 0.025)), GOLD)
	_append_box(surface, AABB(Vector3(-0.025, -0.025, -0.19), Vector3(0.05, 0.05, 0.09)), WOOD)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.3
	material.metallic = 0.65
	surface.set_material(material)
	return surface.commit()


static func _create_log_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var bark := CylinderMesh.new()
	bark.top_radius = 0.12
	bark.bottom_radius = 0.12
	bark.height = 0.38
	bark.radial_segments = 8
	bark.cap_top = false
	bark.cap_bottom = false
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The primitive's Y axis becomes horizontal Z, centered on its body origin.
	surface.append_from(bark, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	surface.set_material(resource_visual_material(BlockType.WOOD_LOG))
	surface.commit(mesh)
	var cut := CylinderMesh.new()
	cut.top_radius = 0.12
	cut.bottom_radius = 0.12
	cut.height = 0.001
	cut.radial_segments = 8
	var end_material := StandardMaterial3D.new()
	end_material.albedo_color = Color("cfac75")
	end_material.roughness = 0.9
	var ends := SurfaceTool.new()
	ends.begin(Mesh.PRIMITIVE_TRIANGLES)
	for direction in [-1.0, 1.0]:
		ends.append_from(cut, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, direction * 0.1895)))
	ends.set_material(end_material)
	ends.commit(mesh)
	return mesh


static func footprint(block_type: BlockType, rotation: int = 0) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if not is_buildable(block_type):
		return result
	var dimensions := dimensions(block_type)
	var quarter_turn := normalize_rotation(rotation)
	var minimum := Vector3i.ZERO
	for x in range(dimensions.x):
		for y in range(dimensions.y):
			for z in range(dimensions.z):
				var offset := _rotate_cell(Vector3i(x, y, z), quarter_turn)
				minimum = minimum.min(offset)
				result.append(offset)
	for index in range(result.size()):
		# Rebase rotated integer offsets to the placement anchor. This keeps
		# every occupied cell nonnegative while preserving all four directions.
		result[index] -= minimum
	return result


static func placement_transform(block_type: BlockType, rotation: int, cell: Vector3i) -> Transform3D:
	var orientation := _rotation_basis(rotation)
	var dimensions := Vector3(dimensions(block_type))
	var minimum := Vector3.ZERO
	# Rotate the eight geometric corners, not the cell indices. A voxel rotated
	# 90 degrees around its origin also needs its one-unit width translated.
	for x in range(2):
		for y in range(2):
			for z in range(2):
				var corner := orientation * (Vector3(x, y, z) * dimensions)
				minimum = minimum.min(corner)
	return Transform3D(orientation, Vector3(cell) - minimum)


static func required_support_cells(block_type: BlockType, rotation: int = 0) -> Array[Vector3i]:
	_ensure()
	var result: Array[Vector3i] = []
	var contacts: Array = _definitions.get(block_type, {}).get("required_support_cells", [])
	if contacts.is_empty(): return result
	var size := dimensions(block_type)
	var minimum := Vector3i.ZERO
	for x in [0, size.x - 1]:
		for z in [0, size.z - 1]:
			minimum = minimum.min(_rotate_cell(Vector3i(x, 0, z), normalize_rotation(rotation)))
	for contact: Vector3i in contacts:
		result.append(_rotate_cell(contact, normalize_rotation(rotation)) - minimum)
	return result


static func dimensions(block_type: BlockType) -> Vector3i:
	_ensure()
	return _definitions.get(block_type, {}).get("dimensions", Vector3i.ZERO)


static func _dimensions(block_type: BlockType) -> Vector3i:
	return dimensions(block_type)


static func geometry_boxes(block_type: BlockType) -> Array[AABB]:
	_ensure()
	var boxes: Array[AABB] = []
	boxes.assign(_definitions.get(block_type, {}).get("geometry_boxes", []))
	return boxes


static func create_mesh(block_type: BlockType) -> ArrayMesh:
	_ensure()
	return _definitions[block_type].mesh if _definitions.has(block_type) else ArrayMesh.new()


## Quarter turns around +Y: 0, 90, 180, 270 degrees. Reverse scroll and save
## data use the same normalization as the footprint and visual transform.
static func normalize_rotation(rotation: int) -> int:
	return posmod(rotation, ROTATION_COUNT)


static func _rotate_cell(cell: Vector3i, rotation: int) -> Vector3i:
	# Exact right-handed Y rotation (x,z) -> (z,-x), without float rounding.
	match normalize_rotation(rotation):
		1:
			return Vector3i(cell.z, cell.y, -cell.x)
		2:
			return Vector3i(-cell.x, cell.y, -cell.z)
		3:
			return Vector3i(-cell.z, cell.y, cell.x)
	return cell


static func _rotation_basis(rotation: int) -> Basis:
	# Integer axes keep quarter turns exact; no tiny sin/cos residue at borders.
	return Basis(Vector3(_rotate_cell(Vector3i.RIGHT, rotation)), Vector3.UP,
		Vector3(_rotate_cell(Vector3i.BACK, rotation)))


static func _append_box(surface: SurfaceTool, box: AABB, color: Color) -> void:
	var primitive := BoxMesh.new()
	primitive.size = box.size
	var arrays: Array = primitive.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var center := box.get_center()
	# Reuse Godot's outward normals and clockwise face winding.
	for index: int in indices:
		surface.set_color(color)
		surface.set_normal(normals[index])
		surface.add_vertex(vertices[index] + center)

static func craft_work_units(block_type: BlockType, recipe_key: String = "") -> int:
	_ensure()
	var definition: Dictionary = _definitions.get(block_type,{})
	if recipe_key.is_empty(): return int(definition.get("craft_work_units",0))
	for recipe: Dictionary in definition.get("craft_recipes",[]):
		if recipe.key == recipe_key: return int(recipe.get("work_units",0))
	return 0

static func craft_work_text(block_type: BlockType, recipe_key: String = "") -> String:
	var heat := craft_heat_profile(block_type,recipe_key)
	if not heat.is_empty(): return "Ciepło: %d · %.2f s" % [int(heat.units),craft_seconds(block_type,recipe_key)]
	var units := craft_work_units(block_type,recipe_key)
	return "Uderzenia: %d" % units if units > 0 else "%.2f s" % craft_seconds(block_type,recipe_key)

static func _create_fiber_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key := Economy.key_for_material(int(material_id))
	if key == "rope":
		var coil := TorusMesh.new()
		coil.inner_radius = 0.10
		coil.outer_radius = 0.14
		coil.rings = 12
		coil.ring_segments = 6
		for y: float in [-0.024,0.024]: surface.append_from(coil,0,Transform3D(Basis.IDENTITY,Vector3(0,y,0)))
	elif key == "fabric":
		var fold := BoxMesh.new()
		fold.size = Vector3(0.31,0.022,0.30)
		for index in range(3): surface.append_from(fold,0,Transform3D(Basis.IDENTITY,Vector3((index-1)*0.008,(index-1)*0.025,0)))
	else:
		var tuft := SphereMesh.new()
		tuft.radius = 0.055
		tuft.height = 0.11
		tuft.radial_segments = 6
		tuft.rings = 3
		for point: Vector3 in [Vector3(-0.06,0,-0.05),Vector3(0.06,0,-0.05),Vector3(-0.06,0,0.05),Vector3(0.06,0,0.05),Vector3(0,0.02,0)]:
			surface.append_from(tuft,0,Transform3D(Basis.IDENTITY,point))
	surface.set_material(resource_visual_material(material_id))
	surface.commit(mesh)
	return mesh

static func _create_workbench_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key := Economy.key_for_material(int(material_id))
	if key == "bow":
		var points := [Vector3(-0.07,0,-0.25),Vector3(0.04,0,-0.15),Vector3(0.08,0,0),Vector3(0.04,0,0.15),Vector3(-0.07,0,0.25)]
		for index in range(4):
			var delta: Vector3 = points[index+1]-points[index]
			var part := BoxMesh.new()
			part.size = Vector3(0.025,delta.length(),0.025)
			surface.append_from(part,0,Transform3D(Basis(Quaternion(Vector3.UP,delta.normalized())),(points[index]+points[index+1])*0.5))
		var cord := BoxMesh.new()
		cord.size = Vector3(0.008,0.008,0.5)
		surface.append_from(cord,0,Transform3D(Basis.IDENTITY,Vector3(-0.07,0,0)))
	elif key == "quiver":
		var shell := CylinderMesh.new()
		shell.top_radius = 0.075
		shell.bottom_radius = 0.06
		shell.height = 0.36
		shell.radial_segments = 8
		surface.append_from(shell,0,Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3.ZERO))
		var band := TorusMesh.new()
		band.inner_radius = 0.065
		band.outer_radius = 0.083
		band.rings = 12
		band.ring_segments = 6
		surface.append_from(band,0,Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,0,0.15)))
	else:
		var crown := SphereMesh.new()
		crown.radius = 0.125
		crown.height = 0.12
		crown.radial_segments = 12
		crown.rings = 4
		surface.append_from(crown,0,Transform3D.IDENTITY)
		var brim := CylinderMesh.new()
		brim.top_radius = 0.135
		brim.bottom_radius = 0.135
		brim.height = 0.015
		brim.radial_segments = 12
		surface.append_from(brim,0,Transform3D(Basis.IDENTITY,Vector3(0,-0.055,0)))
	surface.set_material(resource_visual_material(material_id))
	surface.commit(mesh)
	return mesh

static func _recipe_seconds(recipe: Dictionary) -> float:
	var process: Dictionary = recipe.get("processing",{})
	return float(process.units)*float(process.seconds_per_unit) if not process.is_empty() else float(recipe.get("work_seconds",0.0))
static func craft_heat_profile(block_type: BlockType,recipe_key: String = "") -> Dictionary:
	_ensure()
	var definition: Dictionary = _definitions.get(block_type,{})
	var selected := str(definition.get("recipe_key","")) if recipe_key.is_empty() else recipe_key
	for recipe: Dictionary in definition.get("craft_recipes",[]):
		if recipe.key == selected:
			var process: Dictionary = recipe.get("processing",{})
			if process.is_empty():return {}
			return {"version":1,"units":int(process.units),"seconds_per_unit":float(process.seconds_per_unit)}
	return {}
static func craft_heat_fuel(block_type: BlockType,recipe_key: String = "") -> int:
	_ensure()
	var definition: Dictionary = _definitions.get(block_type,{})
	var selected := str(definition.get("recipe_key","")) if recipe_key.is_empty() else recipe_key
	for recipe: Dictionary in definition.get("craft_recipes",[]):
		if recipe.key == selected:return Economy.material_for_key(str(recipe.get("processing",{}).get("fuel_resource","")))
	return 0


static func _create_furnace_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color := terrain_color(material_id)
	if material_id == BlockType.FUEL_CRYSTAL:
		var tip := Vector3(0,0.19,0)
		var bottom := Vector3(0,-0.15,0)
		var ring := [Vector3(-0.13,-0.02,-0.10),Vector3(0.13,-0.02,-0.10),Vector3(0.13,-0.02,0.10),Vector3(-0.13,-0.02,0.10)]
		for i in range(4):
			for triangle: Array in [[tip,ring[i],ring[(i+1)%4]],[bottom,ring[(i+1)%4],ring[i]]]:
				var normal: Vector3 = -(triangle[1]-triangle[0]).cross(triangle[2]-triangle[0]).normalized()
				for vertex: Vector3 in triangle:
					surface.set_normal(normal)
					surface.set_color(color)
					surface.add_vertex(vertex)
	else:
		_append_box(surface,AABB(Vector3(-0.18,-0.07,-0.10),Vector3(0.36,0.14,0.20)),color)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.metallic = 0.8 if material_id == BlockType.IRON_INGOT else 0.0
	material.roughness = 0.25 if material_id == BlockType.IRON_INGOT else 0.45
	if material_id == BlockType.GLASS_INGOT:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(1,1,1,0.72)
		material.roughness = 0.12
	surface.set_material(material)
	return surface.commit()


static func _create_halberdier_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var result := ArrayMesh.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = terrain_color(material_id)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("815331")
	wood.roughness = 0.9
	var shapes: Array[AABB] = []
	if material_id == BlockType.POLEAXE:
		shapes = [AABB(Vector3(-0.36,-0.025,-0.025),Vector3(0.72,0.05,0.05)),AABB(Vector3(0.20,-0.05,-0.11),Vector3(0.16,0.10,0.22)),AABB(Vector3(0.31,-0.04,-0.04),Vector3(0.06,0.08,0.08))]
	else:
		shapes = [AABB(Vector3(-0.17,-0.06,-0.17),Vector3(0.34,0.025,0.34)),AABB(Vector3(-0.12,-0.035,-0.12),Vector3(0.24,0.15,0.24))]
	for index in range(shapes.size()):
		var mesh := BoxMesh.new()
		mesh.size = shapes[index].size
		var arrays := mesh.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex in range(vertices.size()):vertices[vertex] += shapes[index].get_center()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(index,wood if material_id == BlockType.POLEAXE and index == 0 else steel)
	return result

static func _create_anvil_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var result := ArrayMesh.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = terrain_color(material_id)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var boxes: Array[AABB] = []
	if material_id == BlockType.SHIELD:
		boxes = [AABB(Vector3(-0.17,-0.035,-0.21),Vector3(0.34,0.07,0.42)),AABB(Vector3(-0.05,0.035,-0.05),Vector3(0.10,0.025,0.10))]
	elif material_id == BlockType.HELMET:
		boxes = [AABB(Vector3(-0.15,-0.12,-0.15),Vector3(0.30,0.22,0.30)),AABB(Vector3(-0.09,-0.10,0.15),Vector3(0.18,0.14,0.025))]
	else:
		boxes = [AABB(Vector3(-0.11,-0.05,-0.11),Vector3(0.22,0.10,0.22))]
		for side in range(4):
			var offset := Vector3(0.12 if side == 0 else (-0.16 if side == 1 else -0.04),-0.045,0.12 if side == 2 else (-0.16 if side == 3 else -0.04))
			boxes.append(AABB(offset,Vector3(0.04 if side < 2 else 0.08,0.09,0.08 if side < 2 else 0.04)))
	for box: AABB in boxes:
		var part := BoxMesh.new()
		part.size = box.size
		var arrays := part.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in range(vertices.size()):vertices[index] += box.get_center()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(result.get_surface_count()-1,steel)
	return result

static func _create_machine_shop_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var result := ArrayMesh.new()
	var finish := StandardMaterial3D.new()
	finish.albedo_color = terrain_color(material_id)
	finish.roughness = 0.65
	var boxes:Array[AABB] = []
	if material_id == BlockType.CROSSBOW:
		boxes = [AABB(Vector3(-0.035,-0.04,-0.23),Vector3(0.07,0.08,0.46)),AABB(Vector3(-0.20,-0.025,-0.13),Vector3(0.40,0.05,0.06)),AABB(Vector3(-0.18,0.02,0.06),Vector3(0.36,0.01,0.012))]
	elif material_id == BlockType.CROSSBOW_POUCH:
		boxes = [AABB(Vector3(-0.13,-0.10,-0.09),Vector3(0.26,0.20,0.18)),AABB(Vector3(-0.13,0.08,-0.10),Vector3(0.26,0.04,0.20))]
	else:
		boxes = [AABB(Vector3(-0.13,-0.09,-0.13),Vector3(0.26,0.18,0.26)),AABB(Vector3(-0.17,-0.10,-0.16),Vector3(0.34,0.035,0.31))]
	for box:AABB in boxes:
		var part := BoxMesh.new()
		part.size = box.size
		var arrays := part.get_mesh_arrays()
		var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in range(vertices.size()):vertices[index] += box.get_center()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(result.get_surface_count()-1,finish)
	return result

static func _create_laboratory_resource_mesh(material_id: BlockType) -> ArrayMesh:
	var result := ArrayMesh.new()
	var finish := StandardMaterial3D.new()
	finish.albedo_color = terrain_color(material_id)
	finish.roughness = 0.55 if material_id == BlockType.ORANGE_CRYSTAL else 0.9
	var boxes: Array[AABB] = []
	if material_id == BlockType.ORANGE_CRYSTAL:
		boxes = [AABB(Vector3(-0.08,-0.16,-0.08),Vector3(0.16,0.32,0.16)),AABB(Vector3(-0.14,-0.13,-0.06),Vector3(0.10,0.19,0.12)),AABB(Vector3(0.04,-0.13,-0.07),Vector3(0.10,0.23,0.14))]
	elif material_id == BlockType.ALCHEMIST_BACKPACK:
		boxes = [AABB(Vector3(-0.13,-0.16,-0.09),Vector3(0.26,0.32,0.18)),AABB(Vector3(-0.15,-0.10,0.03),Vector3(0.08,0.19,0.08)),AABB(Vector3(0.07,-0.10,0.03),Vector3(0.08,0.19,0.08)),AABB(Vector3(-0.08,0.13,-0.06),Vector3(0.16,0.045,0.12))]
	else:
		boxes = [AABB(Vector3(-0.12,-0.08,-0.12),Vector3(0.24,0.18,0.24)),AABB(Vector3(-0.16,-0.10,-0.16),Vector3(0.32,0.04,0.32)),AABB(Vector3(-0.04,0.08,-0.04),Vector3(0.08,0.04,0.08))]
	for box: AABB in boxes:
		var part := BoxMesh.new()
		part.size = box.size
		var arrays := part.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in range(vertices.size()):vertices[index] += box.get_center()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(result.get_surface_count()-1,finish)
	return result
