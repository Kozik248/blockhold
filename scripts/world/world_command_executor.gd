class_name WorldCommandExecutor
extends RefCounted
## Handles dispatching, validation, and execution of player and world game commands.
## Keeps VoxelWorldManager focused on simulation, voxels, and scene management.

const Commands = preload("res://scripts/system/game_command.gd")
const Faction = preload("res://scripts/combat/faction.gd")
const Blocks = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const GroupDestinations = preload("res://scripts/system/group_destinations.gd")
const WorkerRole = preload("res://scripts/ai/worker_role.gd")


static func make_game_command(world: VoxelWorldManager, kind: Commands.Kind, actors: Array[int], cell: Vector3i = Vector3i.ZERO,
		target_id: int = 0, target_revision: int = 0, payload: Dictionary = {}) -> Dictionary:
	var command := Commands.create(world._next_command_id, world._command_epoch, Faction.Id.PLAYER,
		kind, actors, cell, target_id, target_revision, world._command_context, payload)
	world._next_command_id += 1
	return command


static func make_world_command(world: VoxelWorldManager, kind: Commands.Kind, cell: Vector3i = Vector3i.ZERO, payload: Dictionary = {}) -> Dictionary:
	if kind in [Commands.Kind.CANCEL_BLUEPRINTS, Commands.Kind.UNDO_PLANNING, Commands.Kind.REDO_PLANNING]:
		return make_game_command(world, kind, [], Vector3i.ZERO, 0, 0, payload)
	if kind == Commands.Kind.MOVE_BLUEPRINTS:
		return make_game_command(world, kind, [], cell, 0, 0, payload)
	if kind in [Commands.Kind.CHOP_AREA, Commands.Kind.FORESTRY_AREA, Commands.Kind.CLEANUP_AREA, Commands.Kind.TUNNEL_AREA, Commands.Kind.BUILD_DESIGN]:
		return make_game_command(world, kind, [], cell, 0, 0, payload)
	if kind == Commands.Kind.SUMMON:
		return make_game_command(world, kind, [], cell, world.get_entity_id(world._crystal), world._crystal.lifecycle_id, payload)
	if kind in [Commands.Kind.MINE, Commands.Kind.CRAFT, Commands.Kind.DECONSTRUCT, Commands.Kind.SET_PRODUCTION_POLICY, Commands.Kind.SET_STOCKPILE_FILTER, Commands.Kind.SET_GATE_OPEN]:
		return make_game_command(world, kind, [], cell, world.get_construction_id(cell), get_command_target_revision(world, cell), payload)
	return make_game_command(world, kind, [], cell, 0, get_command_target_revision(world, cell), payload)


static func get_command_target_revision(world: VoxelWorldManager, cell: Vector3i) -> int:
	var anchor: Vector3i = world._block_owners.get(cell, cell)
	return int(world._block_generations.get(anchor, 0))


static func execute_game_command(world: VoxelWorldManager, command: Dictionary, trusted_sender: int = Faction.Id.PLAYER) -> Dictionary:
	if not Commands.valid(command):
		return {"accepted": 0, "reason": "format"}
	if command.sender != trusted_sender or trusted_sender != Faction.Id.PLAYER:
		return {"accepted": 0, "reason": "sender"}
	if command.context != world._command_context or command.epoch != world._command_epoch:
		return {"accepted": 0, "reason": "epoch"}
	if command.id <= world._last_command_id:
		return {"accepted": 0, "reason": "duplicate"}
	var rollback: bool = command.kind == Commands.Kind.MARKER_FINISH and command.payload.restore
	if not world.can_issue_orders() and not rollback:
		return {"accepted": 0, "reason": "unavailable"}
	if command.kind == Commands.Kind.SET_RACK_LOADOUT:
		var rack := world.resolve_entity(command.target_id) as WeaponRack
		if rack == null or rack._world != world or rack.faction_id != trusted_sender or not rack.is_available() \
				or rack.built_block and command.target_revision != get_command_target_revision(world, rack.cell):
			return {"accepted": 0, "reason": "target"}
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		return {"accepted": int(rack.configure_loadout(command.payload.key)), "reason": "executed"}
	if command.kind == Commands.Kind.SET_AUTOMATIC_TARGETING:
		var actors: Array[WorkerAI] = []
		for id: int in command.actors:
			var worker := world.resolve_entity(id) as WorkerAI
			if worker == null or worker._world != world or not worker.is_alive() or worker.faction_id != trusted_sender:
				return {"accepted": 0, "reason": "ownership"}
			actors.append(worker)
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		for worker: WorkerAI in actors:
			worker.automatic_targeting = command.payload.enabled
		return {"accepted": actors.size(), "reason": "executed"}
	if command.kind == Commands.Kind.SUMMON:
		var crystal := world.resolve_entity(command.target_id) as HomeCrystal
		if crystal == null or crystal != world._crystal or crystal._world != world or not crystal.is_alive() \
				or crystal.faction_id != trusted_sender or command.target_revision != crystal.lifecycle_id:
			return {"accepted": 0, "reason": "target"}
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		return {"accepted": int(world.request_summon()), "reason": "executed"}
	if command.kind == Commands.Kind.REARM:
		var worker := world.resolve_entity(command.actors[0]) as WorkerAI
		if worker == null or worker._world != world or not worker.is_alive() or worker.faction_id != trusted_sender:
			return {"accepted": 0, "reason": "ownership"}
		var rack := world.resolve_entity(command.target_id) as WeaponRack
		if rack == null or rack._world != world or rack.faction_id != trusted_sender or not rack.is_available() \
				or rack.built_block and command.target_revision != get_command_target_revision(world, rack.cell):
			return {"accepted": 0, "reason": "target"}
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		var accepted := rack.request_equip(worker)
		if accepted:
			world.group_orders.cancel(command.actors)
		return {"accepted": int(accepted), "reason": "executed"}
	if command.kind == Commands.Kind.CHOP:
		var tree := world.resolve_entity(command.target_id) as TreeEntity
		if tree == null or tree.voxel_world != world or not tree.is_available() \
				or tree.faction_id not in [Faction.Id.NEUTRAL, trusted_sender]:
			return {"accepted": 0, "reason": "target"}
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		return {"accepted": int(world.request_chop(tree)), "reason": "executed"}
	if command.kind in [Commands.Kind.FORESTRY_AREA, Commands.Kind.CLEANUP_AREA, Commands.Kind.TUNNEL_AREA]:
		if not Integrity.contains(command.cell) or not Integrity.contains(command.payload.end):
			return {"accepted": 0, "reason": "target"}
		if world.get_task_markers().size() >= 4096:
			return {"accepted": 0, "reason": "queue_capacity"}
		if world._entity_registry.next_id >= world._entity_registry.MAX_ID:
			return {"accepted": 0, "reason": "identity_capacity"}
		if command.kind == Commands.Kind.TUNNEL_AREA and (command.cell.y < 1 or command.cell.y + command.payload.height > world.SIZE_Y):
			return {"accepted": 0, "reason": "target"}
		var low: Vector3i = command.cell.min(command.payload.end)
		var high: Vector3i = command.cell.max(command.payload.end)
		var origin := Vector3i(low.x, command.cell.y, low.z)
		var height: int = command.payload.height if command.kind == Commands.Kind.TUNNEL_AREA else 1
		origin.y += height - 1
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		var kind: TaskMarker3D.TaskType = TaskMarker3D.TaskType.FORESTRY
		if command.kind == Commands.Kind.CLEANUP_AREA:
			kind = TaskMarker3D.TaskType.CLEANUP
		elif command.kind == Commands.Kind.TUNNEL_AREA:
			kind = TaskMarker3D.TaskType.TUNNEL
		var marker := world._spawn_quarry_marker(origin, Vector3i(high.x - low.x + 1, height, high.z - low.z + 1), false, kind)
		return {"accepted": 1, "reason": "executed", "entity_id": world.get_entity_id(marker)}
	if command.kind == Commands.Kind.CHOP_AREA:
		if not Integrity.contains(command.cell) or not Integrity.contains(command.payload.end):
			return {"accepted": 0, "reason": "target"}
		var low: Vector3i = command.cell.min(command.payload.end)
		var high: Vector3i = command.cell.max(command.payload.end)
		var trees: Array[TreeEntity] = []
		for child: Node3D in world._environment.get_children():
			if child is TreeEntity and child.is_available() and child.faction_id in [Faction.Id.NEUTRAL, trusted_sender] \
					and child.cell.x >= low.x and child.cell.x <= high.x and child.cell.z >= low.z and child.cell.z <= high.z:
				trees.append(child)
		trees.sort_custom(func(a: TreeEntity, b: TreeEntity): return world.get_entity_id(a) < world.get_entity_id(b))
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		return world._tasks.add_chop_batch(trees)
	if command.kind in range(Commands.Kind.MARKER_BEGIN, Commands.Kind.MARKER_FINISH + 1) or command.kind in [Commands.Kind.SET_MARKER_ACTIVE, Commands.Kind.SET_MARKER_LIMIT, Commands.Kind.SET_MARKER_FILTER, Commands.Kind.SET_MARKER_STAFFING]:
		return _execute_marker_command(world, command)
	if command.kind in [Commands.Kind.SET_INTENT_ACTIVE, Commands.Kind.CANCEL_INTENT, Commands.Kind.SET_INTENT_PRIORITY]:
		if world._tasks.find_intent(command.target_id).is_empty():
			return {"accepted": 0, "reason": "target"}
		world._last_command_id = command.id
		world._next_command_id = maxi(world._next_command_id, command.id + 1)
		if command.kind == Commands.Kind.SET_INTENT_PRIORITY:
			return {"accepted": int(world._tasks.set_intent_priority(command.target_id, command.payload.priority)), "reason": "executed"}
		var canceled: bool = command.kind == Commands.Kind.CANCEL_INTENT
		var active: bool = bool(command.payload.get("active", false))
		return {"accepted": int(world._tasks.edit_intent(command.target_id, active, canceled)), "reason": "executed"}
	if command.kind in range(Commands.Kind.STOP, Commands.Kind.RETURN_WORK + 1) or command.kind == Commands.Kind.HOLD_POSITION:
		return _execute_unit_order(world, command, trusted_sender)
	if command.kind > Commands.Kind.ASSIGN_MARKER:
		return _execute_world_command(world, command)
	var actors: Array[WorkerAI] = []
	for id: int in command.actors:
		var worker := world.resolve_entity(id) as WorkerAI
		if worker == null or not worker.is_alive() or worker._world != world or worker.faction_id != trusted_sender:
			return {"accepted": 0, "reason": "ownership"}
		actors.append(worker)
	var marker: TaskMarker3D
	if command.kind == Commands.Kind.MOVE:
		if command.version >= 8 and world._pathfinder._ordinary_pending:
			return _defer_group_order(world, command, actors)
		if not Integrity.contains(command.cell) or not world._pathfinder.is_walkable(command.cell):
			return {"accepted": 0, "reason": "target"}
	else:
		marker = world.resolve_entity(command.target_id) as TaskMarker3D
		if marker == null or marker._world != world or marker.faction_id != trusted_sender \
				or marker.revision != command.target_revision or marker not in world.get_task_markers():
			return {"accepted": 0, "reason": "target"}
	var destinations: Dictionary = {}
	if marker != null and not marker.can_accept_workers(actors):
		return {"accepted": 0, "reason": "marker_capacity"}
	if command.kind == Commands.Kind.MOVE and command.version >= 8:
		if actors.size() > world.group_orders.IMMEDIATE_LIMIT or actors.any(func(actor: WorkerAI): return world._pathfinder.is_stockpile_blocked(actor._planning_start())):
			return _defer_group_order(world, command, actors)
		var planned := GroupDestinations.plan(world, actors, command.cell, _uses_group_destinations(command))
		if planned.reason != "":
			return {"accepted": 0, "reason": planned.reason}
		destinations = planned.cells
	world.group_orders.cancel(command.actors)
	world._last_command_id = command.id
	world._next_command_id = maxi(world._next_command_id, command.id + 1)
	var accepted := 0
	for worker: WorkerAI in actors:
		var destination: Vector3i = destinations.get(world.get_entity_id(worker), command.cell)
		var result := worker.command_direct_move(destination) if command.kind == Commands.Kind.MOVE \
			else worker.command_assign_marker(marker)
		if result:
			accepted += 1
	return {"accepted": accepted, "reason": "executed"}


static func _uses_group_destinations(command: Dictionary) -> bool:
	return command.version >= 8 and command.actors.size() > 1 and command.payload.get("spread", true)


static func _defer_group_order(world: VoxelWorldManager, command: Dictionary, actors: Array[WorkerAI]) -> Dictionary:
	if not Integrity.contains(command.cell):
		return {"accepted": 0, "reason": "target"}
	for worker: WorkerAI in actors:
		if worker.state == WorkerAI.State.FALLING:
			return {"accepted": 0, "reason": "state"}
	if not world.group_orders.enqueue(command, actors):
		return {"accepted": 0, "reason": "formation_capacity"}
	world._last_command_id = maxi(world._last_command_id, command.id)
	world._next_command_id = maxi(world._next_command_id, command.id + 1)
	return {"accepted": actors.size(), "reason": "navigation_pending" if world._pathfinder._ordinary_pending else "planning_pending"}


static func _execute_unit_order(world: VoxelWorldManager, command: Dictionary, sender: int) -> Dictionary:
	var actors: Array[WorkerAI] = []
	for id: int in command.actors:
		var worker := world.resolve_entity(id) as WorkerAI
		if worker == null or worker._world != world or not worker.is_alive() or worker.faction_id != sender:
			return {"accepted": 0, "reason": "ownership"}
		actors.append(worker)
	if command.kind in [Commands.Kind.DEFEND, Commands.Kind.ATTACK, Commands.Kind.ATTACK_MOVE, Commands.Kind.HOLD_POSITION]:
		for worker: WorkerAI in actors:
			if not WorkerRole.is_military(worker.role):
				return {"accepted": 0, "reason": "role"}
	var enemy: EnemyAI
	if command.kind == Commands.Kind.ATTACK:
		enemy = world.resolve_entity(command.target_id) as EnemyAI
		if enemy == null or enemy._world != world or not enemy.is_alive() or enemy.faction_id != Faction.Id.HOSTILE:
			return {"accepted": 0, "reason": "target"}
	elif command.kind in [Commands.Kind.DEFEND, Commands.Kind.ATTACK_MOVE]:
		if command.version >= 8 and world._pathfinder._ordinary_pending:
			return _defer_group_order(world, command, actors)
		if not Integrity.contains(command.cell) or not world._pathfinder.is_walkable(command.cell):
			return {"accepted": 0, "reason": "target"}
	var destinations: Dictionary = {}
	if command.kind in [Commands.Kind.DEFEND, Commands.Kind.ATTACK_MOVE] and command.version >= 8:
		if actors.size() > world.group_orders.IMMEDIATE_LIMIT or actors.any(func(actor: WorkerAI): return world._pathfinder.is_stockpile_blocked(actor._planning_start())):
			return _defer_group_order(world, command, actors)
		var planned := GroupDestinations.plan(world, actors, command.cell, _uses_group_destinations(command))
		if planned.reason != "":
			return {"accepted": 0, "reason": planned.reason}
		destinations = planned.cells
	world.group_orders.cancel(command.actors)
	world._last_command_id = command.id
	world._next_command_id = maxi(world._next_command_id, command.id + 1)
	var accepted := 0
	for worker: WorkerAI in actors:
		# Earlier order notifications can remove or transfer a later actor.
		if not is_instance_valid(worker) or worker._world != world or not worker.is_alive() or worker.faction_id != sender:
			continue
		var result := false
		var destination: Vector3i = destinations.get(world.get_entity_id(worker), command.cell)
		match int(command.kind):
			Commands.Kind.HOLD_POSITION: result = worker.command_hold_position()
			Commands.Kind.STOP: result = worker.command_stop()
			Commands.Kind.DEFEND: result = worker.command_defend(destination)
			Commands.Kind.ATTACK:
				if not is_instance_valid(enemy):
					break
				result = worker.command_attack(enemy)
			Commands.Kind.ATTACK_MOVE: result = worker.command_attack_move(destination)
			Commands.Kind.RETURN_WORK: result = worker.command_return_work()
		accepted += int(result)
	return {"accepted": accepted, "reason": "executed"}


static func _execute_marker_command(world: VoxelWorldManager, command: Dictionary) -> Dictionary:
	var marker := world.resolve_entity(command.target_id) as TaskMarker3D
	if marker == null or marker._world != world or marker.faction_id != command.sender \
			or marker.revision != command.target_revision or marker not in world.get_task_markers():
		return {"accepted": 0, "reason": "target"}
	var id: int = command.target_id
	if command.kind == Commands.Kind.MARKER_BEGIN and world._marker_drag_states.has(id) \
			or command.kind == Commands.Kind.MARKER_FINISH and not world._marker_drag_states.has(id):
		return {"accepted": 0, "reason": "gesture"}
	if command.kind == Commands.Kind.MARKER_MOVE and not Integrity.contains(command.cell):
		return {"accepted": 0, "reason": "target"}
	world._last_command_id = command.id
	world._next_command_id = maxi(world._next_command_id, command.id + 1)
	var accepted := 1
	var reason := "executed"
	match command.kind:
		Commands.Kind.SET_MARKER_STAFFING:
			accepted = int(marker.set_staffing(command.payload.count, command.payload.priority))
		Commands.Kind.SET_MARKER_FILTER:
			accepted = int(marker.set_material_filter(command.payload.mask))
		Commands.Kind.SET_MARKER_LIMIT:
			accepted = int(marker.set_worker_limit(command.payload.limit))
		Commands.Kind.SET_MARKER_ACTIVE:
			marker.set_work_enabled(command.payload.active)
		Commands.Kind.MARKER_BEGIN:
			world._marker_drag_states[id] = {"anchor": marker.anchor, "size": marker.volume, "revision": marker.revision}
			var removed_callback: Callable = Callable(world, "_on_command_marker_removed").bind(id)
			if not marker.marker_removed.is_connected(removed_callback):
				marker.marker_removed.connect(removed_callback, Object.CONNECT_ONE_SHOT)
			marker.begin_relocation()
		Commands.Kind.MARKER_MOVE:
			accepted = int(marker.relocate(command.cell, command.payload.size))
		Commands.Kind.MARKER_RESIZE:
			accepted = int(marker.set_volume(command.payload.size))
		Commands.Kind.MARKER_DELETE:
			world._marker_drag_states.erase(id)
			marker.end_relocation()
			marker.remove_marker()
		Commands.Kind.MARKER_FINISH:
			var state: Dictionary = world._marker_drag_states[id]
			world._marker_drag_states.erase(id)
			if command.payload.restore:
				if marker.revision == state.revision:
					marker.relocate(state.anchor, state.size)
				else:
					reason = "conflict" # Preserve a newer edit from outside this gesture.
			marker.end_relocation()
	if world._marker_drag_states.has(id):
		world._marker_drag_states[id].revision = marker.revision
	return {"accepted": accepted, "reason": reason}


static func _execute_world_command(world: VoxelWorldManager, command: Dictionary) -> Dictionary:
	if command.kind != Commands.Kind.SUMMON and not Integrity.contains(command.cell):
		return {"accepted": 0, "reason": "target"}
	if command.kind in [Commands.Kind.MINE, Commands.Kind.CRAFT, Commands.Kind.DECONSTRUCT, Commands.Kind.SET_PRODUCTION_POLICY, Commands.Kind.SET_STOCKPILE_FILTER, Commands.Kind.SET_GATE_OPEN] \
			and (command.target_id != world.get_construction_id(command.cell) \
			or command.target_revision != get_command_target_revision(world, command.cell)):
		return {"accepted": 0, "reason": "target"}
	if command.kind in [Commands.Kind.CRAFT, Commands.Kind.SET_PRODUCTION_POLICY] and not world.is_crafting_station(command.cell) \
			or command.kind == Commands.Kind.DECONSTRUCT and not world.can_deconstruct(command.cell) \
			or command.kind == Commands.Kind.MINE and world.get_voxel_material(command.cell) == Blocks.BlockType.AIR:
		return {"accepted": 0, "reason": "target"}
	world._last_command_id = command.id
	world._next_command_id = maxi(world._next_command_id, command.id + 1)
	var accepted := 0
	var entity_id := 0
	match command.kind:
		Commands.Kind.SET_GATE_OPEN:
			return preload("res://scripts/world/gate_state.gd").set_open(world, command.cell, command.payload.open)
		Commands.Kind.MINE: accepted = int(world.request_mine(command.cell))
		Commands.Kind.BLUEPRINT:
			accepted = int(world.request_blueprint(command.cell, command.payload.block as Blocks.BlockType, command.payload.rotation))
		Commands.Kind.BUILD_DESIGN:
			accepted = world.place_blueprint_design(command.cell, command.payload.entries)
		Commands.Kind.CANCEL_BLUEPRINTS:
			accepted = world.cancel_blueprint_targets(command.payload.targets)
		Commands.Kind.UNDO_PLANNING:
			accepted = world.planning_history.undo(world)
			world.planning_history_changed.emit()
		Commands.Kind.REDO_PLANNING:
			accepted = world.planning_history.redo(world)
			world.planning_history_changed.emit()
		Commands.Kind.MOVE_BLUEPRINTS:
			accepted = world.move_blueprint_targets(command.cell, command.payload.targets, command.payload.rotation)
		Commands.Kind.BUILD_LINE:
			var cells: Array[Vector3i] = []
			cells.assign(command.payload.cells)
			accepted = world.place_bulk_blueprints(cells, command.payload.block as Blocks.BlockType, command.payload.rotation)
		Commands.Kind.CRAFT:
			var batches: Variant = command.get("payload", {}).get("batches", 1)
			if command.payload.has("bundle_key"):
				var bundle_rejection := world._tasks.craft_bundle_rejection(command.cell, batches, command.payload.bundle_key)
				if not bundle_rejection.is_empty():
					return {"accepted": 0, "reason": bundle_rejection}
				accepted = world._tasks.add_craft_bundle(command.cell, batches, command.payload.bundle_key)
				return {"accepted": accepted, "reason": "executed", "entity_id": 0}
			var recipe_key: String = command.get("payload", {}).get("recipe_key", "")
			var rejection := world._tasks.craft_batch_rejection(command.cell, batches, recipe_key)
			if not rejection.is_empty():
				return {"accepted": 0, "reason": rejection}
			accepted = world.request_craft_batches(command.cell, batches, recipe_key)
		Commands.Kind.SET_PRODUCTION_POLICY:
			accepted = int(world._tasks.set_production_policy(command.cell, command.payload.mode, command.payload.limit, command.payload.active, str(command.payload.get("recipe_key", ""))))
		Commands.Kind.SET_STOCKPILE_FILTER:
			accepted = int(world._warehouse.set_stockpile_filter(command.cell, command.payload.material_key, command.payload.max_count))
		Commands.Kind.DECONSTRUCT:
			accepted = int(world._tasks.add_deconstruct_task(command.cell) >= 0)
		Commands.Kind.QUARRY:
			var marker := world.create_quarry_marker(command.cell, command.payload.size, command.payload.preserve_stairs)
			if marker != null:
				accepted = 1
				entity_id = world.get_entity_id(marker)
	return {"accepted": accepted, "reason": "executed", "entity_id": entity_id}
