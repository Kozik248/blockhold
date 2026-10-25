extends SceneTree
## Isolated CPU benchmark. Reports wall latency and time spent doing main-thread
## work, never an inferred FPS. The baseline performs the same greedy algorithm
## synchronously, creates ArrayMesh and calls create_trimesh_shape, as before.
## The asynchronous path snapshots once, dispatches four chunks and applies at
## most one completed chunk per process frame with precomputed collision faces.

const Mesher = preload("res://scripts/world/voxel_chunk_mesher.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Blocks = preload("res://scripts/economy/block_catalog.gd")
const SAMPLES := 7
const STARTS := [Vector3i(16, 16, 16), Vector3i(32, 16, 16),
	Vector3i(16, 16, 32), Vector3i(32, 16, 32)]
var _failures := 0
var _sync_samples: Array[float] = []
var _enqueue_samples: Array[float] = []
var _worker_samples: Array[float] = []
var _upload_samples: Array[float] = []
var _upload_total_samples: Array[float] = []
var _latency_samples: Array[float] = []
var _triangles := 0
var _collision_triangles := 0
var _definitions: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _fixture() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	# Terrain tops cut through all four 16-cube chunks. Local cavities and
	# material transitions give a useful collider workload instead of six quads.
	var random := RandomNumberGenerator.new()
	random.seed = 76123
	for z in range(12, 52):
		for x in range(12, 52):
			var top := 25 + roundi(sin(float(x) * 0.39) * 3.0 + cos(float(z) * 0.29) * 3.0)
			for y in range(8, top + 1):
				var cell := Vector3i(x, y, z)
				var value: Blocks.BlockType = Blocks.BlockType.DIRT if y >= top - 1 else Blocks.BlockType.STONE
				if value == Blocks.BlockType.STONE and random.randf() < 0.10:
					value = Blocks.BlockType.ORE
				if y < top - 2 and random.randf() < 0.025:
					value = Blocks.BlockType.AIR
				data[Integrity.index_of(cell)] = value
	return data


func _mesh(surfaces: Array[Dictionary]) -> ArrayMesh:
	if surfaces.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for surface: Dictionary in surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.arrays)
		var material: Material = Blocks.mesh_material(int(surface.get("block_id", Blocks.BlockType.AIR)) as Blocks.BlockType, int(surface.get("material_index", -1)))
		mesh.surface_set_material(mesh.get_surface_count() - 1,
			material if material != null else Blocks.terrain_material(surface.material))
	return mesh


func _synchronous(data: PackedByteArray) -> Dictionary:
	var start := Time.get_ticks_usec()
	var triangles := 0
	var collision_faces: Array[PackedVector3Array] = []
	for region: Vector3i in STARTS:
		var surfaces := Mesher.build_arrays(data, {}, _definitions, false, region, region + Vector3i(16, 16, 16))
		var mesh := _mesh(surfaces)
		var shape := mesh.create_trimesh_shape() if mesh != null else null
		if shape != null:
			triangles += shape.get_faces().size() / 3
			collision_faces.append(shape.get_faces())
	return {"main_ms": float(Time.get_ticks_usec() - start) / 1000.0, "triangles": triangles,
		"faces": collision_faces}


func _async(data: PackedByteArray) -> Dictionary:
	var start := Time.get_ticks_usec()
	# One immutable 1,048,576-byte snapshot shared by four read-only tasks.
	var snapshot := data.duplicate()
	var jobs: Array[Dictionary] = []
	for region: Vector3i in STARTS:
		var output := {"result": {}, "worker_ms": 0.0}
		var task := WorkerThreadPool.add_task(func() -> void:
			var worker_start := Time.get_ticks_usec()
			output.result = Mesher.build(snapshot, {}, _definitions, region, region + Vector3i(16, 16, 16))
			output.worker_ms = float(Time.get_ticks_usec() - worker_start) / 1000.0,
			false, "chunk timing")
		jobs.append({"task": task, "output": output})
	var enqueue_ms := float(Time.get_ticks_usec() - start) / 1000.0
	var uploads: Array[float] = []
	var workers: Array[float] = []
	var triangles := 0
	var collision_faces: Array[PackedVector3Array] = []
	while not jobs.is_empty():
		var applied := false
		for i in range(jobs.size() - 1, -1, -1):
			var job: Dictionary = jobs[i]
			if not WorkerThreadPool.is_task_completed(job.task):
				continue
			WorkerThreadPool.wait_for_task_completion(job.task)
			var result: Dictionary = job.output.result
			workers.append(job.output.worker_ms)
			var upload_start := Time.get_ticks_usec()
			var mesh := _mesh(result.surfaces)
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(result.faces)
			# Keep resources alive through the timed upload, then let this chunk go.
			uploads.append(float(Time.get_ticks_usec() - upload_start) / 1000.0)
			triangles += result.faces.size() / 3
			collision_faces.append(result.faces)
			if mesh == null:
				_failures += 1
			jobs.remove_at(i)
			applied = true
			break
		# Mirrors the intended bounded main-thread apply, without claiming FPS.
		if not jobs.is_empty() or not applied:
			await process_frame
	var total_upload := 0.0
	for duration in uploads:
		total_upload += duration
	return {"enqueue_ms": enqueue_ms, "uploads": uploads, "workers": workers,
		"total_upload": total_upload, "latency_ms": float(Time.get_ticks_usec() - start) / 1000.0,
		"triangles": triangles, "faces": collision_faces}


func _area(chunks: Array[PackedVector3Array]) -> float:
	var area := 0.0
	for faces: PackedVector3Array in chunks:
		for index in range(0, faces.size(), 3):
			area += (faces[index + 1] - faces[index]).cross(faces[index + 2] - faces[index]).length() * 0.5
	return area


func _coverage(chunks: Array[PackedVector3Array]) -> Dictionary:
	# Material-independent greedy collision may have fewer triangles. Compare
	# actual oriented unit-face coverage instead of triangle-count equality.
	var covered: Dictionary = {}
	for faces: PackedVector3Array in chunks:
		for index in range(0, faces.size(), 3):
			var a := faces[index]
			var first := faces[index + 1] - a
			var second := faces[index + 2] - a
			var normal := -first.cross(second).normalized()
			var axis := 0 if absf(normal.x) > 0.5 else (1 if absf(normal.y) > 0.5 else 2)
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var low := a.min(faces[index + 1]).min(faces[index + 2])
			var high := a.max(faces[index + 1]).max(faces[index + 2])
			var ff := first.dot(first)
			var fs := first.dot(second)
			var ss := second.dot(second)
			var inverse := 1.0 / (ff * ss - fs * fs)
			for j in range(floori(low[v]), ceili(high[v])):
				for i in range(floori(low[u]), ceili(high[u])):
					var point := Vector3.ZERO
					point[axis] = a[axis]
					point[u] = i + 0.5
					point[v] = j + 0.5
					var offset := point - a
					var alpha := (ss * offset.dot(first) - fs * offset.dot(second)) * inverse
					var beta := (ff * offset.dot(second) - fs * offset.dot(first)) * inverse
					if alpha >= -0.000001 and beta >= -0.000001 and alpha + beta <= 1.000001:
						covered["%d:%d:%d:%d:%d" % [axis, roundi(normal[axis]), roundi(a[axis]), i, j]] = true
	return covered


func _report(label: String, values: Array[float]) -> void:
	var ordered := values.duplicate()
	ordered.sort()
	print("CHUNK_BENCH: %s median=%.3fms max=%.3fms n=%d" % [label,
		ordered[ordered.size() / 2], ordered.back(), ordered.size()])


func _profile_procedural_collision() -> void:
	# Run the actual island generator as a data producer, without adding it to
	# a SceneTree (no runtime units, renderer, meshes or physical bodies).
	var generator: Node3D = load("res://scripts/world/voxel_world_manager.gd").new()
	generator.generate_island(93177)
	var data: PackedByteArray = generator.voxels.duplicate()
	generator.free()
	var before: Array[PackedVector3Array] = []
	var after: Array[PackedVector3Array] = []
	var old_triangles := 0
	var new_triangles := 0
	for y in range(0, Integrity.SIZE_Y, 16):
		for z in range(0, Integrity.SIZE_Z, 16):
			for x in range(0, Integrity.SIZE_X, 16):
				var origin := Vector3i(x, y, z)
				var result := Mesher.build(data, {}, _definitions, origin, (origin + Vector3i(16, 16, 16)).min(Integrity.DIMENSIONS))
				var original := Mesher._collision_faces(result.surfaces)
				before.append(original)
				after.append(result.faces)
				old_triangles += original.size() / 3
				new_triangles += result.faces.size() / 3
	var equivalent := is_equal_approx(_area(before), _area(after)) and _coverage(before) == _coverage(after)
	if not equivalent or new_triangles >= old_triangles:
		_failures += 1
	print("COLLISION_GEOMETRY: procedural island seed=93177 render-derived=%d material-independent=%d triangles area=%.1f oriented_coverage_equal=%s (counts, not FPS or BVH timing)" %
		[old_triangles, new_triangles, _area(after), equivalent])


func _run() -> void:
	_definitions = Blocks.snapshot_mesher_definitions()
	var data := _fixture()
	# Warm caches, materials and both execution paths before measurement.
	_synchronous(data)
	await _async(data)
	for _sample in range(SAMPLES):
		var sync := _synchronous(data)
		var asynchronous: Dictionary = await _async(data)
		_triangles = sync.triangles
		_collision_triangles = asynchronous.triangles
		# Validation stays outside the measured CPU upload/worker intervals.
		if not is_equal_approx(_area(sync.faces), _area(asynchronous.faces)) \
				or _coverage(sync.faces) != _coverage(asynchronous.faces) \
				or asynchronous.triangles > sync.triangles:
			_failures += 1
		_sync_samples.append(sync.main_ms)
		_enqueue_samples.append(asynchronous.enqueue_ms)
		_worker_samples.append_array(asynchronous.workers)
		_upload_samples.append_array(asynchronous.uploads)
		_upload_total_samples.append(asynchronous.total_upload)
		_latency_samples.append(asynchronous.latency_ms)
	print("CHUNK_BENCH: four surface chunks, %d baseline render-derived triangles -> %d material-independent collision triangles, %d-byte shared snapshot, CPU timing" % [_triangles, _collision_triangles, data.size()])
	_report("baseline synchronous 4 chunks main", _sync_samples)
	_report("async snapshot + 4 enqueue main", _enqueue_samples)
	_report("async worker computation / chunk", _worker_samples)
	_report("async main upload / chunk", _upload_samples)
	_report("async total main upload / 4 chunks", _upload_total_samples)
	_report("async complete wall latency / 4 chunks", _latency_samples)
	_profile_procedural_collision()
	if _failures == 0:
		print("PASS: chunk performance benchmark (%d equivalent oriented collision coverage checks)." % (SAMPLES + 1))
	else:
		printerr("FAIL: chunk performance benchmark (%d failures)." % _failures)
	quit(0 if _failures == 0 else 1)
