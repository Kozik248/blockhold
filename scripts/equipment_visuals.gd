extends RefCounted
## Authored cosmetic slot markers. No inventory/resource identity operations.
const Loadout = preload("res://scripts/equipment_loadout.gd")
const Equipment = preload("res://scripts/equipment_catalog.gd")
const PARTS := {"head":"WornHead","body":"WornBody","back":"WornBack","accessory_1":"WornAccessory1","accessory_2":"WornAccessory2","ammunition":"WornAmmunition"}
const SIZES := {"head":Vector3(0.46,0.17,0.42),"body":Vector3(0.51,0.50,0.34),"back":Vector3(0.34,0.40,0.18),"accessory_1":Vector3(0.16,0.20,0.16),"accessory_2":Vector3(0.16,0.20,0.16),"ammunition":Vector3(0.18,0.42,0.18)}
const POSITIONS := {"head":Vector3(0,1.58,0),"body":Vector3(0,0.90,0),"back":Vector3(0,0.95,-0.26),"accessory_1":Vector3(-0.21,0.57,0.16),"accessory_2":Vector3(0.21,0.57,0.16),"ammunition":Vector3(0.21,1.03,-0.24)}
static var _meshes: Dictionary = {}
static func owned_slots(worker: Node3D) -> Dictionary:
	var result: Dictionary = {}
	if worker.get("role") != 1: return result
	var manifest: Dictionary = worker._equipment_loadout
	if not Loadout.valid(manifest,true): return result
	for item: Dictionary in manifest.items: result[item.slot] = true
	return result
static func mesh_for(slot: String) -> BoxMesh:
	if not PARTS.has(slot): return null
	if not _meshes.has(slot):
		var mesh := BoxMesh.new()
		mesh.size = SIZES[slot]
		var material := StandardMaterial3D.new()
		var metal := slot in ["head","body"]
		material.albedo_color = Color(0.42,0.52,0.66) if metal else Color(0.38,0.23,0.12)
		material.metallic = 0.75 if metal else 0.0
		material.roughness = 0.45 if metal else 0.9
		mesh.material = material
		_meshes[slot] = mesh
	return _meshes[slot]
static func apply(worker: Node3D) -> void:
	var slots := owned_slots(worker)
	var custom: bool = not worker._equipment_loadout.is_empty() and worker._equipment_loadout.get("key",Equipment.KNIGHT_KEY) != Equipment.KNIGHT_KEY
	var shield := worker.get_node_or_null("Shield") as MeshInstance3D
	if shield != null and custom: shield.visible = slots.has("off_hand")
	for slot: String in PARTS:
		var item := worker.get_node_or_null(NodePath(PARTS[slot])) as MeshInstance3D
		var show: bool = custom and slots.has(slot)
		if item == null and show:
			item = MeshInstance3D.new()
			item.name = PARTS[slot]
			item.mesh = mesh_for(slot)
			item.position = POSITIONS[slot]
			worker.add_child(item)
		if item != null: item.visible = show
