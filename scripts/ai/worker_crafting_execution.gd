class_name WorkerCraftingExecution
extends RefCounted

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const TaskManager = preload("res://scripts/ai/task_manager.gd")
const Heat = preload("res://scripts/economy/heat_process.gd")
const RecipeWorkCycle = preload("res://scripts/economy/recipe_work_cycle.gd")


static func is_craft_task(task: Dictionary) -> bool:
	return task.get("type", -1) in [TaskManager.TaskType.CRAFT_PLANKS, TaskManager.TaskType.CRAFT_SWORD]


static func craft_unit_total(task: Dictionary) -> int:
	if not is_craft_task(task):
		return 0
	return Catalog.craft_work_units(int(task.get("station_id", Catalog.BlockType.AIR)) as Catalog.BlockType, str(task.get("recipe_key", "")))


static func craft_work_complete(task: Dictionary, craft_work_units: int, work_time: float, station: Catalog.BlockType, recipe_key: String) -> bool:
	var heat_profile := Catalog.craft_heat_profile(station, recipe_key)
	if not heat_profile.is_empty():
		return Heat.valid_for_profile(task.get("heat_state"), heat_profile) and Heat.finished(task.heat_state)
	var units := Catalog.craft_work_units(station, recipe_key)
	return craft_work_units >= units if units > 0 else work_time >= Catalog.craft_seconds(station, recipe_key)


static func deliver_and_continue(worker: CharacterBody3D) -> bool:
	if not worker._at_anchor or not worker._at_task_site() or worker.carried_material <= Catalog.BlockType.AIR:
		worker.abort_task("Brak dostępu do miejsca dostawy składnika.")
		return false
	# Menedżer przejmuje własność dostawy; przy anulowaniu odda dokładnie te
	# składniki, które już odłożono, a Worker upuści tylko aktualny ładunek.
	if not worker._tasks.deliver_task_resource(worker.current_task.id, worker.get_instance_id(), worker.carried_material,
			worker.global_position + Vector3.UP * 0.4, worker.get_carried_resource_id()):
		worker.abort_task("Dostawa składnika została anulowana.")
		return false
	worker.carried_material = Catalog.BlockType.AIR
	worker._carry_visual.hide()
	if not worker._tasks.has_more_task_resources(worker.current_task.id):
		return true
	worker._build_pickup = worker._find_build_pickup(worker.current_task)
	if worker._build_pickup.x < 0 or worker._find_approach(worker.current_task, worker._build_pickup).x < 0:
		worker.abort_task("Droga po kolejny składnik została przerwana.")
		return false
	worker.state = worker.State.FETCHING_RESOURCE
	if not worker.move_to(worker._build_pickup):
		worker.abort_task("Nie mogę odebrać kolejnego składnika.")
		return false
	worker.status_changed.emit("FETCHING_RESOURCE: składnik dostarczony, idę po następny.")
	return false


static func finish_craft(worker: CharacterBody3D) -> void:
	# World atomowo sprawdza recepturę, własność oraz wolne miejsce na wyniki.
	# Do tego momentu kłoda jest nadal ładunkiem i każdy interrupt ją upuszcza.
	var recipe := Catalog.craft_text(int(worker.current_task.get("station_id", Catalog.BlockType.AIR)) as Catalog.BlockType, str(worker.current_task.get("recipe_key", "")))
	if worker._world.complete_craft(worker.current_task.target_cell, worker, worker.current_task.id):
		worker._carry_visual.hide()
		worker._return_idle("Gotowe: %s. Produkty czekają na transport." % recipe)
	else:
		worker.abort_task("Produkcja przerwana: stanowisko niedostępne lub brak miejsca na produkt.")


static func tick_craft_units(worker: CharacterBody3D, delta: float, total: int) -> void:
	var cycle := RecipeWorkCycle.advance(worker._craft_cycle_phase, delta, worker.work_cycle_seconds)
	worker._craft_cycle_phase = cycle.phase
	worker._feedback.pose_work_cycle(0.5 if cycle.contacts > 0 else worker._craft_cycle_phase)
	var task_id: int = worker.current_task.get("id", -1)
	for contact in range(mini(int(cycle.contacts), maxi(0, total - worker._craft_work_units))):
		worker._craft_work_units += 1
		worker.current_task.work_units = worker._craft_work_units
		worker._feedback.report_work_contact()
		if worker.current_task.get("id", -1) != task_id or worker.state != worker.State.WORKING:
			return
	if worker._craft_work_units >= total:
		finish_craft(worker)


static func tick_craft_heat(worker: CharacterBody3D, delta: float) -> void:
	if delta <= 0.0:
		return
	var profile := Catalog.craft_heat_profile(int(worker.current_task.get("station_id", 0)) as Catalog.BlockType, str(worker.current_task.get("recipe_key", "")))
	if not Heat.valid_for_profile(worker.current_task.get("heat_state"), profile):
		worker.abort_task("Receptura wypalania jest niedostępna.")
		return
	if Heat.finished(worker.current_task.heat_state):
		finish_craft(worker)
		return
	if worker.current_task.heat_state.burning_fuel_id == 0 and not worker._tasks.begin_heat_burn(worker.current_task.id, worker.get_instance_id()):
		worker.abort_task("Brakuje dostarczonego paliwa do wypalania.")
		return
	var next := Heat.advance(worker.current_task.heat_state, delta)
	if next.is_empty():
		worker.abort_task("Wypalanie zostało przerwane.")
		return
	worker.current_task.heat_state = next
	if Heat.finished(next):
		finish_craft(worker)


static func retry_occupied_pickup(worker: CharacterBody3D) -> bool:
	if worker.state != worker.State.FETCHING_RESOURCE or worker._traffic_resume_goal.x >= 0 or worker.current_task.is_empty() or worker._pathfinder._ordinary_pending:
		return false
	# Keep the same claimed input and already delivered escrow; only its
	# physical access stand may change when another capsule stops there.
	var pickup: Vector3i = worker._find_build_pickup(worker.current_task)
	if pickup.x < 0 or pickup == worker._build_pickup:
		return false
	var replacement: Array[Vector3i] = worker._pathfinder.find_path(worker.current_cell, pickup)
	if replacement.is_empty():
		return false
	worker._build_pickup = pickup
	worker._traffic_waiting = false
	worker._traffic_retry = 0.0
	worker._follow_traffic_route(replacement)
	return true
