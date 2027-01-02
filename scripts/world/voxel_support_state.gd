extends RefCounted
## Wynik sprawdzenia spójności świata. `voxels` zawiera tylko pola, które mają
## podparcie, dlatego następne sprawdzenie bada wyłącznie otoczenie pól
## zmienionych od tej chwili: wykopanie jednego bloku nie przegląda całej wyspy.
## Wynik jest zawsze taki sam jak z Integrity.compute_detached(). Gotowy stan się
## nie zmienia, więc może go czytać inny wątek.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const AIR := Integrity.Catalog.BlockType.AIR
const SIZE_X := Integrity.SIZE_X
const LAYER := Integrity.LAYER
const STEPS: Array[int] = [1, -1, SIZE_X, -SIZE_X, LAYER, -LAYER]
# Przy większej zmianie albo dłuższym szukaniu taniej wychodzi cała bryła.
const CHANGE_LIMIT := 256
const VISIT_LIMIT := 8000
const TURN := 16

var voxels := PackedByteArray()
var detached: Array[Vector3i] = []
var checked_everything := false
var _support_cells: Array[Vector3i] = []
var _ground_support := true
var _required_objects: Array = []
var _anchors: Dictionary = {} # ID pól, które trzymają się same.
var _spans: Dictionary = {} # ID pola obiektu z required_objects -> true, jego styku -> false.
var _visits := 0


## Spójny kawałek bryły, który rośnie od sąsiada usuniętego pola.
class Part:
	var cells := PackedInt32Array()
	var next := 0 # Pola przed tą pozycją mają już sprawdzonych sąsiadów.
	var holds := false
	var touches_span := false

	func join(other: Part) -> void:
		var all := cells.slice(0, next)
		all.append_array(other.cells.slice(0, other.next))
		all.append_array(cells.slice(next))
		all.append_array(other.cells.slice(other.next))
		cells = all
		next += other.next
		touches_span = touches_span or other.touches_span


static func check(data: PackedByteArray, support_cells: Array[Vector3i], ground_support: bool,
		required_objects: Array = [], previous: RefCounted = null) -> RefCounted:
	var state := new()
	state._support_cells.assign(support_cells)
	state._ground_support = ground_support
	state._required_objects = required_objects.duplicate(true)
	if previous != null and previous._ground_support == ground_support \
			and previous._support_cells == support_cells and previous._required_objects == required_objects:
		state._anchors = previous._anchors
		state._spans = previous._spans
		if state._check_changes(previous.voxels, data):
			return state
	else:
		state._index_rules()
	state._check_everything(data)
	return state


func _index_rules() -> void:
	for cell in _support_cells:
		if Integrity.contains(cell):
			_anchors[Integrity.index_of(cell)] = true
	for object: Dictionary in _required_objects:
		for contact: Vector3i in object.required:
			if Integrity.contains(contact):
				_spans[Integrity.index_of(contact)] = false
	for object: Dictionary in _required_objects:
		for cell: Vector3i in object.cells:
			_spans[Integrity.index_of(cell)] = true


func _check_everything(data: PackedByteArray) -> void:
	checked_everything = true
	detached = Integrity.compute_detached(data, _support_cells, _ground_support, _required_objects)
	voxels = data.duplicate()
	for cell in detached:
		voxels[Integrity.index_of(cell)] = AIR


## Zwraca false, gdy o wyniku musi zdecydować sprawdzenie całej bryły.
func _check_changes(before: PackedByteArray, after: PackedByteArray) -> bool:
	var removed := PackedInt32Array()
	var added := PackedInt32Array()
	for layer in range(0, Integrity.VOLUME, LAYER):
		if before.slice(layer, layer + LAYER) == after.slice(layer, layer + LAYER):
			continue
		for row in range(layer, layer + LAYER, SIZE_X):
			var old_row := before.slice(row, row + SIZE_X)
			var new_row := after.slice(row, row + SIZE_X)
			if old_row == new_row:
				continue
			for x in range(SIZE_X):
				if (old_row[x] == AIR) != (new_row[x] == AIR):
					if _spans.has(row + x): return false
					if new_row[x] == AIR: removed.append(row + x)
					else: added.append(row + x)
			if removed.size() + added.size() > CHANGE_LIMIT: return false
	# Najpierw dokładamy nowe pola do starej bryły, a potem wyjmujemy usunięte po
	# jednym. Przed każdym krokiem wszystko w `voxels` ma więc podparcie.
	voxels = after.duplicate()
	for id in removed:
		voxels[id] = before[id]
	var loose := _drop_floating(added, before)
	for hole in removed:
		if voxels[hole] == AIR:
			continue # Odpadło razem z wcześniej odciętą częścią.
		voxels[hole] = AIR
		for part in _parts_around(hole):
			for id in part.cells:
				voxels[id] = AIR
			loose.append_array(part.cells)
		if _visits > VISIT_LIMIT:
			return false
	loose.sort()
	for id in loose:
		if after[id] != AIR:
			detached.append(Integrity.cell_of(id))
	return true


func _is_anchor(id: int) -> bool:
	return _anchors.has(id) or (_ground_support and id < LAYER)


## Nowe pola trzymają się, jeżeli ich grupa dotyka starej bryły albo ma kotwicę.
func _drop_floating(added: PackedInt32Array, before: PackedByteArray) -> PackedInt32Array:
	var floating := PackedInt32Array()
	var waiting: Dictionary = {}
	for id in added:
		waiting[id] = true
	for first in added:
		if not waiting.erase(first):
			continue
		var group := PackedInt32Array([first])
		var holds := false
		var head := 0
		while head < group.size():
			var id := group[head]
			head += 1
			holds = holds or _is_anchor(id)
			for step in STEPS:
				var next := id + step
				if not _adjacent(id, next):
					continue
				if waiting.erase(next):
					group.append(next)
				elif before[next] != AIR:
					holds = true
		if not holds:
			floating.append_array(group)
			for id in group:
				voxels[id] = AIR
	return floating


static func _adjacent(id: int, next: int) -> bool:
	# Liniowy indeks zawija się na końcu rzędu i warstwy.
	return next >= 0 and next < Integrity.VOLUME \
		and absi(next % SIZE_X - id % SIZE_X) <= 1 and absi(next % LAYER - id % LAYER) <= SIZE_X


## Części, które po usunięciu pola `hole` nie mają już podparcia. Oderwać może się
## tylko coś, co stykało się z tym polem. Wszystkie takie miejsca rosną na zmianę,
## więc mały odcięty kawałek kończy się, zanim przejrzymy resztę wyspy.
func _parts_around(hole: int) -> Array[Part]:
	var loose: Array[Part] = []
	var growing: Array[Part] = []
	var part_of: Dictionary = {} # ID pola -> część, która je znalazła.
	for step in STEPS:
		var next := hole + step
		if not _adjacent(hole, next) or voxels[next] == AIR:
			continue
		if _spans.has(next): # Obiekt mógł trzymać się tego pola albo je trzymać.
			_visits = VISIT_LIMIT + 1
			return loose
		var part := Part.new()
		part.cells.append(next)
		part_of[next] = part
		growing.append(part)
	# Usunięte pole miało podparcie od któregoś sąsiada, więc co najmniej jedna
	# część nadal je ma: ostatniej nie trzeba sprawdzać. Nie wiemy tego, gdy pole
	# samo było kotwicą albo gdy inna część już znalazła swoją.
	var last_holds := not _is_anchor(hole)
	while growing.size() > (1 if last_holds else 0) and _visits <= VISIT_LIMIT:
		for part: Part in growing.duplicate():
			if part not in growing:
				continue # Dołączyła do innej w tym samym obiegu.
			for turn in range(TURN):
				if part.next == part.cells.size():
					if part.touches_span:
						_visits = VISIT_LIMIT + 1
						return loose
					loose.append(part)
					growing.erase(part)
					break
				_visit(part, part_of, growing)
				if part.holds:
					last_holds = false
					growing.erase(part)
					break
	return loose


func _visit(part: Part, part_of: Dictionary, growing: Array[Part]) -> void:
	var id := part.cells[part.next]
	part.next += 1
	_visits += 1
	if _is_anchor(id):
		part.holds = true
		return
	for step in STEPS:
		var next := id + step
		if not _adjacent(id, next) or voxels[next] == AIR:
			continue
		if _spans.has(next):
			part.touches_span = true
			if _spans[next]:
				continue # Obiekt przenosi podparcie dopiero po wszystkich stykach.
		if not part_of.has(next):
			part_of[next] = part
			part.cells.append(next)
			continue
		var other: Part = part_of[next]
		if other == part:
			continue
		if other.holds:
			part.holds = true
			return
		part.join(other)
		growing.erase(other)
		for cell in other.cells:
			part_of[cell] = part
