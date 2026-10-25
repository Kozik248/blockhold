class_name EnemySpawner
extends Node
## Zagrożenie PoC: demonstratory co 15 s, sesja ustawia ModeRules.
## Pełne fale zastąpią ten timer w BH-003.

const EnemyScene := preload("res://scenes/enemy.tscn")
@export var spawn_cell := Vector3i(15, 0, 15)
@export_range(0.1, 300.0) var spawn_interval := 15.0
@export_range(1, 100) var max_enemies := 8
@export var spawning_enabled := false
var seconds_remaining := 15.0
var _world: Node3D
var _pathfinder: VoxelPathfinder
var _crystal: Node3D
var _enemies_root: Node3D


func serialize() -> Dictionary:
	return {
		"spawn_cell": spawn_cell, "spawn_interval": spawn_interval,
		"seconds_remaining": seconds_remaining,
		"spawning_enabled": spawning_enabled, "max_enemies": max_enemies,
	}


func deserialize(data: Dictionary) -> void:
	spawn_cell = data.get("spawn_cell", spawn_cell)
	spawn_interval = maxf(0.1, float(data.get("spawn_interval", spawn_interval)))
	seconds_remaining = clampf(float(data.get("seconds_remaining", spawn_interval)), 0.0, spawn_interval)
	spawning_enabled = bool(data.get("spawning_enabled", false))
	max_enemies = maxi(1, int(data.get("max_enemies", max_enemies)))


func configure(world: Node3D, pathfinder: VoxelPathfinder, crystal: Node3D, enemies_root: Node3D) -> void:
	_world = world
	_pathfinder = pathfinder
	_crystal = crystal
	_enemies_root = enemies_root
	process_physics_priority = 4
	seconds_remaining = spawn_interval


func reset_spawner(enabled: bool) -> void:
	clear_enemies()
	spawning_enabled = enabled
	seconds_remaining = spawn_interval


func clear_enemies() -> void:
	if not is_instance_valid(_enemies_root):
		return
	for enemy in _enemies_root.get_children():
		if enemy is EnemyAI:
			enemy.despawn()
			if not enemy.is_queued_for_deletion():
				enemy.queue_free()


func alive_count() -> int:
	var count := 0
	if is_instance_valid(_enemies_root):
		for enemy in _enemies_root.get_children():
			if enemy is EnemyAI and enemy.is_alive():
				count += 1
	return count


func spawn_enemy(for_wave: bool = false) -> EnemyAI:
	if is_instance_valid(_world) and not _world.game_session.allows_enemies():
		return null
	if is_instance_valid(_world) and _world.game_session.uses_waves() and not for_wave:
		return null
	if not is_instance_valid(_world) or not is_instance_valid(_pathfinder) \
			or not is_instance_valid(_crystal) or not _crystal.is_alive() \
			or not is_instance_valid(_enemies_root) or alive_count() >= max_enemies:
		return null
	# Zniszczony lub zabudowany spawn nie daje teleportu na drugą stronę muru.
	if not _pathfinder.is_walkable(spawn_cell):
		return null
	var enemy := EnemyScene.instantiate() as EnemyAI
	_enemies_root.add_child(enemy)
	if not enemy.configure(_pathfinder, _world, _crystal, spawn_cell):
		enemy.queue_free()
		return null
	return enemy


func _physics_process(delta: float) -> void:
	if is_instance_valid(_world) and not _world.game_session.allows_enemies():
		spawning_enabled = false
		return
	if is_instance_valid(_world) and _world.game_session.uses_waves():
		return # WaveDirector jest jedynym właścicielem odliczania/spawnów sesji.
	if not spawning_enabled or not is_instance_valid(_crystal) or not _crystal.is_alive():
		return
	seconds_remaining -= delta
	if seconds_remaining <= 0.0:
		seconds_remaining = spawn_interval
		spawn_enemy()
