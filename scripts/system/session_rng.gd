extends RefCounted
## Main-thread session streams; map jobs receive an explicit resolved seed.
const MAX_SEED := 2147483647
var seed_value: int
var _maps := RandomNumberGenerator.new()
var _simulation := RandomNumberGenerator.new()

func _init(requested_seed: int = 0) -> void:
	seed_value = requested_seed if requested_seed != 0 else \
		int(Crypto.new().generate_random_bytes(4).decode_u32(0) % MAX_SEED) + 1
	_maps.seed = seed_value ^ 0x4d4150
	_simulation.seed = seed_value ^ 0x53494d

func choose_map_seed(requested_seed: int) -> int:
	return requested_seed if requested_seed != 0 else _maps.randi_range(1, MAX_SEED)

func simulation_int(minimum: int, maximum: int) -> int:
	return _simulation.randi_range(minimum, maximum)

func serialize() -> Dictionary:
	return {"version": 1, "seed": seed_value, "maps_state": _maps.state,
		"simulation_state": _simulation.state}

func restore(data: Dictionary) -> void:
	seed_value = data.seed
	_maps.seed = seed_value ^ 0x4d4150
	_simulation.seed = seed_value ^ 0x53494d
	_maps.state = data.maps_state
	_simulation.state = data.simulation_state

static func valid(data: Variant) -> bool:
	return data is Dictionary and data.size() == 4 and data.get("version") is int \
		and data.version == 1 and data.get("seed") is int \
		and data.get("maps_state") is int and data.get("simulation_state") is int
