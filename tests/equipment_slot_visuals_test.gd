extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/equipment_loadout_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Loadout = preload("res://scripts/economy/equipment_loadout.gd")
const Visuals = preload("res://scripts/system/equipment_visuals.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+text)
func _own(worker: WorkerAI, world: VoxelWorldManager, key: String) -> void:
	var items: Array = []
	for item: Dictionary in Equipment.items_for(key):
		var value := item.duplicate(true)
		value.resource_id = world.reserve_resource_id()
		items.append(value)
	worker.role = WorkerAI.Role.KNIGHT
	worker._equipment_loadout = Loadout.create(key,items)
	worker.equipment_resource_id = Loadout.weapon_id(worker._equipment_loadout)
	worker._apply_role_visual()
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(Data.install(),"fixture catalog installs")
	var catalog := Data.catalog()
	var entry: Dictionary = catalog.equipment[1].duplicate(true)
	entry.key = "knight.fixture_allslots"
	entry.items = [{"slot":"weapon","item":"sword"},{"slot":"off_hand","item":"fixture_shield"}]
	for slot: String in Visuals.PARTS: entry.items.append({"slot":slot,"item":"fixture_helmet"})
	catalog.equipment.append(entry)
	_check(Equipment.load_data(catalog),"all eight distinct slots are fixture-defined")
	var worker := world.get_workers()[0] as WorkerAI
	_own(worker,world,entry.key)
	var next_id: int = world._entity_registry.next_id
	var snapshot := worker.serialize()
	for slot: String in Visuals.PARTS:
		var visual := worker.get_node(NodePath(Visuals.PARTS[slot])) as MeshInstance3D
		_check(visual.visible and visual.mesh == Visuals.mesh_for(slot),"owned slot uses shared original mesh "+slot)
		_check(visual.find_children("*","CollisionObject3D",true,false).is_empty(),"slot adds no collider "+slot)
	var count := worker.get_child_count()
	for repeat in range(40): worker._apply_role_visual()
	_check(worker.serialize() == snapshot and world._entity_registry.next_id == next_id and worker.get_child_count() == count,"repeated refresh preserves snapshot, IDs and bounded node count")
	var peer := Fixture.extra_worker(world,Vector3i(11,0,8),false)
	_own(peer,world,entry.key)
	_check(peer.get_node("WornHead").mesh == worker.get_node("WornHead").mesh and peer.get_node("WornBody").mesh == worker.get_node("WornBody").mesh,"peers share meshes and materials")
	worker._equipment_loadout.items.pop_back()
	worker._apply_role_visual()
	_check(not worker.get_node("WornHead").visible and not worker.get_node("Shield").visible,"incomplete custom manifest cannot grant cosmetic worn slots")
	worker.role = WorkerAI.Role.CIVILIAN
	worker._apply_role_visual()
	_check(Visuals.PARTS.values().all(func(value): return not worker.get_node(NodePath(value)).visible),"civilian hides every retained slot node")
	worker._equipment_loadout.clear()
	worker.role = WorkerAI.Role.KNIGHT
	worker._apply_role_visual()
	_check(worker.get_node("Sword").visible and worker.get_node("Shield").visible and not worker.get_node("WornHead").visible,"legacy sword-only silhouette retains historical cosmetic shield")
	scene.free()
	print("%s: equipment slot visuals (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
