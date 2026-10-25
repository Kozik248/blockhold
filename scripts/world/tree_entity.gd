class_name TreeEntity
extends Node3D
var faction_id: int = Faction.Id.NEUTRAL

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Osobna encja środowiska: nie zajmuje miejsca w tablicy wokseli.
## cell oznacza SOLIDNE podłoże pod pniem, tak jak w nawigacji pracownika.

const WOOD_MATERIAL: Catalog.BlockType = Catalog.BlockType.WOOD_LOG
const LOG_COUNT := 3
@export_enum("tree", "fiber_plant") var harvest_kind: String = "tree"

func harvest_count() -> int: return 2 if harvest_kind == "fiber_plant" else LOG_COUNT
func harvest_material() -> Catalog.BlockType:
	return Catalog.Economy.material_for_key("plant_fiber") as Catalog.BlockType if harvest_kind == "fiber_plant" else WOOD_MATERIAL
func obstacle_height() -> int: return 1 if harvest_kind == "fiber_plant" else 3
var cell := Vector3i.ZERO
var voxel_world: Node3D
var _removed := false


func serialize() -> Dictionary:
	var record := {"cell": cell, "position": global_position, "transform": global_transform}
	if harvest_kind != "tree": record.harvest_kind = harvest_kind
	return record


## Po configure(world, data.cell); indeks drzew i maskę A* odtwarza świat.
func deserialize(data: Dictionary) -> void:
	cell = data.get("cell", cell)
	harvest_kind = data.get("harvest_kind", "tree")
	_removed = false
	var saved_transform: Transform3D = data.get("transform", global_transform)
	global_transform = saved_transform
	global_position = data.get("position", saved_transform.origin)
	show()


func _ready() -> void:
	add_to_group("voxel_trees")


func configure(world: Node3D, support_cell: Vector3i) -> void:
	voxel_world = world
	if world.has_method("get_entity_id"):
		world.get_entity_id(self)
	cell = support_cell
	# Proceduralne podłoże używa pełnych kostek o wysokości 1 m.
	global_position = world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))


func is_available() -> bool:
	return not _removed and is_inside_tree() and not is_queued_for_deletion() \
		and is_instance_valid(voxel_world) and voxel_world.is_inside_tree() \
		and not voxel_world.is_queued_for_deletion() \
		and voxel_world.get_voxel_material(cell) > Catalog.BlockType.AIR


func chop(activated: Callable = Callable()) -> bool:
	if not is_available() or harvest_kind not in ["tree","fiber_plant"] or harvest_material() <= Catalog.BlockType.AIR:
		return false
	var drop_origin := global_position
	# Najpierw atomowo odłączamy encję i jej zadanie. Drugi drwal ani drugi
	# klik w tej samej klatce nie może uzyskać dodatkowej porcji drewna.
	_remove_tree()
	for i in range(harvest_count()):
		var offset := Vector3((i - 1) * 0.28, 0.65 + i * 0.58, 0.0) if harvest_kind == "tree" else Vector3((i - 0.5)*0.24,0.22+i*0.18,0.0)
		if activated.is_valid():
			voxel_world.get_debris_pool().request_spawn(harvest_material(), drop_origin + offset, false, {}, activated)
		else:
			voxel_world.spawn_debris(harvest_material(), drop_origin + offset)
	return true


func support_removed() -> void:
	# Utrata wyspy pod drzewem nie jest darmowym rąbaniem ani dodatkowym lootem.
	if not _removed:
		_remove_tree()


func _remove_tree() -> void:
	_removed = true
	hide()
	var pick := get_node_or_null("PickArea") as Area3D
	if pick != null:
		pick.collision_layer = 0
	_unregister()
	queue_free()


func _unregister() -> void:
	if not is_instance_valid(voxel_world):
		return
	# Świat usuwa indeks i maskę ZANIM powstaną kłody lub zniknie węzeł.
	if voxel_world.has_method("on_tree_removed"):
		voxel_world.on_tree_removed(self)
	var manager := voxel_world.get_node_or_null("TaskManager")
	if manager != null:
		manager.cancel_tree(get_instance_id())


func _exit_tree() -> void:
	# Także zewnętrzny queue_free/reset nie zostawia osieroconej rezerwacji.
	if not _removed:
		_removed = true
		_unregister()
