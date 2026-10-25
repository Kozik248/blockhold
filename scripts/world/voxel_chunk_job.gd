extends RefCounted
## Zadanie posiada migawkę danych. Nie przechowuje referencji do świata/sceny.
const Mesher = preload("res://scripts/world/voxel_chunk_mesher.gd")
var data := PackedByteArray()
var rotations: Dictionary = {}
var special_arrays: Dictionary = {}
var region_from := Vector3i.ZERO
var region_to := StructuralIntegrityManager.DIMENSIONS
var render_only := false
var result: Dictionary = {}
var elapsed_usec := 0
var _mutex := Mutex.new()


func run() -> void:
	var started := Time.get_ticks_usec()
	var generated: Dictionary
	if render_only:
		generated = {"surfaces": Mesher.build_arrays(data, rotations, special_arrays,
			false, region_from, region_to), "faces": PackedVector3Array()}
	else:
		generated = Mesher.build(data, rotations, special_arrays, region_from, region_to)
	_mutex.lock()
	result = generated
	elapsed_usec = Time.get_ticks_usec() - started
	_mutex.unlock()


func take_result() -> Dictionary:
	_mutex.lock()
	var generated := result
	result = {}
	_mutex.unlock()
	return generated
