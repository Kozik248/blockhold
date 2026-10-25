extends RefCounted
## Session-local reversible planning. Completed construction is never undone.
const Library = preload("res://scripts/system/blueprint_library.gd")
const MAX_STEPS := 32
var undo_steps: Array[Dictionary] = []
var redo_steps: Array[Dictionary] = []

static func valid_targets(targets: Variant) -> bool:
	if not targets is Array or targets.is_empty() or targets.size() > Library.MAX_BLOCKS: return false
	var seen: Dictionary = {}
	for target: Variant in targets:
		if not target is Dictionary or target.size() != 2 or not target.get("cell") is Vector3i \
				or not target.get("construction_id") is int or target.construction_id <= 0 \
				or target.construction_id >= 9007199254740991 or seen.has(target.cell): return false
		seen[target.cell] = true
	return true

func clear() -> void:
	undo_steps.clear()
	redo_steps.clear()

func snapshot(world: Node, anchors: Array[Vector3i]) -> Array:
	var records: Array = []
	for anchor: Vector3i in anchors:
		var state: Dictionary = world.blueprint_states[anchor]
		records.append({"cell": anchor, "block": int(state.id), "rotation": int(state.rotation), "construction_id": int(state.construction_id)})
	return records

func record(action: String, records: Array) -> void:
	# A huge line remains valid gameplay but isn't retained unboundedly in undo.
	redo_steps.clear()
	if records.is_empty() or records.size() > Library.MAX_BLOCKS:
		undo_steps.clear()
		return
	var entries: Array = []
	for entry: Dictionary in records: entries.append({"cell": entry.cell, "block": entry.block, "rotation": entry.rotation})
	if Library.normalized(entries).is_empty():
		undo_steps.clear()
		return
	undo_steps.append({"action": action, "records": records.duplicate(true)})
	if undo_steps.size() > MAX_STEPS: undo_steps.pop_front()

func _remove(world: Node, records: Array) -> int:
	var targets: Array = []
	for record: Dictionary in records: targets.append({"cell": record.cell, "construction_id": record.construction_id})
	return world.cancel_blueprint_targets(targets, false)

func record_move(before: Array, after: Array) -> void:
	redo_steps.clear()
	undo_steps.append({"action": "move", "before": before.duplicate(true), "after": after.duplicate(true)})
	if undo_steps.size() > MAX_STEPS: undo_steps.pop_front()

func _swap(world: Node, step: Dictionary, undoing: bool) -> int:
	var source: Array = step.after if undoing else step.before
	var destination: Array = step.before if undoing else step.after
	var targets: Array = []
	for record: Dictionary in source: targets.append({"cell": record.cell, "construction_id": record.construction_id})
	var anchors: Array[Vector3i] = []
	var origin: Vector3i = destination[0].cell
	for record: Dictionary in destination:
		origin = origin.min(record.cell)
		anchors.append(record.cell)
	# Recover the relative turn between current and historical prefab directions.
	var turns: int = posmod(int(destination[0].rotation) - int(source[0].rotation), 4)
	var count: int = world.move_blueprint_targets(origin, targets, turns, false)
	if count > 0:
		if undoing: step.before = snapshot(world, anchors)
		else: step.after = snapshot(world, anchors)
	return count

func _restore(world: Node, step: Dictionary) -> int:
	var entries: Array = []
	var origin: Vector3i = step.records[0].cell
	for record: Dictionary in step.records:
		origin = origin.min(record.cell)
		entries.append({"cell": record.cell, "block": record.block, "rotation": record.rotation})
	entries = Library.normalized(entries)
	var count: int = world.place_blueprint_design(origin, entries, false)
	if count == 0: return 0
	var anchors: Array[Vector3i] = []
	for entry: Dictionary in entries: anchors.append(origin + entry.cell)
	step.records = snapshot(world, anchors) # Fresh IDs guard the next undo/redo.
	return count

func undo(world: Node) -> int:
	if undo_steps.is_empty(): return 0
	var step: Dictionary = undo_steps.back()
	var count: int = _swap(world, step, true) if step.action == "move" else (_remove(world, step.records) if step.action == "place" else _restore(world, step))
	if count > 0:
		undo_steps.pop_back()
		redo_steps.append(step)
	return count

func redo(world: Node) -> int:
	if redo_steps.is_empty(): return 0
	var step: Dictionary = redo_steps.back()
	var count: int = _swap(world, step, false) if step.action == "move" else (_restore(world, step) if step.action == "place" else _remove(world, step.records))
	if count > 0:
		redo_steps.pop_back()
		undo_steps.append(step)
	return count
