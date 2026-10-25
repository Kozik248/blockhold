class_name AIPollingSchedule
extends RefCounted
## Wspólna sekwencja dla cywilów, rycerzy i przeciwników. Kolejne jednostki
## otrzymują inne fazy; warunek bez fazy zsynchronizowałby cały tłum.
## Nie używamy Timerów węzłowych ani AStar3D na dodatkowym wątku.

static var _next_slot := 0


static func claim_slot() -> int:
	var slot := _next_slot
	_next_slot += 1
	return slot


static func is_due(slot: int, interval: int, physics_frame: int) -> bool:
	var period := maxi(1, interval)
	return physics_frame % period == slot % period


static func should_poll(actor: Node, slot: int, interval: int) -> bool:
	# Przy ręcznym krokowaniu zatrzymanego agenta Engine frame nie postępuje.
	# Cooldowny z delta nadal obowiązują, a test/symulator może wykonać krok.
	return not actor.is_physics_processing() \
		or is_due(slot, interval, Engine.get_physics_frames())
