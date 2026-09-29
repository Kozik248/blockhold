class_name StructuralIntegrityManager
extends Node


## Spójność siatki: O(V + E), sześciu sąsiadów, bez rekurencji.
## W PoC każdy zajęty voxel y=0 dotyka niezniszczalnego podłoża.

const SIZE := 16
const VOLUME := SIZE * SIZE * SIZE
const NEIGHBORS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP,
	Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]

var use_ground := true
var anchors: Array[Vector3i] = []


func set_anchors(cells: Array[Vector3i], ground_support: bool = false) -> void:
	anchors.assign(cells)
	use_ground = ground_support


static func contains(p: Vector3i) -> bool:
	return p.x >= 0 and p.x < SIZE and p.y >= 0 and p.y < SIZE \
		and p.z >= 0 and p.z < SIZE


static func index_of(p: Vector3i) -> int:
	# Kolejność x, z, y: kolejne warstwy rosną od podłoża.
	return p.x + SIZE * (p.z + SIZE * p.y)


func find_detached(voxels: PackedByteArray) -> Array[Vector3i]:
	assert(voxels.size() == VOLUME)
	var visited := PackedByteArray()
	visited.resize(VOLUME)
	var queue: Array[Vector3i] = []
	var head := 0
	# Multi-source BFS: WSZYSTKIE podpory, a nie tylko jedna.
	var sources: Array[Vector3i] = anchors.duplicate()
	if use_ground:
		for z in range(SIZE):
			for x in range(SIZE):
				sources.append(Vector3i(x, 0, z))
	# Wyspa ma jawne kotwice lewitacji w rdzeniu. Zniszczona kotwica nie
	# podtrzymuje niczego; dobudowane i naturalne odnogi nadal podlegają BFS.
	for p in sources:
		if contains(p) and voxels[index_of(p)] != 0 and visited[index_of(p)] == 0:
			visited[index_of(p)] = 1
			queue.append(p)
	while head < queue.size():
		var p := queue[head]
		head += 1 # Bez kosztownego pop_front() na kolejce BFS.
		for direction: Vector3i in NEIGHBORS:
			var next := p + direction
			if not contains(next):
				continue
			var i := index_of(next)
			if voxels[i] != 0 and visited[i] == 0:
				visited[i] = 1 # Oznaczamy już przy dodaniu do kolejki.
				queue.append(next)
	var detached: Array[Vector3i] = []
	for y in range(SIZE):
		for z in range(SIZE):
			for x in range(SIZE):
				var p := Vector3i(x, y, z)
				var i := index_of(p)
				if voxels[i] != 0 and visited[i] == 0:
					detached.append(p)
	return detached


func find_unsupported_blueprints(voxels: PackedByteArray, blueprints: PackedByteArray) -> Array[Vector3i]:
	# Wywoływane PO BFS rzeczywistych bloków. Ghost nigdy nie wspiera bryły.
	# Reguła projektów jest pionowa, więc porządek y rosnąco usuwa całą
	# osieroconą kolumnę w jednym przebiegu, bez powtarzania BFS.
	var removed: Array[Vector3i] = []
	var invalid: Dictionary = {}
	for y in range(SIZE):
		for z in range(SIZE):
			for x in range(SIZE):
				var cell := Vector3i(x, y, z)
				if blueprints[index_of(cell)] == 0 or y == 0:
					continue
				var below := cell + Vector3i.DOWN
				if voxels[index_of(below)] == 0 \
						and (blueprints[index_of(below)] == 0 or invalid.has(below)):
					removed.append(cell)
					invalid[cell] = true
	return removed
