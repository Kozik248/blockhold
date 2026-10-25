extends RefCounted
## Read-only UI facts. Never serialize an actor or request/allocate a resource ID.
const HealthValues = preload("res://scripts/combat/unit_health_values.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const WorkerRole = preload("res://scripts/ai/worker_role.gd")
static func capture(selection: Array) -> Dictionary:
	var result := {"count":0,"health":0.0,"maximum":0.0,"injured":0,"equipping":0,"carrying":0,"knights":0,"text":"","tooltip":""}
	var seen: Dictionary = {}
	var only: WorkerAI = null
	for value: Variant in selection:
		if not is_instance_valid(value) or not value is WorkerAI: continue
		var worker := value as WorkerAI
		if not worker.is_inside_tree() or worker.is_queued_for_deletion() or not worker.is_alive() or worker.faction_id != Faction.Id.PLAYER: continue
		var instance_id := worker.get_instance_id()
		if seen.has(instance_id): continue
		seen[instance_id] = true
		only = worker
		result.count += 1
		result.health += worker.health
		result.maximum += worker.max_health
		if worker.health < worker.max_health: result.injured += 1
		if WorkerRole.is_military(worker.role): result.knights += 1
		if worker.state == WorkerAI.State.EQUIPPING: result.equipping += 1
		if worker.carried_material != Catalog.BlockType.AIR: result.carrying += 1
	if result.count == 0: return result
	if result.count == 1:
		var role_name := WorkerRole.role_name(only.role)
		var equipment_name := "brak"
		if WorkerRole.is_military(only.role) and only.equipment_resource_id > 0:
			var key := String(only._equipment_loadout.get("key",Equipment.key_for_role(only.role)))
			equipment_name = String(Equipment.definition(key).get("name","brak"))
			if key != Equipment.KNIGHT_KEY:
				var names: PackedStringArray = []
				for item: Dictionary in only._equipment_loadout.get("items",[]):
					names.append(Catalog.resource_name(only.Loadout.material(item)))
				equipment_name += " ("+", ".join(names)+")"
		var cargo := "brak" if only.carried_material == Catalog.BlockType.AIR else Catalog.resource_name(only.carried_material)
		result.text = "%s • HP: %s/%s • %s" % [role_name,HealthValues.label(result.health),HealthValues.label(result.maximum),_state(only)]
		result.tooltip = "%s\nWyposażenie: %s\nŁadunek: %s" % [result.text,equipment_name,cargo]
		if only.unit_order.kind == Orders.Kind.HOLD: result.tooltip += "\nRozkaz: Trzymaj pozycję (bez pościgu)."
		if only.role == WorkerAI.Role.ARCHER:
			var ammunition: int = only.Loadout.ammunition_count(only._equipment_loadout)
			result.text += " · Amunicja: %d" % ammunition
			result.tooltip += "\nAmunicja: %d szt. Po zużyciu odłóż wyposażenie i odbierz uzupełniony zestaw." % ammunition
		if only._equipment_base_maximum > 0.0:
			result.tooltip += "\nOchrona: +%s maks. HP (baza %s)." % [HealthValues.label(only.max_health-only._equipment_base_maximum),HealthValues.label(only._equipment_base_maximum)]
	else:
		result.text = "HP: %s/%s • Ranni: %d/%d • Z ładunkiem: %d • Uzbrajanie: %d" % [HealthValues.label(result.health),HealthValues.label(result.maximum),result.injured,result.count,result.carrying,result.equipping]
		result.tooltip = result.text + "\nSuma bieżącego i maksymalnego HP zaznaczonych jednostek."
	return result
static func _state(worker: WorkerAI) -> String:
	if worker.unit_order.kind == Orders.Kind.HOLD and worker.state == WorkerAI.State.GUARDING: return "Trzyma pozycję"
	match worker.state:
		WorkerAI.State.EQUIPPING: return "W drodze po wyposażenie"
		WorkerAI.State.IN_COMBAT: return "Walka"
		WorkerAI.State.INTERCEPTING: return "Przechwycenie"
		WorkerAI.State.FLEEING: return "Ucieczka"
		WorkerAI.State.FALLING: return "Spadanie"
		WorkerAI.State.WORKING: return "Praca"
		WorkerAI.State.GUARDING: return "Obrona"
		WorkerAI.State.HAULING: return "Transport"
		WorkerAI.State.FETCHING_RESOURCE: return "Pobieranie surowca"
		WorkerAI.State.MOVING_TO_TASK: return "W drodze do zadania"
		WorkerAI.State.MARKER_WAITING: return "Oczekiwanie przy fladze"
	if worker.unit_order.kind == Orders.Kind.STOP: return "Zatrzymany"
	if worker.is_moving: return "Ruch"
	return "Gotowy do pracy"
