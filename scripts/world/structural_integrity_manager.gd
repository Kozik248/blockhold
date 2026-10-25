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
	var visited := PackedByteArray()
	visited.resize(VOLUME)
	# Kolejka ID ma stałą pojemność; nie tworzymy Vector3i dla każdego z
	# sześciu sąsiadów. Milion ID nadal mieści się w PackedInt32Array
	# (największy indeks to 1 048 575), a bufor kolejki zajmuje 4 MiB.
	var queue := PackedInt32Array()
	queue.resize(VOLUME)
	var head := 0
	var tail := 0
	var original_voxels := voxels
	var contacts: Dictionary = {}
	var remaining: Array[int] = []
	var constrained := not required_objects.is_empty()
	if constrained:
		voxels = voxels.duplicate()
		# Withhold spans from the initial graph. They may only transmit support
		# after every external contact is reached without their own assistance.
		# This prevents a bridge from propping up its missing end via its deck.
		for object: Dictionary in required_objects:
			for cell: Vector3i in object.cells: voxels[index_of(cell)] = Catalog.BlockType.AIR
		for object_index in range(required_objects.size()):
			var object: Dictionary = required_objects[object_index]
			var needed := 0
			for contact: Vector3i in object.required:
				if contact.y == -1 and ground_support: continue
				needed += 1
				if contains(contact):
					var contact_id := index_of(contact)
					if not contacts.has(contact_id): contacts[contact_id] = []
					contacts[contact_id].append(object_index)
			remaining.append(needed)
			if needed == 0:
				for cell: Vector3i in object.cells:
					var cell_id := index_of(cell)
					voxels[cell_id] = original_voxels[cell_id]
					visited[cell_id] = 1
					queue[tail] = cell_id
					tail += 1
	# Multi-source BFS: WSZYSTKIE podpory, a nie tylko jedna.
	var sources: Array[Vector3i] = support_cells.duplicate()
	if ground_support:
		for z in range(SIZE_Z):
			for x in range(SIZE_X):
				sources.append(Vector3i(x, 0, z))
	# Wyspa ma jawne kotwice lewitacji w rdzeniu. Zniszczona kotwica nie
	# podtrzymuje niczego; dobudowane i naturalne odnogi nadal podlegają BFS.
	for p in sources:
		if contains(p) and voxels[index_of(p)] != Catalog.BlockType.AIR and visited[index_of(p)] == 0:
			visited[index_of(p)] = 1
			queue[tail] = index_of(p)
			tail += 1
	while head < tail:
		var id := queue[head]
		head += 1 # Bez kosztownego pop_front() na kolejce BFS.
		if constrained and contacts.has(id):
			for object_index: int in contacts[id]:
				remaining[object_index] -= 1
				if remaining[object_index] == 0:
					for cell: Vector3i in required_objects[object_index].cells:
						var cell_id := index_of(cell)
						voxels[cell_id] = original_voxels[cell_id]
						if visited[cell_id] == 0:
							visited[cell_id] = 1
							queue[tail] = cell_id
							tail += 1
		var x := id % SIZE_X
		@warning_ignore("integer_division")
		var z := (id / SIZE_X) % SIZE_Z
		@warning_ignore("integer_division")
		var y := id / (SIZE_X * SIZE_Z)
		# Kontrola KAŻDEJ osi zapobiega zawijaniu liniowego indeksu.
		# Sześć rozwiniętych warunków usuwa alokację tablicy sąsiadów w
		# gorącej pętli. visited sprawdzamy jako pierwsze, przed bajtem voxela.
		if x < SIZE_X - 1 and visited[id + 1] == 0 and voxels[id + 1] != Catalog.BlockType.AIR:
			visited[id + 1] = 1
			queue[tail] = id + 1
			tail += 1
		if x > 0 and visited[id - 1] == 0 and voxels[id - 1] != Catalog.BlockType.AIR:
			visited[id - 1] = 1
			queue[tail] = id - 1
			tail += 1
		if z < SIZE_Z - 1 and visited[id + SIZE_X] == 0 and voxels[id + SIZE_X] != Catalog.BlockType.AIR:
			visited[id + SIZE_X] = 1
			queue[tail] = id + SIZE_X
			tail += 1
		if z > 0 and visited[id - SIZE_X] == 0 and voxels[id - SIZE_X] != Catalog.BlockType.AIR:
			visited[id - SIZE_X] = 1
			queue[tail] = id - SIZE_X
			tail += 1
		if y < SIZE_Y - 1 and visited[id + SIZE_X * SIZE_Z] == 0 and voxels[id + SIZE_X * SIZE_Z] != Catalog.BlockType.AIR:
			visited[id + SIZE_X * SIZE_Z] = 1
			queue[tail] = id + SIZE_X * SIZE_Z
			tail += 1
		if y > 0 and visited[id - SIZE_X * SIZE_Z] == 0 and voxels[id - SIZE_X * SIZE_Z] != Catalog.BlockType.AIR:
			visited[id - SIZE_X * SIZE_Z] = 1
			queue[tail] = id - SIZE_X * SIZE_Z
			tail += 1
	var detached: Array[Vector3i] = []
	for id in range(VOLUME):
		if original_voxels[id] != Catalog.BlockType.AIR and visited[id] == 0:
			detached.append(cell_of(id))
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
