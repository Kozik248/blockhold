extends RefCounted
## Portable values only. World identities, paid resources and tasks are never copied.
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const VERSION := 1
const MAX_DESIGNS := 64
const MAX_BLOCKS := 512
const MAX_CELLS := 4096
const MAX_BYTES := 2097152
const PATH := "user://blueprint-library.json"

static func valid_entries(entries: Variant) -> bool:
	if not entries is Array or entries.is_empty() or entries.size() > MAX_BLOCKS: return false
	var occupied: Dictionary = {}
	for entry: Variant in entries:
		if not entry is Dictionary or entry.size() != 3 or not entry.get("cell") is Vector3i \
				or not entry.get("block") is int or entry.block < 0 or entry.block > 255 \
				or not Catalog.is_buildable(entry.block as Catalog.BlockType) \
				or not Catalog.definition(entry.block as Catalog.BlockType).get("build_visible", true) \
				or not entry.get("rotation") is int or entry.rotation < 0 or entry.rotation > 3: return false
		for offset: Vector3i in Catalog.footprint(entry.block as Catalog.BlockType, entry.rotation):
			var cell: Vector3i = entry.cell + offset
			if not Integrity.contains(cell) or occupied.has(cell): return false
			occupied[cell] = true
			if occupied.size() > MAX_CELLS: return false
	return true

static func normalized(entries: Array) -> Array:
	if entries.is_empty(): return []
	var low: Vector3i = entries[0].cell
	for entry: Dictionary in entries: low = low.min(entry.cell)
	var result := entries.duplicate(true)
	for entry: Dictionary in result: entry.cell -= low
	return result if valid_entries(result) else []

static func rotated(entries: Array, turns: int) -> Array:
	if not valid_entries(entries): return []
	var result: Array = []
	for entry: Dictionary in entries:
		var low := Vector3i(2147483647, 2147483647, 2147483647)
		for offset: Vector3i in Catalog.footprint(entry.block as Catalog.BlockType, entry.rotation):
			low = low.min(Catalog._rotate_cell(entry.cell + offset, turns))
		result.append({"cell": low, "block": entry.block, "rotation": posmod(entry.rotation + turns, 4)})
	return normalized(result)

static func cost(entries: Array) -> Dictionary:
	var total: Dictionary = {}
	if not valid_entries(entries): return total
	for entry: Dictionary in entries:
		var recipe := Catalog.build_cost(entry.block as Catalog.BlockType)
		for material: int in recipe:
			total[material] = int(total.get(material, 0)) + recipe[material]
	return total

static func cost_text(entries: Array) -> String:
	var total := cost(entries)
	var parts: PackedStringArray = []
	for material: int in total: parts.append("%d × %s" % [total[material], Catalog.resource_name(material as Catalog.BlockType)])
	return " + ".join(parts)

static func capture(world: VoxelWorldManager, anchors: Array[Vector3i]) -> Array:
	var result: Array = []
	var seen: Dictionary = {}
	for cell: Vector3i in anchors:
		var anchor: Vector3i = world._blueprint_owners.get(cell, world._block_owners.get(cell, cell))
		if seen.has(anchor): continue
		seen[anchor] = true
		var state: Dictionary = world.blueprint_states.get(anchor, {})
		if state.is_empty() and world.can_deconstruct(anchor): state = world.get_block_state(anchor)
		if state.is_empty(): continue
		result.append({"cell": anchor, "block": int(Catalog.BlockType.GATE if state.id == Catalog.BlockType.GATE_OPEN else state.id), "rotation": int(state.rotation)})
	return normalized(result)

static func encode(designs: Array) -> Dictionary:
	if designs.size() > MAX_DESIGNS: return {}
	var records: Array = []
	for design: Variant in designs:
		if not design is Dictionary or design.size() != 2 or not design.get("name") is String or not valid_entries(design.get("entries")): return {}
		var entries: Array = []
		for entry: Dictionary in design.entries:
			entries.append({"cell": [entry.cell.x, entry.cell.y, entry.cell.z], "block": entry.block, "rotation": entry.rotation})
		records.append({"name": design.name, "entries": entries})
	return {"version": VERSION, "designs": records}

static func renamed(existing: Array, expected: Variant, caption: String) -> Dictionary:
	if decode(encode(existing)).error != OK or not expected is Dictionary \
			or decode(encode([expected])).error != OK or not valid_name(caption): return {"error": ERR_INVALID_DATA}
	var index := existing.find(expected)
	if index < 0: return {"error": ERR_DOES_NOT_EXIST}
	for position: int in range(existing.size()):
		if position != index and existing[position].name == caption: return {"error": ERR_ALREADY_EXISTS}
	var updated := existing.duplicate(true)
	updated[index].name = caption
	return {"error": OK, "designs": updated, "index": index, "unchanged": caption == expected.name}

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high and value == int(value)

static func valid_name(caption: String) -> bool:
	if caption != caption.strip_edges() or caption.is_empty() or caption.length() > 64: return false
	for index in range(caption.length()):
		if caption.unicode_at(index) < 32 or caption.unicode_at(index) == 127: return false
	return true

static func decode(data: Variant) -> Dictionary:
	if not data is Dictionary or data.size() != 2 or not _integer(data.get("version"), VERSION, VERSION) \
			or not data.get("designs") is Array or data.designs.size() > MAX_DESIGNS: return {"error": ERR_INVALID_DATA}
	var designs: Array = []
	var names: Dictionary = {}
	for record: Variant in data.designs:
		if not record is Dictionary or record.size() != 2 or not record.get("name") is String \
				or not valid_name(record.name) \
				or names.has(record.name) or not record.get("entries") is Array \
				or record.entries.is_empty() or record.entries.size() > MAX_BLOCKS: return {"error": ERR_INVALID_DATA}
		var entries: Array = []
		for entry: Variant in record.entries:
			if not entry is Dictionary or entry.size() != 3 or not entry.get("cell") is Array or entry.cell.size() != 3 \
					or not _integer(entry.get("block"), 0, 255) or not _integer(entry.get("rotation"), 0, 3): return {"error": ERR_INVALID_DATA}
			for axis: Variant in entry.cell:
				if not _integer(axis, 0, 2047): return {"error": ERR_INVALID_DATA}
			entries.append({"cell": Vector3i(int(entry.cell[0]), int(entry.cell[1]), int(entry.cell[2])), "block": int(entry.block), "rotation": int(entry.rotation)})
		if not valid_entries(entries) or normalized(entries) != entries: return {"error": ERR_INVALID_DATA}
		names[record.name] = true
		designs.append({"name": record.name, "entries": entries})
	return {"error": OK, "designs": designs}

static func read_file(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path): return {"error": OK, "designs": []}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {"error": FileAccess.get_open_error()}
	if file.get_length() > MAX_BYTES: return {"error": ERR_INVALID_DATA}
	var parser := JSON.new()
	var error := parser.parse(file.get_as_text())
	file.close()
	return decode(parser.data) if error == OK else {"error": ERR_INVALID_DATA}

static func write_file(designs: Array, path: String = PATH) -> Error:
	var data := encode(designs)
	if decode(data).error != OK: return ERR_INVALID_DATA
	var content := JSON.stringify(data)
	if content.length() > MAX_BYTES: return ERR_INVALID_DATA
	var temporary := path + ".tmp"
	if FileAccess.file_exists(temporary): return ERR_ALREADY_EXISTS
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(content)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK: return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
