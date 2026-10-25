extends RefCounted
## Read-only guidance: never claims a task, plans production or searches a route.
const Orders = preload("res://scripts/combat/unit_order.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")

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

static func steps(world: VoxelWorldManager) -> Array[Dictionary]:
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
	var knight := false
	var defender := false
	for worker: WorkerAI in world.get_workers():
		if WorkerRole.is_military(worker.role):
			knight = true
			defender = defender or int(worker.unit_order.kind) in [Orders.Kind.DEFEND, Orders.Kind.HOLD]
	var charged := false
	for rack: WeaponRack in world.get_weapon_racks():
		charged = charged or rack.charges > 0
	return [
		{"title": "1. Zbierz surowce", "text": "Kop / Ścinaj → zetnij 1 drzewo (3 kłody). Zbierz 3 kamienie i 1 rudę. LPM na bloku ustawia flagę: Zaznacz cywila → PPM na flagę. Do pracy zwalnia ekipę z flagi do gospodarki.", "done": false},
		{"title": "2. Uruchom magazyn", "text": "Zbuduj Pień Cieśli (1 kamień) i zleć jedną partię: kłoda → 2 deski. Z pierwszej pary postaw Stojak na broń (1) i magazyn rudy (1). Zbuduj Kuźnię (2 kamienie). Stojak zamówi miecz i automatyczną kolejną parę desek. Z jednej zbuduj magazyn desek (1); ostatnią zachowaj na miecz. Ustaw osobne filtry rudy i desek; poczekaj na dostawy. Stos mieści 4 sztuki jednego rodzaju. Magazyn kłód możesz dobudować później.", "done": stockpile},
		{"title": "3. Wykuj miecz", "text": "Zbuduj Kuźnię (2 kamienie). Pusty Stojak na broń automatycznie zamówi miecz: 1 ruda + 1 deska w magazynach → 1 miecz. Poczekaj na dostawy i produkcję; ręczne Zleć produkcję dodaje osobną partię. Oba składniki muszą trafić do gotowych magazynów. Zachowaj ostatnią deskę na miecz i wolne dojście do Kuźni, magazynów i stojaka.", "done": chopping and forge},
		{"title": "4. Uzbrój cywila", "text": "Zbuduj Stojak na broń. Domyślny rycerz potrzebuje miecza. W menu pustego stojaka możesz wybrać halabardnika: Warsztat robi halabardę z deski i kapalin ze sztabki żelaza; Piec wytapia żelazo z rudy i kryształu opałowego. Cywil dostarczy cały zestaw. Zaznacz cywila i wybierz Uzbrój.", "done": charged or knight},
		{"title": "5. Wyznacz obronę", "text": "Po uzbrojeniu od razu zaznacz obrońcę → Broń punktu → LPM przy Krysztale lub na dojściu wroga. Wydaj ten rozkaz przed dalszą rozbudową. PPM na wroga wskazuje cel ataku. Do pracy odzyskuje cywila i odkłada jego wyposażenie. Trzymaj pozycję pozwala walczyć w aktualnym zasięgu bez pościgu; Stop wstrzymuje działanie. W Inwazji chroń Kryształ przez trzy fale.", "done": defender}
	]
