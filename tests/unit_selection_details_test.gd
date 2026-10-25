extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Details = preload("res://scripts/ui/unit_selection_details.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	worker.set_physics_process(false)
	var before := world.serialize()
	var first := Details.capture([worker])
	_check(first.count == 1 and first.health == 100 and first.maximum == 100 and first.injured == 0, "single civilian exposes actual health")
	_check(first.text.contains("100/100") and first.text.contains("Cywil"), "single selection includes readable class and HP")
	_check(world.serialize() == before, "inspector does not allocate item IDs or mutate save state")
	worker.health = 73
	worker.state = WorkerAI.State.EQUIPPING
	worker.carried_material = C.BlockType.WOOD_PLANK
	var changed := Details.capture([worker])
	_check(changed.health == 73 and changed.injured == 1 and changed.equipping == 1 and changed.carrying == 1, "damage, equipment approach and cargo are actual snapshot facts")
	_check(changed.text.contains("73/100") and changed.tooltip.contains("Ładunek"), "damaged selection exposes readable cargo detail")
	var second := Fixture.extra_worker(world,Vector3i(5,0,3))
	second.max_health = 150
	second.health = 150
	second.set_physics_process(false)
	var group := Details.capture([worker,second,worker])
	_check(group.count == 2 and group.health == 223 and group.maximum == 250 and group.injured == 1, "group sums unique members with their own maximum HP")
	_check(group.text.contains("223/250") and group.text.contains("1/2"), "group separates aggregate HP from injured member count")
	second.faction_id = Faction.Id.HOSTILE
	_check(Details.capture([worker,second]).count == 1, "foreign actors cannot expose inspector information")
	second.faction_id = Faction.Id.PLAYER
	second.health = 0
	_check(Details.capture([worker,second]).count == 1, "dead selection members are omitted")
	var freed := Node3D.new()
	freed.free()
	_check(Details.capture([null,freed,scene]).count == 0, "missing, freed and unrelated objects are ignored")
	_check(Details.capture([]).text.is_empty(), "empty selection clears stale details")
	worker.carried_material = C.BlockType.AIR
	worker.state = WorkerAI.State.IDLE
	worker.health = 100
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK, "inspected source still restores through normal validation")
	var restored := world.get_workers()[0] as WorkerAI
	_check(Details.capture([restored]).health == restored.health and Details.capture([worker]).count == 0, "load uses restored actors and rejects retired references")
	scene.free()
	print("%s: unit selection details (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
