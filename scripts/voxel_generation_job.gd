extends RefCounted
## Owns private voxel buffers. No Nodes, scene references, Meshes or physics RIDs.
const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Blocks = preload("res://scripts/block_catalog.gd")
const Mesher = preload("res://scripts/voxel_chunk_mesher.gd")
const SIZE_X := Integrity.SIZE_X
const SIZE_Y := Integrity.SIZE_Y
const SIZE_Z := Integrity.SIZE_Z
const VOLUME := Integrity.VOLUME
const ISLAND_TERRACE_HEIGHT := 4.0
const CHUNK_SIZE := 16
var seed_value := 1
var tree_probability := 0.04
var surface_ore_probability := 0.02
var special_arrays: Dictionary = {}
var voxels := PackedByteArray()
var last_island_seed := 1
var island_anchors: Array[Vector3i] = []
var tree_cells: Array[Vector3i] = []
var base_cell := Vector3i(-1, -1, -1)
var _tree_supports: Dictionary = {}
var _result: Dictionary = {}
var _cancelled := false
var _mutex := Mutex.new()


func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()


func is_cancelled() -> bool:
	_mutex.lock()
	var cancelled := _cancelled
	_mutex.unlock()
	return cancelled


func take_result() -> Dictionary:
	_mutex.lock()
	var result := _result
	_result = {}
	_mutex.unlock()
	return result


func _generate_island_thread() -> void:
	generate_island(seed_value)
	if is_cancelled():
		return
	_plan_trees_and_base()
	if is_cancelled():
		return
	var solid_ids: Dictionary = {}
	var walkable_ids := PackedInt32Array()
	var tree_occupancy: Dictionary = {}
	for support in tree_cells:
		for height in range(1, 4):
			tree_occupancy[support + Vector3i.UP * height] = true
	var layer := SIZE_X * SIZE_Z
	for y in range(SIZE_Y):
		if is_cancelled():
			return
		for id in range(y * layer, (y + 1) * layer):
			if voxels[id] == Blocks.BlockType.AIR:
				continue
			solid_ids[id] = true
			if y + 2 >= SIZE_Y or voxels[id + layer] != Blocks.BlockType.AIR or voxels[id + 2 * layer] != Blocks.BlockType.AIR:
				continue
			var cell := Integrity.cell_of(id)
			if not tree_occupancy.has(cell + Vector3i.UP) and not tree_occupancy.has(cell + Vector3i.UP * 2):
				walkable_ids.append(id)
	var chunks: Dictionary = {}
	for y in range(0, SIZE_Y, CHUNK_SIZE):
		for z in range(0, SIZE_Z, CHUNK_SIZE):
			for x in range(0, SIZE_X, CHUNK_SIZE):
				if is_cancelled():
					return
				var origin := Vector3i(x, y, z)
				var geometry := Mesher.build(voxels, {}, special_arrays, origin, origin + Vector3i.ONE * CHUNK_SIZE)
				if not geometry.surfaces.is_empty():
					chunks[origin / CHUNK_SIZE] = geometry
	_mutex.lock()
	_result = {"voxels": voxels, "seed": last_island_seed, "anchors": island_anchors,
		"trees": tree_cells, "base": base_cell, "chunks": chunks, "solid_ids": solid_ids,
		"walkable_ids": walkable_ids, "tree_occupancy": tree_occupancy}
	_mutex.unlock()


func get_voxel_material(cell: Vector3i) -> Blocks.BlockType:
	return voxels[Integrity.index_of(cell)] as Blocks.BlockType if Integrity.contains(cell) else Blocks.BlockType.AIR


func generate_island(seed_value: int) -> void:
	# Dane terenu są deterministyczne dla podanego seeda. Zero wybiera nowy.
	last_island_seed = seed_value if seed_value != 0 else int(randi() & 0x7fffffff) + 1
	voxels.resize(VOLUME)
	voxels.fill(Blocks.BlockType.AIR)
	var noise := FastNoiseLite.new()
	noise.seed = last_island_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	# Dwa szerokie pola szumu: 0.015625 dla mapy 128×64×128.
	noise.frequency = 2.0 / float(maxi(SIZE_X, SIZE_Z))
	noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed
	var center := Vector3(SIZE_X * 0.5, SIZE_Y * 0.5, SIZE_Z * 0.5)
	# Tarasujemy WYSOKOŚĆ razem z falloffem, a nie tylko sam szum.
	# Inaczej gładka elipsoida nadal tworzyłaby zbocza na każdej półce.
	# Jeden odczyt szumu 2D na kolumnę daje płaskie, szerokie dachy bez dziur.
	var terrace_tops := PackedInt32Array()
	terrace_tops.resize(SIZE_X * SIZE_Z)
	terrace_tops.fill(-1)
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var radial := Vector2((x + 0.5 - center.x) / (SIZE_X * 0.42),
				(z + 0.5 - center.z) / (SIZE_Z * 0.42))
			var falloff := 1.0 - radial.length_squared()
			var relief := falloff + noise.get_noise_2d(x, z) * 0.23
			if relief <= 0.0:
				continue
			var height := center.y + SIZE_Y * 0.22 * sqrt(relief)
			var stepped_height := snappedf(height, ISLAND_TERRACE_HEIGHT)
			# Height oznacza górną ścianę voxela; ostatnia warstwa to powietrze.
			terrace_tops[x + SIZE_X * z] = clampi(roundi(stepped_height) - 1,
				floori(center.y), SIZE_Y - 3)
	# Dolna połowa zachowuje szum 3D i rosnące promienie elipsoidy:
	# wąski, nieregularny szpic pod rozłożystymi płaskowyżami.
	for y in range(1, SIZE_Y - 1):
		if is_cancelled():
			return
		var taper := smoothstep(SIZE_Y * 0.04, center.y, float(y))
		var radius_x := lerpf(SIZE_X * 0.09, SIZE_X * 0.42, taper)
		var radius_z := lerpf(SIZE_Z * 0.09, SIZE_Z * 0.42, taper)
		for z in range(1, SIZE_Z - 1):
			for x in range(1, SIZE_X - 1):
				if y >= center.y:
					if y <= terrace_tops[x + SIZE_X * z]:
						voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.STONE
					continue
				var p := Vector3(x + 0.5, y + 0.5, z + 0.5) - center
				var vertical_radius := SIZE_Y * (0.22 if p.y >= 0.0 else 0.44)
				var normalized := Vector3(p.x / radius_x, p.y / vertical_radius, p.z / radius_z)
				var density := 1.0 - normalized.length_squared() + noise.get_noise_3d(x, y, z) * 0.23
				if density > 0.0:
					voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.STONE
	# Usuwamy odizolowane piksele szumu jeszcze przed tworzeniem fizyki.
	island_anchors.clear()
	for x in [SIZE_X / 2 - 1, SIZE_X / 2]:
		for z in [SIZE_Z / 2 - 1, SIZE_Z / 2]:
			var anchor := Vector3i(x, floori(SIZE_Y * 0.375), z)
			if get_voxel_material(anchor) != Blocks.BlockType.AIR:
				island_anchors.append(anchor)
	for cell in Integrity.compute_detached(voxels, island_anchors, false):
		voxels[Integrity.index_of(cell)] = Blocks.BlockType.AIR
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var top := _top_cell(x, z)
			if top.y < 1:
				continue
			var depth := rng.randi_range(1, 2)
			for offset in range(depth):
				var cell := top + Vector3i.DOWN * offset
				if get_voxel_material(cell) == Blocks.BlockType.STONE:
					voxels[Integrity.index_of(cell)] = Blocks.BlockType.DIRT
	# Większe żyły skalują pulę rudy z objętością nowej wyspy. Start żyły
	# jest losowy, wzrost nie przekracza powietrza ani warstwy ziemi.
	var ore_candidates: Array[Vector3i] = []
	for y in range(2, SIZE_Y - 2):
		if is_cancelled():
			return
		for z in range(2, SIZE_Z - 2):
			for x in range(2, SIZE_X - 2):
				var cell := Vector3i(x, y, z)
				if _interior_rock(cell):
					ore_candidates.append(cell)
	for start in ore_candidates:
		if is_cancelled():
			return
		if rng.randf() >= 0.035:
			continue
		var cell := start
		for step in range(rng.randi_range(3, 7)):
			if _interior_rock(cell):
				voxels[Integrity.index_of(cell)] = Blocks.BlockType.ORE
			var options: Array[Vector3i] = []
			for direction: Vector3i in Integrity.NEIGHBORS:
				if _interior_rock(cell + direction):
					options.append(cell + direction)
			if options.is_empty():
				break
			cell = options[rng.randi_range(0, options.size() - 1)]
	# Ekonomia startowa zawsze ma co najmniej jedną użyteczną żyłę.
	if not voxels.has(Blocks.BlockType.ORE) and not ore_candidates.is_empty():
		var first := ore_candidates[rng.randi_range(0, ore_candidates.size() - 1)]
		voxels[Integrity.index_of(first)] = Blocks.BlockType.ORE
		for direction: Vector3i in Integrity.NEIGHBORS:
			if _interior_rock(first + direction):
				voxels[Integrity.index_of(first + direction)] = Blocks.BlockType.ORE
				break
	# Oddzielny RNG: prawdopodobieństwo odkrywek nie zmienia żył głębinowych.
	_generate_surface_ore()


func _generate_surface_ore() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed ^ 0x6f7265
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var top := _top_cell(x, z)
			# Tylko istniejąca warstwa ziemi: nic w pustce ani na obrzeżach.
			if get_voxel_material(top) != Blocks.BlockType.DIRT or rng.randf() >= surface_ore_probability:
				continue
			voxels[Integrity.index_of(top)] = Blocks.BlockType.ORE
			var raised := top + Vector3i.UP
			# contains() dopuszcza ostatnią warstwę, lecz margines musi być pusty.
			if Integrity.contains(raised) and raised.y < SIZE_Y - 1 \
					and get_voxel_material(raised) == Blocks.BlockType.AIR:
				voxels[Integrity.index_of(raised)] = Blocks.BlockType.ORE
			# Odkrywka ma także 2–4 sąsiadujące pola na powierzchni plateau.
			# Kroczymy tylko po ziemi; nigdy nie przerzucamy rudy ponad pustką.
			var cell := top
			for step in range(rng.randi_range(1, 3)):
				var options: Array[Vector3i] = []
				for direction: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
					var neighbor := _top_cell(cell.x + direction.x, cell.z + direction.z)
					if absi(neighbor.y - cell.y) <= 1 and get_voxel_material(neighbor) == Blocks.BlockType.DIRT:
						options.append(neighbor)
				if options.is_empty():
					break
				cell = options[rng.randi_range(0, options.size() - 1)]
				voxels[Integrity.index_of(cell)] = Blocks.BlockType.ORE


func _interior_rock(cell: Vector3i) -> bool:
	if get_voxel_material(cell) != Blocks.BlockType.STONE:
		return false
	for direction: Vector3i in Integrity.NEIGHBORS:
		if get_voxel_material(cell + direction) == Blocks.BlockType.AIR:
			return false
	return true


func _top_cell(x: int, z: int) -> Vector3i:
	for y in range(SIZE_Y - 2, 0, -1):
		if get_voxel_material(Vector3i(x, y, z)) != Blocks.BlockType.AIR:
			return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


func _plan_trees_and_base() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed ^ 0x51f03
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var top := _top_cell(x, z)
			if get_voxel_material(top) == Blocks.BlockType.DIRT and rng.randf() < tree_probability:
				_tree_supports[top] = true
	base_cell = _find_base_site()
	if base_cell.x < 0:
		base_cell = _make_base_terrace()
	tree_cells.assign(_tree_supports.keys())


func _find_base_site() -> Vector3i:
	var best := Vector3i(-1, -1, -1)
	var score := INF
	# Cache dachów: przy milionowej mapie nie skanujemy każdej z dziewięciu
	# kolumn od nowa dla każdego kandydata na bazę.
	var tops: Array[Vector3i] = []
	tops.resize(SIZE_X * SIZE_Z)
	for z in range(SIZE_Z):
		for x in range(SIZE_X):
			tops[x + SIZE_X * z] = _top_cell(x, z)
	# Płaskie 3×3 ziemi bez drzew i rudy: czyste pole Kryształu i cywilów.
	for z in range(3, SIZE_Z - 3):
		for x in range(3, SIZE_X - 3):
			var top := tops[x + SIZE_X * z]
			var distance := Vector2(x + 0.5 - SIZE_X * 0.5, z + 0.5 - SIZE_Z * 0.5).length_squared()
			if distance >= score or get_voxel_material(top) != Blocks.BlockType.DIRT:
				continue
			var valid := top.y > 1 and top.y < SIZE_Y - 2
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var neighbor := tops[x + dx + SIZE_X * (z + dz)]
					if neighbor.y != top.y or get_voxel_material(neighbor) != Blocks.BlockType.DIRT \
							or _tree_supports.has(neighbor):
						valid = false
			if valid and distance < score:
				best = top
				score = distance
	return best


func _make_base_terrace() -> Vector3i:
	# Awaryjnie, gdy szum/drzewa/ruda nie pozostawiły płaskiego 3×3: mały taras.
	# Czyści też wystające złoża i daje ziemię bez tworzenia darmowego lootu.
	# Nie spłaszczamy całej wyspy i nie tworzymy bloków na marginesach.
	var center_x := SIZE_X / 2
	var center_z := SIZE_Z / 2
	var center := _top_cell(center_x, center_z)
	var height := clampi(center.y, floori(SIZE_Y * 0.5), SIZE_Y - 4)
	for z in range(center_z - 1, center_z + 2):
		for x in range(center_x - 1, center_x + 2):
			_tree_supports.erase(_top_cell(x, z))
			for y in range(height + 1, SIZE_Y - 1):
				voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.AIR
			for y in range(floori(SIZE_Y * 0.375), height + 1):
				voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.DIRT if y >= height - 1 else Blocks.BlockType.STONE
	return Vector3i(center_x, height, center_z)


