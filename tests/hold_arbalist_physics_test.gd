extends "res://tests/hold_ranged_physics_test.gd"
func _initialize()->void:
 _fixture=preload("res://tests/arbalist_fixture.gd");_ranged_role=WorkerAI.Role.ARBALIST;_paid_materials=[37,33,38]
 super._initialize()
