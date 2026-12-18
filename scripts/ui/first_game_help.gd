extends RefCounted
## Read-only guidance: never claims a task, plans production or searches a route.
const Orders = preload("res://scripts/combat/unit_order.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")
const ModeRules = preload("res://scripts/system/mode_rules.gd")
const Progress = preload("res://scripts/system/tutorial_progress.gd")
const Policy = preload("res://scripts/economy/production_policy.gd")

static func worker_reason(worker: WorkerAI, snapshot: Dictionary = {}) -> String:
	if not is_instance_valid(worker) or not worker.is_alive():
		return "Jednostka nie żyje. Przyzwij cywila przy Krysztale."
	if worker.state == WorkerAI.State.FALLING:
		return "Jednostka spada — poczekaj na bezpieczne lądowanie."
	if worker.state == WorkerAI.State.FLEEING:
		return "Cywil ucieka przed zagrożeniem. Osłoń go rycerzem."
	if is_instance_valid(worker._world):
		var waiting: String = worker._world.group_orders.reason_for(int(worker._world._entity_registry._ids.get(worker.get_instance_id(), 0)))
		if not waiting.is_empty(): return waiting
	if is_instance_valid(worker._pathfinder) and worker._pathfinder._ordinary_pending \
			and (worker.unit_order.kind == Orders.Kind.MOVE or worker._traffic_resume_goal.x >= 0 or worker._storage_waiting_for_clearance):
		return "Ruch czeka na spójny graf nawigacji. Jednostka wznowi marsz do zapisanego celu automatycznie."
	if worker.unit_order.kind == Orders.Kind.MOVE and not worker.is_moving \
			and worker.last_interrupt_reason.begins_with("Droga po ustąpieniu"):
		return worker.last_interrupt_reason
	if worker._traffic_waiting:
		return "Przejście zajmuje inny pracownik. Jednostka poczeka na odstęp lub poszuka obejścia; możesz zwolnić przejście."
	if worker.state == WorkerAI.State.HAULING and not worker.is_moving and worker._storage_waiting_for_clearance:
		return "Paletę zajmuje inna jednostka. Zwolnij ją albo udostępnij inną; zachowuję ładunek."
	if int(worker.unit_order.kind) == Orders.Kind.STOP:
		return "Rozkaz Stop wstrzymuje pracę. Wybierz Do pracy, aby ją wznowić."
	if WorkerRole.is_military(worker.role) and int(worker.unit_order.kind) == Orders.Kind.HOLD:
		return "Trzymaj pozycję: walczę tylko w zasięgu, bez pościgu. Do pracy odkłada wyposażenie i przywraca cywila."
	if WorkerRole.is_military(worker.role):
		return "Rycerz pilnuje lub walczy. Do pracy odkłada miecz i przywraca cywila." if worker.role == WorkerAI.Role.KNIGHT and worker.get_equipment_loadout().items.size() <= 1 else "%s pilnuje lub walczy. Do pracy odkłada wyposażenie i przywraca cywila." % WorkerRole.role_name(worker.role)
	if worker.state == WorkerAI.State.EQUIPPING:
		return "Cywil idzie po zarezerwowany komplet wyposażenia na stojaku."
	var marker := worker.assigned_marker()
	if marker != null and worker._pathfinder._ordinary_pending:
		return Diagnostics.marker_reason(worker, snapshot)
	if marker != null and not marker.work_enabled and worker.state != WorkerAI.State.HAULING:
		return Diagnostics.marker_reason(worker, snapshot)
	if worker.is_moving:
		return "Jednostka jest w drodze. Zachowaj dojście do celu."
	if worker.state == WorkerAI.State.MARKER_WAITING and worker.assigned_marker() != null:
		if snapshot.is_empty():
			snapshot = Diagnostics.capture(worker._tasks)
		return Diagnostics.marker_reason(worker, snapshot)
	if not worker.current_task.is_empty():
		return "Jednostka wykonuje zlecenie lub dostarcza jego składniki."
	if not worker.autonomy_enabled:
		return "Samodzielna praca jest wyłączona. Wybierz Do pracy."
	if worker.assigned_marker() != null:
		return "Cywil należy do flagi: czeka na wydobycie lub odbiór urobku. Do pracy zwalnia przydział."
	var build_reason := worker.build_access_reason()
	if not build_reason.is_empty(): return build_reason
	if not worker._skipped_tasks.is_empty():
		return "Ostatnia próba dojścia do zlecenia nie powiodła się. Sprawdź schody i wolne dojście; cywil ponowi próbę."
	var manager := worker._tasks
	if not is_instance_valid(manager):
		return "Kolejka pracy jest niedostępna."
	if snapshot.is_empty():
		snapshot = Diagnostics.capture(manager)
	var pending := int(snapshot.queue_counts.pending)
	var reserved := int(snapshot.queue_counts.reserved)
	var inactive := int(snapshot.queue_counts.inactive)
	if pending > 0:
		var reasons: Array = snapshot.get("pending_reasons", [])
		if not reasons.is_empty():
			return "Część oczekujących zleceń: " + str(reasons[0].text)
		return "Czekam na dostępne zlecenie. Sprawdź składniki, ukończenie stanowiska i dojście; rezerwacje innych cywilów mają pierwszeństwo."
	if reserved > 0:
		return "Zlecenia wykonują inni cywile. Wyznacz kolejną pracę lub poczekaj."
	if inactive > 0:
		return "Pozostały tylko nieaktywne zlecenia. Wyznacz nowe zadanie."
	return "Brak zleceń. Wybierz Kop / Ścinaj i kliknij drzewo lub blok albo zaplanuj budowlę."

static func steps(world: VoxelWorldManager, show_stock: bool = true) -> Array[Dictionary]:
	if world.game_session.mode == ModeRules.Mode.SANDBOX:
		return _sandbox_steps(world, show_stock)
	var stockpile := false
	var chopping := false
	var forge := false
	for cell: Vector3i in world.block_states:
		if world.has_blueprint(cell):
			continue
		match world.get_voxel_material(cell):
			C.BlockType.STOCKPILE: stockpile = true
			C.BlockType.CHOPPING_BLOCK: chopping = true
			C.BlockType.FORGE: forge = true
	var military := 0
	var guarding := 0
	for worker: WorkerAI in world.get_workers():
		if worker.faction_id != Faction.Id.PLAYER or not WorkerRole.is_military(worker.role):
			continue
		military += 1
		if worker.unit_order.kind in [Orders.Kind.DEFEND, Orders.Kind.HOLD]:
			guarding += 1
	var charged := false
	for rack: WeaponRack in world.get_weapon_racks():
		charged = charged or rack.charges > 0
	var defense_hint := "Wojsko: %d · Rozkazy obrony: %d\n" % [military, guarding]
	if military == 0:
		defense_hint += "Zaznacz cywila i wybierz Uzbrój. " if charged else "Przygotuj sprzęt na stojaku i uzbrój cywila. "
	elif guarding < military:
		defense_hint += "Po ataku ponownie wyznacz obronę. "
	defense_hint += "Broń punktu przy krysztale lub na drodze wroga. PPM na wroga zleca atak. Trzymaj pozycję pozwala walczyć bez pościgu."
	if world.game_session.uses_waves():
		var rules := world.game_session.invasion_profile()
		var counts := PackedStringArray()
		for count: int in rules.wave_counts:
			counts.append(str(count))
		defense_hint = "%s · Wrogowie w kolejnych falach: %s.\nNa przygotowanie: %d min · Przerwy między falami: %d s.\n%s" % [
			ModeRules.profile_title(world.game_session.rule_profile), " / ".join(counts),
			int(rules.preparation / 60.0), int(rules.break_seconds), defense_hint]
	return [
		{"title": "1. Zbierz surowce", "text": "Kop / Ścinaj → zetnij 1 drzewo (3 kłody). Zbierz 3 kamienie i 1 rudę. LPM na bloku ustawia flagę: Zaznacz cywila → PPM na flagę. Do pracy zwalnia ekipę z flagi do gospodarki.", "done": false},
		{"title": "2. Uruchom magazyn", "text": "Zbuduj Pień Cieśli (1 kamień) i zleć jedną partię: kłoda → 2 deski. Z pierwszej pary postaw Stojak na broń (1) i magazyn rudy (1). Zbuduj Kuźnię (2 kamienie). Stojak zamówi miecz i automatyczną kolejną parę desek. Z jednej zbuduj magazyn desek (1); ostatnią zachowaj na miecz. Ustaw osobne filtry rudy i desek; poczekaj na dostawy. Stos mieści 4 sztuki jednego rodzaju. Magazyn kłód możesz dobudować później.", "done": stockpile},
		{"title": "3. Wykuj miecz", "text": "Zbuduj Kuźnię (2 kamienie). Pusty Stojak na broń automatycznie zamówi miecz: 1 ruda + 1 deska w magazynach → 1 miecz. Poczekaj na dostawy i produkcję; ręczne Zleć produkcję dodaje osobną partię. Oba składniki muszą trafić do gotowych magazynów. Zachowaj ostatnią deskę na miecz i wolne dojście do Kuźni, magazynów i stojaka.", "done": chopping and forge},
		{"title": "4. Uzbrój cywila", "text": "Zbuduj Stojak na broń. Domyślny rycerz potrzebuje miecza. W menu pustego stojaka możesz wybrać halabardnika: Warsztat robi halabardę z deski i kapalin ze sztabki żelaza; Piec wytapia żelazo z rudy i kryształu opałowego. Cywil dostarczy cały zestaw. Zaznacz cywila i wybierz Uzbrój.", "done": charged or military > 0},
		{"title": "5. Wyznacz obronę", "text": defense_hint, "done": guarding > 0}
	]

static func _sandbox_steps(world: VoxelWorldManager, show_stock: bool) -> Array[Dictionary]:
	var progress := world.tutorial_progress
	var structure := false
	for block: Dictionary in world.block_states.values():
		if not C.is_functional(block.id):
			structure = true
			break
	var plank_target := 0
	var plank_hint := "Otwórz panel produkcji i wybierz Do zapasu na Pniu Cieśli. Ustaw docelową liczbę desek dla osady. Zostaw miejsce w magazynie i zapewnij dostawy kłód."
	for policy: Dictionary in world.get_task_manager().production_policies.values():
		var station := world.get_voxel_material(policy.cell)
		if policy.active and policy.mode == Policy.Mode.TARGET and station == C.BlockType.CHOPPING_BLOCK \
				and C.craft_output_material(station, policy.get("recipe_key", "")) == C.BlockType.WOOD_PLANK:
			plank_target = maxi(plank_target, int(policy.limit))
	if plank_target > 0:
		plank_hint = "Najwyższy docelowy zapas desek: %d szt." % plank_target
		if show_stock:
			var coverage := world.get_task_manager().production_coverage(C.BlockType.WOOD_PLANK)
			plank_hint += "\nZapas osady: %d · Zamówione: %d" % [coverage.stock, coverage.ordered]
			if coverage.stock >= plank_target:
				plank_hint += "\nCel osiągnięty. Produkcja ruszy po zużyciu desek."
			elif coverage.total >= plank_target:
				plank_hint += "\nPo ukończeniu zleconych partii desek wystarczy."
			else:
				plank_hint += "\nDo celu brakuje: %d. Zapewnij dostawy kłód." % (plank_target - coverage.total)
		plank_hint += "\nWspólny zapas obejmuje też deski poza magazynem."
		var warehouse := world.get_warehouse()
		if not warehouse.get_stockpile_cells().any(func(cell: Vector3i) -> bool:
			return warehouse.can_accept(cell, C.BlockType.WOOD_PLANK)):
			plank_hint += "\nBrak miejsca na deski w magazynie. Sprawdź filtry i limity stosów. Zmień filtr pustego stosu na deski lub dobuduj magazyn."
	return [
		{"title": "1. Zbierz surowce", "text": "W Sandbox możesz budować bez najazdów. Użyj Kop / Ścinaj, żeby zebrać kamień i ściąć drzewo. Zaznacz cywila i kliknij flagę prawym przyciskiem, aby przydzielić pracę.", "done": false, "complete": progress.achieved(Progress.Goal.HARVEST)},
		{"title": "2. Przygotuj deski", "text": "Zbuduj Pień Cieśli za 1 kamień. Wybierz Zleć produkcję, wskaż Pień i zleć partię desek. Jedna kłoda daje 2 deski. Zostaw cywilom wolne dojście do surowców i stanowiska.", "done": false, "complete": progress.achieved(Progress.Goal.CHOPPING | Progress.Goal.PLANK)},
		{"title": "3. Uruchom magazyn", "text": "Zbuduj Magazyn z jednej deski i ustaw filtr na wybrany surowiec. Gdy cywil dostarczy pierwszy ładunek, dodaj osobne stosy na materiały, których potrzebujesz do budowy.", "done": false, "complete": progress.achieved(Progress.Goal.STOCKPILE | Progress.Goal.DELIVERY)},
		{"title": "4. Rozbuduj osadę", "text": "Zaplanuj kamienny lub drewniany blok na podpartym polu. Zostaw cywilowi miejsce do pracy i drogę powrotną. Na wyższy poziom poprowadź schody; długie ściany planuj narzędziem Linia.", "done": false, "complete": structure},
		{"title": "5. Utrzymuj zapas desek", "text": plank_hint, "done": false, "complete": plank_target > 0, "completion": "Ćwiczenie wykonane. Ustawiono cel produkcji."}
	]
