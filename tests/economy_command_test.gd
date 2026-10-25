extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Command = preload("res://scripts/system/game_command.gd")
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)

func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_task_manager()
	var cell := Vector3i(8, 1, 8)
	var command := world.make_world_command(Command.Kind.BLUEPRINT, cell, {"block": int(C.BlockType.STONE), "rotation": 0})
	var blueprint_count := world.blueprint_states.size()
	command.sender = Faction.Id.HOSTILE
	_check(world.execute_game_command(command).reason == "sender" and world.blueprint_states.size() == blueprint_count,
		"foreign sender cannot place an economic order")
	command.sender = Faction.Id.PLAYER
	_check(world.execute_game_command(command).accepted == 1 and world.has_blueprint(cell), "blueprint command places the existing paid construction plan")
	var task_count := manager.tasks.size()
	_check(world.execute_game_command(command).reason == "duplicate" and manager.tasks.size() == task_count, "retry never adds a second building task")
	_check(world.commit_build(cell, C.BlockType.STONE), "existing construction commit keeps its recipe")
	var stale := world.make_world_command(Command.Kind.DECONSTRUCT, cell)
	world._register_block(cell, C.BlockType.STONE, 0, C.BlockType.STONE)
	_check(world.execute_game_command(stale).reason == "target", "replacement building invalidates old demolition command")
	command = world.make_world_command(Command.Kind.DECONSTRUCT, cell)
	_check(world.execute_game_command(command).accepted == 1, "demolition delegates to the existing salvage task")
	task_count = manager.tasks.size()
	_check(world.execute_game_command(command).reason == "duplicate" and manager.tasks.size() == task_count, "demolition retry never duplicates work or refunds")
	var natural := Vector3i(10, 0, 10)
	command = world.make_world_command(Command.Kind.DECONSTRUCT, natural)
	_check(world.execute_game_command(command).reason == "target", "terrain cannot be demolished through the command boundary")
	command = world.make_world_command(Command.Kind.MINE, natural)
	_check(world.execute_game_command(command).accepted == 1 and world.get_voxel_material(natural) != C.BlockType.AIR,
		"mine command creates a flag without directly deleting terrain")
	var flags := world.get_task_markers().size()
	_check(world.execute_game_command(command).reason == "duplicate" and world.get_task_markers().size() == flags, "mine retry cannot create another flag")
	command = world.make_world_command(Command.Kind.QUARRY, Vector3i(4, 0, 10), {"size": Vector3i(3, 1, 3), "preserve_stairs": true})
	var result := world.execute_game_command(command)
	_check(result.accepted == 1 and world.resolve_entity(result.entity_id) is TaskMarker3D, "quarry command returns a stable flag identity")
	var line: Array[Vector3i] = [Vector3i(11, 1, 4), Vector3i(12, 1, 4), Vector3i(12, 0, 4)]
	command = world.make_world_command(Command.Kind.BUILD_LINE, Vector3i.ZERO, {"cells": line, "block": int(C.BlockType.STONE), "rotation": 0})
	line.clear()
	_check(world.execute_game_command(command).accepted == 2, "line payload is copied and skips the occupied candidate")
	command = world.make_world_command(Command.Kind.BLUEPRINT, Vector3i(13, 1, 4), {"block": 255, "rotation": 0})
	_check(world.execute_game_command(command).accepted == 0 and not world.has_blueprint(Vector3i(13, 1, 4)), "unknown block never creates a project")
	command = world.make_world_command(Command.Kind.CRAFT, Vector3i(6, 1, 8))
	_check(world.execute_game_command(command).reason == "target", "craft rejects an unfinished or absent station")
	var station := Vector3i(6, 1, 8)
	world._register_block(station, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	command = world.make_world_command(Command.Kind.CRAFT, station)
	_check(world.execute_game_command(command).accepted == 1, "craft command activates the existing station recipe")
	command = world.make_world_command(Command.Kind.SUMMON)
	_check(world.execute_game_command(command).accepted == 1, "summon command queues the existing paid ritual")
	task_count = manager.tasks.size()
	_check(world.execute_game_command(command).reason == "duplicate" and manager.tasks.size() == task_count, "summon retry never duplicates the ritual")
	command = world.make_world_command(Command.Kind.BUILD_LINE, Vector3i.ZERO, {"cells": [world], "block": 1, "rotation": 0})
	_check(world.execute_game_command(command).reason == "format", "object handles cannot enter an economic payload")
	command = world.make_game_command(Command.Kind.MOVE, [world.get_entity_id(world.get_workers()[0])], Vector3i(7, 0, 3))
	command.version = 1
	command.erase("payload")
	_check(world.execute_game_command(command).accepted == 1, "version 1 RTS envelope remains compatible")
	scene.free()
	print("%s: economy commands (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
