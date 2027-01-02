extends RefCounted
## Owns private voxel buffers. No Nodes, scene references, Meshes or physics RIDs.
const Biome=preload("res://scripts/system/map_biome.gd")
var map_biome:String=Biome.DEFAULT
const Layouts = preload("res://scripts/world/world_map_layout.gd")
var map_layout:String = Layouts.SINGLE
const Definition=preload("res://scripts/system/map_definition.gd")
var _custom_terrain:=PackedByteArray()
var _custom_definition:Dictionary={}
var _generation_started:bool=false
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Blocks = preload("res://scripts/economy/block_catalog.gd")
const Mesher = preload("res://scripts/world/voxel_chunk_mesher.gd")
const SIZE_X := Integrity.SIZE_X
const SIZE_Y := Integrity.SIZE_Y
const SIZE_Z := Integrity.SIZE_Z
const VOLUME := Integrity.VOLUME
const ISLAND_TERRACE_HEIGHT := 4.0
const CHUNK_SIZE := 16
var seed_value := 1
var tree_probability := 0.065
var orange_enabled := false
var orange_cells: Array[Vector3i] = []
var fuel_enabled := false
var fuel_cells: Array[Vector3i] = []
var fiber_enabled := false
var fiber_cells: Array[Vector3i] = []
var surface_ore_probability := 0.03
var terrace_height: int = 4
var terrace_noise_scale: float = 1.4
var island_radius_fraction: float = 0.43
var last_generation_usec := 0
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


func configure_custom_map(raw:PackedByteArray,definition:Dictionary,biome:String=Biome.DEFAULT)->Error:
	var validation:Dictionary=Definition.inspect(raw,definition)
	if not validation.valid or not Biome.valid(biome):return ERR_INVALID_DATA
	_mutex.lock()
	if _generation_started:
		_mutex.unlock()
		return ERR_BUSY
	map_biome=biome
	_custom_terrain=raw.duplicate()
	_custom_definition=definition.duplicate(true)
	_mutex.unlock()
	return OK


func _generate_island_thread() -> void:
	_mutex.lock()
	_generation_started=true
	_mutex.unlock()
	if _custom_definition.is_empty():
		generate_island(seed_value)
		if is_cancelled():return
		_plan_trees_and_base()
		_plan_fuel_outcrops()
		_plan_orange_outcrops()
	else:
		voxels=_custom_terrain.duplicate()
		last_island_seed=seed_value
		base_cell=Definition._cell(_custom_definition.crystal)
		island_anchors.clear();tree_cells.clear();fiber_cells.clear()
		for value:Array in _custom_definition.anchors:island_anchors.append(Definition._cell(value))
		for value:Array in _custom_definition.trees:tree_cells.append(Definition._cell(value))
		for value:Array in _custom_definition.fiber_plants:fiber_cells.append(Definition._cell(value))
	if is_cancelled():return
	var solid_ids: Dictionary = {}
	var walkable_ids := PackedInt32Array()
	var tree_occupancy: Dictionary = {}
	for support in tree_cells:
		for height in range(1, 4):
			tree_occupancy[support + Vector3i.UP * height] = true
	for support in fiber_cells: tree_occupancy[support+Vector3i.UP] = true
	const LAYER := Integrity.LAYER
	for id in Integrity.occupied_ids(voxels):
		solid_ids[id] = true
		if id >= VOLUME - 2 * LAYER or voxels[id + LAYER] != Blocks.BlockType.AIR or voxels[id + 2 * LAYER] != Blocks.BlockType.AIR:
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
				var geometry := Mesher.build(voxels, Biome.render_snapshot(map_biome), special_arrays, origin, origin + Vector3i.ONE * CHUNK_SIZE)
				if not geometry.surfaces.is_empty():
					chunks[origin / CHUNK_SIZE] = geometry
	_mutex.lock()
	_result = {"voxels": voxels, "seed": last_island_seed, "anchors": island_anchors,
		"trees": tree_cells, "fiber_plants":fiber_cells, "base": base_cell, "chunks": chunks, "solid_ids": solid_ids,
		"walkable_ids": walkable_ids, "tree_occupancy": tree_occupancy}
	if not _custom_definition.is_empty():
		var starts:Array[Vector3i]=[]
		for value:Array in _custom_definition.spawns:starts.append(Definition._cell(value))
		_result["start_cells"]=starts
		_result["enemy_spawn"]=Definition._cell(_custom_definition.enemy_spawn)
		_result["authored_definition"]=_custom_definition.duplicate(true)
	_mutex.unlock()


func get_voxel_material(cell: Vector3i) -> Blocks.BlockType:
	return voxels[Integrity.index_of(cell)] as Blocks.BlockType if Integrity.contains(cell) else Blocks.BlockType.AIR


func generate_island(seed_value: int) -> void:
	# Dane terenu są deterministyczne dla podanego seeda. Zero wybiera nowy.
	var started := Time.get_ticks_usec()
	last_island_seed = seed_value if seed_value != 0 else int(randi() & 0x7fffffff) + 1
	voxels.resize(VOLUME)
	voxels.fill(Blocks.BlockType.AIR)
	var horizontal_size := float(maxi(SIZE_X, SIZE_Z))
	var height_noise := FastNoiseLite.new()
	height_noise.seed = last_island_seed
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	height_noise.frequency = terrace_noise_scale / horizontal_size
	height_noise.fractal_octaves = 2 # Wide formations; no high-frequency peaks.
	var outline_noise := FastNoiseLite.new()
	outline_noise.seed = last_island_seed ^ 0x51a9
	outline_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	outline_noise.frequency = 2.0 / horizontal_size
	outline_noise.fractal_octaves = 2
	var ore_noise := FastNoiseLite.new()
	ore_noise.seed = last_island_seed ^ 0x6f7265
	ore_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ore_noise.frequency = 7.0 / horizontal_size
	ore_noise.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed
	var step := clampi(terrace_height, 2, 8)
	var center := Vector2(SIZE_X * 0.5, SIZE_Z * 0.5)
	var radius := Vector2(SIZE_X, SIZE_Z) * clampf(island_radius_fraction, 0.3, 0.46)
	var lobes:Array[Vector3] = Layouts.lobes(map_layout)
	var layer_stride := SIZE_X * SIZE_Z
	var core_candidates := PackedInt32Array()
	# Sample broad roof/outline fields once per XZ column, rather than sampling
	# 3D density in all one million cells (most of which are empty). Filling the
	# bounded solid interval still produces a real 3D voxel body for mining/BFS.
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var normalized := (Vector2(x + 0.5, z + 0.5) - center) / radius
			var distance := normalized.length()
			if not lobes.is_empty():
				distance = INF
				for lobe:Vector3 in lobes:
					var lobe_center := Vector2(SIZE_X*lobe.x,SIZE_Z*lobe.y)
					var lobe_radius := Vector2(SIZE_X,SIZE_Z)*lobe.z
					distance = minf(distance,((Vector2(x+0.5,z+0.5)-lobe_center)/lobe_radius).length())
			if map_layout==Layouts.SIEGE and x>=SIZE_X/4 and x<SIZE_X*3/4:
				distance=minf(distance,absf(z+0.5-SIZE_Z*0.5)/3.5)
			var radial := distance + outline_noise.get_noise_2d(x,z)*0.065
			if radial >= 1.0:
				continue # Falloff leaves all four outer side layers as AIR.
			radial = maxf(radial, 0.0)
			var rim_falloff := smoothstep(0.65, 1.0, radial)
			var raw_height := SIZE_Y * 0.66 + height_noise.get_noise_2d(x, z) * SIZE_Y * 0.15 \
				- rim_falloff * SIZE_Y * 0.14
			# Quantize AFTER falloff: neighboring columns stay perfectly level,
			# then jump by a complete terrace instead of becoming rolling slopes.
			var top_y := clampi(roundi(raw_height / step) * step, step, SIZE_Y - 4)
			if map_layout==Layouts.SIEGE:top_y=floori(SIZE_Y*0.625)
			var underside := outline_noise.get_noise_3d(x, SIZE_Y * 0.19, z) * 2.0
			var bottom_y := clampi(roundi(lerpf(SIZE_Y * 0.08, top_y - 5.0, \
				pow(radial, 1.7)) + underside), 1, top_y - 3)
			var soil_depth := rng.randi_range(1, 2)
			var column_id := x + SIZE_X * z
			for y in range(bottom_y, top_y + 1):
				var point_id := column_id + layer_stride * y
				voxels[point_id] = Blocks.BlockType.DIRT if y > top_y - soil_depth else Blocks.BlockType.STONE
				if y > bottom_y and y < top_y - 2:
					core_candidates.append(point_id)
	# Usuwamy odizolowane piksele szumu jeszcze przed tworzeniem fizyki.
	island_anchors.clear()
	for x in [SIZE_X / 2 - 1, SIZE_X / 2]:
		for z in [SIZE_Z / 2 - 1, SIZE_Z / 2]:
			var anchor := Vector3i(x, floori(SIZE_Y * 0.375), z)
			if get_voxel_material(anchor) != Blocks.BlockType.AIR:
				island_anchors.append(anchor)
	for lobe:Vector3 in lobes:
		var cx:int = roundi(SIZE_X*lobe.x)
		var cz:int = roundi(SIZE_Z*lobe.y)
		for x:int in [cx-1,cx]:
			for z:int in [cz-1,cz]:
				var anchor := Vector3i(x,floori(SIZE_Y*0.375),z)
				if get_voxel_material(anchor)!=Blocks.BlockType.AIR and anchor not in island_anchors:island_anchors.append(anchor)
	for cell in Integrity.compute_detached(voxels, island_anchors, false):
		voxels[Integrity.index_of(cell)] = Blocks.BlockType.AIR
	# A correlated 3D field produces clustered veins at every depth, with
	# density scaled to the larger rock volume. Only fully embedded rock is ore.
	var first_interior := -1
	for point_id: int in core_candidates:
		@warning_ignore("integer_division")
		if ore_noise.get_noise_3d(point_id % SIZE_X, point_id / layer_stride, point_id / SIZE_X % SIZE_Z) <= 0.2:
			continue
		if _interior_rock(point_id):
			voxels[point_id] = Blocks.BlockType.ORE
			first_interior = point_id
	# Ekonomia startowa zawsze ma co najmniej jedną użyteczną żyłę.
	if first_interior < 0:
		for point_id: int in core_candidates:
			if _interior_rock(point_id):
				voxels[point_id] = Blocks.BlockType.ORE
				break
	# Independent RNG for visible outcrops, which remain incompatible with trees.
	_generate_surface_ore()
	last_generation_usec = Time.get_ticks_usec() - started


func _generate_surface_ore() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed ^ 0x6f7265
	# Ruda podnosi najwyżej kolumnę, na której właśnie stoimy, więc dachy
	# policzone raz pozostają aktualne dla wszystkich następnych kolumn.
	var tops := Integrity.top_cells(voxels)
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var top := tops[x + SIZE_X * z]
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


func _interior_rock(id: int) -> bool:
	# Kandydaci leżą w środku kolumny i z dala od brzegu mapy, więc zawsze mają
	# komplet sześciu sąsiadów.
	const LAYER := Integrity.LAYER
	return voxels[id] == Blocks.BlockType.STONE \
		and voxels[id + 1] != Blocks.BlockType.AIR and voxels[id - 1] != Blocks.BlockType.AIR \
		and voxels[id + SIZE_X] != Blocks.BlockType.AIR and voxels[id - SIZE_X] != Blocks.BlockType.AIR \
		and voxels[id + LAYER] != Blocks.BlockType.AIR and voxels[id - LAYER] != Blocks.BlockType.AIR


func _top_cell(x: int, z: int) -> Vector3i:
	return Integrity.top_cell(voxels, x, z)


func _plan_trees_and_base() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed ^ 0x51f03
	var tops := Integrity.top_cells(voxels)
	for z in range(1, SIZE_Z - 1):
		if is_cancelled():
			return
		for x in range(1, SIZE_X - 1):
			var top := tops[x + SIZE_X * z]
			if get_voxel_material(top) == Blocks.BlockType.DIRT and rng.randf() < tree_probability:
				_tree_supports[top] = true
	base_cell = _find_base_site(tops)
	if base_cell.x < 0:
		base_cell = _make_base_terrace()
	tree_cells.assign(_tree_supports.keys())
	_plan_fiber_plants()


func _find_base_site(tops: Array[Vector3i]) -> Vector3i:
	var best := Vector3i(-1, -1, -1)
	var score := INF
	# Płaskie 3×3 ziemi bez drzew i rudy: czyste pole Kryształu i cywilów.
	for z in range(3, SIZE_Z - 3):
		for x in range(3, SIZE_X - 3):
			var top := tops[x + SIZE_X * z]
			var distance := Vector2(x + 0.5 - SIZE_X * 0.5, z + 0.5 - SIZE_Z * 0.5).length_squared()
			if map_layout==Layouts.SIEGE:distance=Vector2(x+0.5-SIZE_X*0.25,z+0.5-SIZE_Z*0.5).length_squared()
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
	if map_layout==Layouts.SIEGE:center_x=SIZE_X/4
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

func _plan_fiber_plants() -> void:
	fiber_cells.clear()
	if not fiber_enabled or not Integrity.contains(base_cell): return
	# Authored accessible patch, independent of terrain/tree RNG and old positions.
	var pending: Array[Vector3i] = [base_cell]
	var seen: Dictionary = {Vector2i(base_cell.x,base_cell.z):true}
	var tops: Dictionary = {}
	var cursor := 0
	while cursor < pending.size() and not is_cancelled():
		var support := pending[cursor]
		cursor += 1
		var radius: int = maxi(absi(support.x-base_cell.x),absi(support.z-base_cell.z))
		if radius >= 3 and get_voxel_material(support) == Blocks.BlockType.DIRT and fiber_cells.size() < 24:
			var separated := true
			for planted: Vector3i in fiber_cells:
				if maxi(absi(planted.x-support.x),absi(planted.z-support.z)) <= 1: separated = false
			if separated: fiber_cells.append(support)
		for direction: Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
			var xz := Vector2i(support.x+direction.x,support.z+direction.z)
			if seen.has(xz) or xz.x < 1 or xz.y < 1 or xz.x >= SIZE_X-1 or xz.y >= SIZE_Z-1 or maxi(absi(xz.x-base_cell.x),absi(xz.y-base_cell.z)) > 12: continue
			seen[xz] = true
			if not tops.has(xz): tops[xz] = _top_cell(xz.x,xz.y)
			var next: Vector3i = tops[xz]
			if next.y < 0 or absi(next.y-support.y) > 1 or _tree_supports.has(next) or get_voxel_material(next+Vector3i.UP) != Blocks.BlockType.AIR or get_voxel_material(next+Vector3i.UP*2) != Blocks.BlockType.AIR: continue
			pending.append(next)


func _plan_fuel_outcrops() -> void:
	fuel_cells.clear()
	if not fuel_enabled or not Integrity.contains(base_cell):return
	# Authored finite outcrops on accessible terrain. Separate deterministic
	# traversal consumes no terrain/tree RNG and never runs during Save/Load.
	var pending: Array[Vector3i] = [base_cell]
	var seen: Dictionary = {Vector2i(base_cell.x,base_cell.z):true}
	var tops: Dictionary = {}
	var cursor := 0
	while cursor < pending.size() and cursor < 1024 and not is_cancelled():
		var support := pending[cursor]
		cursor += 1
		var radius := maxi(absi(support.x-base_cell.x),absi(support.z-base_cell.z))
		if radius >= 3 and fuel_cells.size() < 24 and get_voxel_material(support) == Blocks.BlockType.DIRT \
				and not _tree_supports.has(support) and support not in fiber_cells:
			var separated := true
			for cell: Vector3i in fuel_cells:
				if maxi(absi(cell.x-support.x),absi(cell.z-support.z)) <= 1:separated = false
			if separated and get_voxel_material(support+Vector3i.UP) == Blocks.BlockType.AIR:
				var outcrop := support+Vector3i.UP
				voxels[Integrity.index_of(outcrop)] = Blocks.BlockType.FUEL_CRYSTAL
				fuel_cells.append(outcrop)
		for direction: Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
			var xz := Vector2i(support.x+direction.x,support.z+direction.z)
			if seen.has(xz) or xz.x < 1 or xz.y < 1 or xz.x >= SIZE_X-1 or xz.y >= SIZE_Z-1 or maxi(absi(xz.x-base_cell.x),absi(xz.y-base_cell.z)) > 12:continue
			seen[xz] = true
			if not tops.has(xz):tops[xz] = _top_cell(xz.x,xz.y)
			var next: Vector3i = tops[xz]
			if next.y < 0 or absi(next.y-support.y) > 1 or _tree_supports.has(next) or next in fiber_cells \
					or get_voxel_material(next+Vector3i.UP) != Blocks.BlockType.AIR or get_voxel_material(next+Vector3i.UP*2) != Blocks.BlockType.AIR:continue
			pending.append(next)

func _plan_orange_outcrops() -> void:
	orange_cells.clear()
	if not orange_enabled or not Integrity.contains(base_cell):return
	# Authored finite outcrops on accessible terrain. Separate deterministic
	# traversal consumes no terrain/tree RNG and never runs during Save/Load.
	var pending: Array[Vector3i] = [base_cell]
	var seen: Dictionary = {Vector2i(base_cell.x,base_cell.z):true}
	var tops: Dictionary = {}
	var cursor := 0
	while cursor < pending.size() and cursor < 4096 and not is_cancelled():
		var support := pending[cursor]
		cursor += 1
		var radius := maxi(absi(support.x-base_cell.x),absi(support.z-base_cell.z))
		if radius >= 3 and orange_cells.size() < 96 and get_voxel_material(support) == Blocks.BlockType.DIRT \
				and not _tree_supports.has(support) and support not in fiber_cells:
			var separated := true
			for cell: Vector3i in orange_cells:
				if maxi(absi(cell.x-support.x),absi(cell.z-support.z)) <= 1:separated = false
			if separated and get_voxel_material(support+Vector3i.UP) == Blocks.BlockType.AIR:
				var outcrop := support+Vector3i.UP
				voxels[Integrity.index_of(outcrop)] = Blocks.BlockType.ORANGE_CRYSTAL
				orange_cells.append(outcrop)
		for direction: Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
			var xz := Vector2i(support.x+direction.x,support.z+direction.z)
			if seen.has(xz) or xz.x < 1 or xz.y < 1 or xz.x >= SIZE_X-1 or xz.y >= SIZE_Z-1 or maxi(absi(xz.x-base_cell.x),absi(xz.y-base_cell.z)) > 20:continue
			seen[xz] = true
			if not tops.has(xz):tops[xz] = _top_cell(xz.x,xz.y)
			var next: Vector3i = tops[xz]
			if next.y < 0 or absi(next.y-support.y) > 1 or _tree_supports.has(next) or next in fiber_cells \
					or get_voxel_material(next+Vector3i.UP) != Blocks.BlockType.AIR or get_voxel_material(next+Vector3i.UP*2) != Blocks.BlockType.AIR:continue
			pending.append(next)
