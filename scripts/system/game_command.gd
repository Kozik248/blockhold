class_name GameCommand
extends RefCounted
## Value-only command envelope. Caller supplies trusted sender separately.
const VERSION := 27
const MAX_CRAFT_BATCHES := 20
const MAX_ID := 9007199254740991
enum Kind { MOVE = 0, ASSIGN_MARKER = 1, MINE = 2, BLUEPRINT = 3,
	BUILD_LINE = 4, CRAFT = 5, SUMMON = 6, DECONSTRUCT = 7, QUARRY = 8,
	MARKER_BEGIN = 9, MARKER_MOVE = 10, MARKER_RESIZE = 11, MARKER_DELETE = 12, MARKER_FINISH = 13,
	CHOP = 14, REARM = 15, STOP = 16, DEFEND = 17, ATTACK = 18, ATTACK_MOVE = 19, RETURN_WORK = 20,
	SET_INTENT_ACTIVE = 21, CANCEL_INTENT = 22, SET_PRODUCTION_POLICY = 23, SET_STOCKPILE_FILTER = 24, CHOP_AREA = 25, SET_INTENT_PRIORITY = 26, SET_MARKER_ACTIVE = 27, SET_MARKER_LIMIT = 28, SET_MARKER_FILTER = 29, FORESTRY_AREA = 30, CLEANUP_AREA = 31, TUNNEL_AREA = 32, BUILD_DESIGN = 33, CANCEL_BLUEPRINTS = 34, UNDO_PLANNING = 35, REDO_PLANNING = 36, MOVE_BLUEPRINTS = 37, SET_MARKER_STAFFING = 38, SET_GATE_OPEN = 39, SET_AUTOMATIC_TARGETING = 40, SET_RACK_LOADOUT = 41, HOLD_POSITION = 42 }

static func create(id: int, epoch: int, sender: int, kind: Kind, actors: Array[int],
		cell: Vector3i = Vector3i.ZERO, target_id: int = 0, target_revision: int = 0,
		context: String = "", payload: Dictionary = {}) -> Dictionary:
	return {"version": VERSION, "id": id, "epoch": epoch, "sender": sender,
		"kind": int(kind), "actors": actors.duplicate(), "cell": cell,
		"target_id": target_id, "target_revision": target_revision, "context": context,
		"payload": payload.duplicate(true)}

static func valid(command: Dictionary) -> bool:
	var version: Variant = command.get("version")
	if not version is int or version not in range(1, VERSION + 1) or command.size() != (10 if version == 1 else 11):
		return false # No extra object handles or unversioned fields in the DTO.
	for key in ["version", "id", "epoch", "sender", "kind", "target_id", "target_revision"]:
		if not command.get(key) is int:
			return false
	if command.id < 1 or command.id >= MAX_ID \
			or not command.get("context") is String or command.context.length() != 32 \
			or command.epoch < 1 or not Faction.is_valid(command.sender) \
			or command.kind < Kind.MOVE or command.kind > _max_kind(version) \
			or not command.get("cell") is Vector3i or not command.get("actors") is Array \
			or command.actors.size() > 4096:
		return false
	var group_order: bool = command.kind <= Kind.ASSIGN_MARKER or command.kind in range(Kind.STOP, Kind.RETURN_WORK + 1) or command.kind in [Kind.SET_AUTOMATIC_TARGETING, Kind.HOLD_POSITION]
	if group_order and command.actors.is_empty() \
			or command.kind == Kind.REARM and command.actors.size() != 1 \
			or not group_order and command.kind != Kind.REARM and not command.actors.is_empty():
		return false
	if command.kind in range(Kind.STOP, Kind.RETURN_WORK + 1) and (command.target_revision != 0 \
			or command.kind != Kind.ATTACK and command.target_id != 0 or command.kind == Kind.ATTACK and command.target_id <= 0):
		return false
	if command.kind == Kind.HOLD_POSITION and (command.cell != Vector3i.ZERO or command.target_id != 0 or command.target_revision != 0): return false
	if version >= 2 and not _valid_payload(command.kind, command.get("payload"), version):
		return false
	if command.kind in [Kind.SET_INTENT_ACTIVE, Kind.CANCEL_INTENT, Kind.SET_INTENT_PRIORITY] and (command.target_id <= 0 or command.target_revision != 0 or command.cell != Vector3i.ZERO):
		return false
	if command.kind in [Kind.CHOP_AREA, Kind.FORESTRY_AREA, Kind.CLEANUP_AREA, Kind.TUNNEL_AREA, Kind.BUILD_DESIGN] and (command.target_id != 0 or command.target_revision != 0): return false
	if command.kind in [Kind.SET_MARKER_ACTIVE, Kind.SET_MARKER_LIMIT, Kind.SET_MARKER_FILTER, Kind.SET_MARKER_STAFFING] and (command.target_id <= 0 or command.target_revision <= 0 or command.cell != Vector3i.ZERO): return false
	if command.kind in [Kind.CANCEL_BLUEPRINTS, Kind.UNDO_PLANNING, Kind.REDO_PLANNING] and (command.cell != Vector3i.ZERO or command.target_id != 0 or command.target_revision != 0): return false
	if command.kind == Kind.MOVE_BLUEPRINTS and (command.target_id != 0 or command.target_revision != 0): return false
	if command.kind == Kind.SET_AUTOMATIC_TARGETING and (command.cell != Vector3i.ZERO or command.target_id != 0 or command.target_revision != 0): return false
	if command.kind == Kind.SET_RACK_LOADOUT and (command.cell != Vector3i.ZERO or command.target_id <= 0): return false
	var seen: Dictionary = {}
	for actor: Variant in command.actors:
		if not actor is int or actor < 1 or actor >= MAX_ID or seen.has(actor):
			return false
		seen[actor] = true
	return command.target_id >= 0 and command.target_id < MAX_ID and command.target_revision >= 0

static func _max_kind(version: int) -> int:
	match version:
		1: return Kind.ASSIGN_MARKER
		2: return Kind.REARM
		3, 4: return Kind.RETURN_WORK
		5: return Kind.CANCEL_INTENT
		6: return Kind.SET_PRODUCTION_POLICY
		7, 8: return Kind.SET_STOCKPILE_FILTER
		9: return Kind.CHOP_AREA
		10: return Kind.SET_INTENT_PRIORITY
		11: return Kind.SET_MARKER_ACTIVE
		12: return Kind.SET_MARKER_LIMIT
		13: return Kind.SET_MARKER_FILTER
		14: return Kind.FORESTRY_AREA
		15: return Kind.CLEANUP_AREA
		16: return Kind.TUNNEL_AREA
		17: return Kind.BUILD_DESIGN
		18: return Kind.REDO_PLANNING
		19: return Kind.MOVE_BLUEPRINTS
		20: return Kind.SET_MARKER_STAFFING
	if version >= 27: return Kind.HOLD_POSITION
	if version >= 26: return Kind.SET_RACK_LOADOUT
	return Kind.SET_AUTOMATIC_TARGETING if version >= 25 else Kind.SET_GATE_OPEN

static func _valid_payload(kind: int, payload: Variant, version: int = VERSION) -> bool:
	if not payload is Dictionary:
		return false
	if kind == Kind.HOLD_POSITION: return version >= 27 and payload.is_empty()
	if kind == Kind.SET_RACK_LOADOUT: return version >= 26 and payload.size() == 1 and payload.get("key") is String and not payload.key.is_empty() and payload.key.length() <= 64
	if kind == Kind.SET_AUTOMATIC_TARGETING: return version >= 25 and payload.size() == 1 and payload.get("enabled") is bool
	if kind == Kind.SET_GATE_OPEN: return version >= 21 and payload.size() == 1 and payload.get("open") is bool
	if kind == Kind.SET_MARKER_STAFFING: return version >= 20 and payload.size() == 2 \
		and payload.get("count") is int and payload.count >= 0 and payload.count <= 4096 \
		and payload.get("priority") is int and payload.priority >= -10 and payload.priority <= 10
	if kind == Kind.MOVE_BLUEPRINTS: return version >= 19 and payload.size() == 2 and preload("res://scripts/system/blueprint_history.gd").valid_targets(payload.get("targets")) \
		and payload.get("rotation") is int and payload.rotation >= 0 and payload.rotation <= 3
	if kind == Kind.CANCEL_BLUEPRINTS: return version >= 18 and payload.size() == 1 and preload("res://scripts/system/blueprint_history.gd").valid_targets(payload.get("targets"))
	if kind in [Kind.UNDO_PLANNING, Kind.REDO_PLANNING]: return version >= 18 and payload.is_empty()
	if kind == Kind.BUILD_DESIGN: return version >= 17 and payload.size() == 1 and preload("res://scripts/system/blueprint_library.gd").valid_entries(payload.get("entries"))
	if kind == Kind.TUNNEL_AREA: return version >= 16 and payload.size() == 2 and payload.get("end") is Vector3i \
		and payload.get("height") is int and payload.height >= 2 and payload.height < preload("res://scripts/world/structural_integrity_manager.gd").SIZE_Y
	if kind == Kind.CLEANUP_AREA: return version >= 15 and payload.size() == 1 and payload.get("end") is Vector3i
	if kind == Kind.FORESTRY_AREA: return version >= 14 and payload.size() == 1 and payload.get("end") is Vector3i
	if kind == Kind.SET_MARKER_FILTER: return version >= 13 and payload.size() == 1 and payload.get("mask") is int and payload.mask >= 0 and payload.mask <= ((preload("res://scripts/economy/economy_catalog.gd").all_group_mask() if version >= 23 else 31) if version >= 15 else 15)
	if kind == Kind.SET_MARKER_LIMIT: return version >= 12 and payload.size() == 1 and payload.get("limit") is int and payload.limit >= 0 and payload.limit <= 4096
	if kind == Kind.SET_MARKER_ACTIVE: return version >= 11 and payload.size() == 1 and payload.get("active") is bool
	if kind == Kind.SET_INTENT_PRIORITY: return version >= 10 and payload.size() == 1 and payload.get("priority") is int and payload.priority >= -10 and payload.priority <= 10
	if kind == Kind.CHOP_AREA: return version >= 9 and payload.size() == 1 and payload.get("end") is Vector3i
	if kind in [Kind.MOVE, Kind.DEFEND, Kind.ATTACK_MOVE] and version >= 8 and not payload.is_empty():
		return payload.size() == 1 and payload.get("spread") is bool
	if kind == Kind.SET_INTENT_ACTIVE:
		return version >= 5 and payload.size() == 1 and payload.get("active") is bool
	if kind == Kind.SET_PRODUCTION_POLICY:
		if payload.has("recipe_key") and (version < 23 or not payload.recipe_key is String \
				or payload.recipe_key.is_empty() or payload.recipe_key.length() > 64): return false
		return version >= 6 and payload.size() == (4 if payload.has("recipe_key") else 3) and payload.get("mode") is int and payload.mode >= 0 and payload.mode <= 2 \
			and payload.get("limit") is int and payload.limit >= 1 and payload.limit <= 100 and payload.get("active") is bool
	if kind == Kind.SET_STOCKPILE_FILTER:
		return version >= 7 and payload.size() == 2 and payload.get("material_key") is String \
			and (payload.material_key.is_empty() or not preload("res://scripts/economy/economy_catalog.gd").resource(payload.material_key).is_empty()) \
			and payload.get("max_count") is int and payload.max_count >= 1 and payload.max_count <= 4
	if kind == Kind.CRAFT and version >= 4 and not payload.is_empty():
		if payload.has("bundle_key"):
			return version >= 24 and payload.size() == 2 and payload.bundle_key is String \
				and not payload.bundle_key.is_empty() and payload.bundle_key.length() <= 64 \
				and payload.get("batches") is int and payload.batches >= 1 and payload.batches <= MAX_CRAFT_BATCHES
		if payload.has("recipe_key") and (version < 22 or not payload.recipe_key is String \
				or payload.recipe_key.is_empty() or payload.recipe_key.length() > 64):
			return false
		return payload.size() == (2 if payload.has("recipe_key") else 1) and payload.get("batches") is int and payload.batches >= 1 and payload.batches <= MAX_CRAFT_BATCHES
	if kind in [Kind.BLUEPRINT, Kind.BUILD_LINE]:
		if payload.size() != (3 if kind == Kind.BUILD_LINE else 2) \
				or not payload.get("block") is int or payload.block < 0 or payload.block > 255 \
				or not payload.get("rotation") is int or payload.rotation < 0 or payload.rotation > 3:
			return false
		if kind == Kind.BUILD_LINE:
			if not payload.get("cells") is Array or payload.cells.is_empty() or payload.cells.size() > 4096:
				return false
			for cell: Variant in payload.cells:
				if not cell is Vector3i:
					return false
		return true
	if kind == Kind.QUARRY:
		return payload.size() == 2 and payload.get("size") is Vector3i \
			and payload.get("preserve_stairs") is bool
	if kind in [Kind.MARKER_MOVE, Kind.MARKER_RESIZE]:
		return payload.size() == 1 and payload.get("size") is Vector3i \
			and payload.size.x > 0 and payload.size.y > 0 and payload.size.z > 0
	if kind == Kind.MARKER_FINISH:
		return payload.size() == 1 and payload.get("restore") is bool
	return payload.is_empty()
