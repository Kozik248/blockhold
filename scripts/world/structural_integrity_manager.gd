class_name StructuralIntegrityManager
extends Node

const Catalog = preload("res://scripts/economy/block_catalog.gd")

## Spójność siatki: O(V + E), sześciu sąsiadów, bez rekurencji.
## W PoC każdy zajęty voxel y=0 dotyka niezniszczalnego podłoża.

const SIZE_X := 128
const SIZE_Y := 64
const SIZE_Z := 128
const DIMENSIONS := Vector3i(SIZE_X, SIZE_Y, SIZE_Z)
const VOLUME := SIZE_X * SIZE_Y * SIZE_Z # 1 048 576 bajtów (1 MiB) na bufor.
const LAYER := SIZE_X * SIZE_Z
const NEIGHBORS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP,
	Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]

var use_ground := true
var anchors: Array[Vector3i] = []


func set_anchors(cells: Array[Vector3i], ground_support: bool = false) -> void:
	anchors.assign(cells)
	use_ground = ground_support


static func contains(p: Vector3i) -> bool:
	return p.x >= 0 and p.x < SIZE_X and p.y >= 0 and p.y < SIZE_Y \
		and p.z >= 0 and p.z < SIZE_Z


static func index_of(p: Vector3i) -> int:
	# Kolejność x, z, y: kolejne warstwy rosną od podłoża.
	return p.x + SIZE_X * (p.z + SIZE_Z * p.y)


static func cell_of(index: int) -> Vector3i:
	# Identyczny dekoder dla renderingu, nawigacji i testów.
	@warning_ignore("integer_division")
	var y := index / (SIZE_X * SIZE_Z)
	@warning_ignore("integer_division")
	var z := (index / SIZE_X) % SIZE_Z
	return Vector3i(index % SIZE_X, y, z)


## ID zajętych pól, rosnąco. Puste warstwy i rzędy odrzuca kod silnika, więc
## skan nie czyta w GDScripcie miliona pojedynczych bajtów.
static func occupied_ids(data: PackedByteArray) -> PackedInt32Array:
	var result := PackedInt32Array()
	for layer in range(0, data.size(), LAYER):
		if data.slice(layer, layer + LAYER).count(Catalog.BlockType.AIR) == LAYER:
			continue
		for row in range(layer, layer + LAYER, SIZE_X):
			var cells := data.slice(row, row + SIZE_X)
			if cells.count(Catalog.BlockType.AIR) == SIZE_X:
				continue
			for x in range(SIZE_X):
				if cells[x] != Catalog.BlockType.AIR:
					result.append(row + x)
	return result


## Najwyższe zajęte pole każdej kolumny pod indeksem x + SIZE_X * z, a dla pustej
## kolumny (-1, -1, -1). Skrajne warstwy y są marginesem i się nie liczą.
static func top_cells(data: PackedByteArray) -> Array[Vector3i]:
	var ids := PackedInt32Array()
	ids.resize(LAYER)
	ids.fill(-1)
	for id in occupied_ids(data):
		if id >= LAYER and id < VOLUME - LAYER:
			ids[id % LAYER] = id
	var result: Array[Vector3i] = []
	result.resize(LAYER)
	for column in range(LAYER):
		result[column] = cell_of(ids[column]) if ids[column] >= 0 else Vector3i(-1, -1, -1)
	return result


static func top_cell(data: PackedByteArray, x: int, z: int) -> Vector3i:
	if x >= 0 and x < SIZE_X and z >= 0 and z < SIZE_Z:
		for id in range(x + SIZE_X * z + LAYER * (SIZE_Y - 2), LAYER - 1, -LAYER):
			if data[id] != Catalog.BlockType.AIR:
				return cell_of(id)
	return Vector3i(-1, -1, -1)


func find_detached(voxels: PackedByteArray) -> Array[Vector3i]:
	return compute_detached(voxels, anchors, use_ground)


static func compute_detached(voxels: PackedByteArray,
		support_cells: Array[Vector3i], ground_support: bool, required_objects: Array = []) -> Array[Vector3i]:
	# Pure data API: a background task receives its own immutable voxel/support
	# snapshots. This static method never accesses the instance or scene tree.
	assert(voxels.size() == VOLUME)
	# Mosty i nawisy: sześciokierunkowy BFS przekazuje połączenie z podporą
	# także poziomo pomiędzy komórkami Dużego Klocka. Wystarczy jeden koniec
	# połączony z kotwicą/podłożem dla dotychczasowych prefabów. Obiekty z
	# required_objects wymagają wszystkich niezależnych styków opisanych niżej.
	# Blueprinty nie uczestniczą w tym BFS. Ich całe prefabowe grupy i zależności
	# pionowe/poziome sprawdza osobny zakorzeniony BFS świata. Po zerwaniu
	# ostatniego kontaktu z realnym voxelem _prune_blueprints() usuwa także
	# wzajemnie stykające się duchy, zamiast pozwalać im podtrzymywać się w cyklu.
	# `waiting` to zajęte pola, do których podparcie jeszcze nie dotarło: jeden
	# odczyt mówi naraz, że pole jest pełne i nieodwiedzone. Pusta warstwa pod
	# światem i nad nim zastępuje kontrolę osi Y, dlatego ID w kolejce są
	# przesunięte o LAYER.
	var empty_layer := PackedByteArray()
	empty_layer.resize(LAYER)
	empty_layer.fill(Catalog.BlockType.AIR)
	var waiting := empty_layer.duplicate()
	waiting.append_array(voxels)
	waiting.append_array(empty_layer)
	# Kolejka ma stałą pojemność i same ID: nie tworzymy Vector3i dla każdego z
	# sześciu sąsiadów, a każde zajęte pole trafia do niej najwyżej raz.
	var capacity := VOLUME - voxels.count(Catalog.BlockType.AIR)
	var head := 0
	var tail := 0
	var contacts: Dictionary = {}
	var remaining: Array[int] = []
	var constrained := not required_objects.is_empty()
	# Withhold spans from the initial graph. They may only transmit support
	# after every external contact is reached without their own assistance.
	# This prevents a bridge from propping up its missing end via its deck.
	for object: Dictionary in required_objects:
		capacity += object.cells.size()
		for cell: Vector3i in object.cells:
			waiting[index_of(cell) + LAYER] = Catalog.BlockType.AIR
	var queue := PackedInt32Array()
	queue.resize(capacity)
	for object_index in range(required_objects.size()):
		var object: Dictionary = required_objects[object_index]
		var needed := 0
		for contact: Vector3i in object.required:
			if contact.y == -1 and ground_support: continue
			needed += 1
			if contains(contact):
				var contact_id := index_of(contact) + LAYER
				if not contacts.has(contact_id): contacts[contact_id] = []
				contacts[contact_id].append(object_index)
		remaining.append(needed)
		if needed == 0:
			for cell: Vector3i in object.cells:
				queue[tail] = index_of(cell) + LAYER
				tail += 1
	# Multi-source BFS: WSZYSTKIE podpory, a nie tylko jedna.
	# Wyspa ma jawne kotwice lewitacji w rdzeniu. Zniszczona kotwica nie
	# podtrzymuje niczego; dobudowane i naturalne odnogi nadal podlegają BFS.
	for p in support_cells:
		if contains(p) and waiting[index_of(p) + LAYER] != Catalog.BlockType.AIR:
			waiting[index_of(p) + LAYER] = Catalog.BlockType.AIR
			queue[tail] = index_of(p) + LAYER
			tail += 1
	if ground_support:
		for id in range(LAYER, LAYER * 2):
			if waiting[id] != Catalog.BlockType.AIR:
				waiting[id] = Catalog.BlockType.AIR
				queue[tail] = id
				tail += 1
	while head < tail:
		var id := queue[head]
		head += 1 # Bez kosztownego pop_front() na kolejce BFS.
		if constrained and contacts.has(id):
			for object_index: int in contacts[id]:
				remaining[object_index] -= 1
				if remaining[object_index] == 0:
					for cell: Vector3i in required_objects[object_index].cells:
						queue[tail] = index_of(cell) + LAYER
						tail += 1
		# Sześć rozwiniętych warunków usuwa alokację tablicy sąsiadów w gorącej
		# pętli. Kontrola osi X i Z zapobiega zawijaniu liniowego indeksu; jest
		# druga, bo większość sąsiadów to powietrze albo pola już odwiedzone.
		if waiting[id + 1] != Catalog.BlockType.AIR and id % SIZE_X < SIZE_X - 1:
			waiting[id + 1] = Catalog.BlockType.AIR
			queue[tail] = id + 1
			tail += 1
		if waiting[id - 1] != Catalog.BlockType.AIR and id % SIZE_X > 0:
			waiting[id - 1] = Catalog.BlockType.AIR
			queue[tail] = id - 1
			tail += 1
		if waiting[id + SIZE_X] != Catalog.BlockType.AIR and id % LAYER < LAYER - SIZE_X:
			waiting[id + SIZE_X] = Catalog.BlockType.AIR
			queue[tail] = id + SIZE_X
			tail += 1
		if waiting[id - SIZE_X] != Catalog.BlockType.AIR and id % LAYER >= SIZE_X:
			waiting[id - SIZE_X] = Catalog.BlockType.AIR
			queue[tail] = id - SIZE_X
			tail += 1
		if waiting[id + LAYER] != Catalog.BlockType.AIR:
			waiting[id + LAYER] = Catalog.BlockType.AIR
			queue[tail] = id + LAYER
			tail += 1
		if waiting[id - LAYER] != Catalog.BlockType.AIR:
			waiting[id - LAYER] = Catalog.BlockType.AIR
			queue[tail] = id - LAYER
			tail += 1
	for object_index in range(required_objects.size()):
		if remaining[object_index] > 0:
			for cell: Vector3i in required_objects[object_index].cells:
				waiting[index_of(cell) + LAYER] = voxels[index_of(cell)]
	var detached: Array[Vector3i] = []
	if waiting.count(Catalog.BlockType.AIR) < waiting.size():
		for id in occupied_ids(waiting):
			detached.append(cell_of(id - LAYER))
	return detached


func find_unsupported_blueprints(voxels: PackedByteArray, blueprints: PackedByteArray) -> Array[Vector3i]:
	assert(voxels.size() == VOLUME and blueprints.size() == VOLUME)
	# Pomocnik dla niezależnych jednopolowych duchów, bez metadanych właściciela.
	# Projekty wielopolowe (nawisy) waliduje świat jako całe obiekty w
	# _prune_blueprints(); tej funkcji nie używamy do kasowania ich połówek.
	# Wywoływane PO BFS rzeczywistych bloków. Ghost nigdy nie wspiera bryły.
	# Reguła projektów jest pionowa, więc porządek y rosnąco usuwa całą
	# osieroconą kolumnę w jednym przebiegu, bez powtarzania BFS.
	var removed: Array[Vector3i] = []
	if blueprints.count(Catalog.BlockType.AIR) == VOLUME:
		return removed
	var invalid: Dictionary = {}
	for id in range(SIZE_X * SIZE_Z, VOLUME):
		if blueprints[id] == Catalog.BlockType.AIR:
			continue
		var below := id - SIZE_X * SIZE_Z
		if voxels[below] == Catalog.BlockType.AIR and (blueprints[below] == Catalog.BlockType.AIR or invalid.has(below)):
			removed.append(cell_of(id))
			invalid[id] = true
	return removed
