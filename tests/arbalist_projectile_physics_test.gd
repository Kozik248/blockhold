extends "res://tests/archer_projectile_physics_test.gd"
## Same full physical ownership/save/contact scenarios as Archer; different actual role and paid resources.
func _initialize()->void:
 _fixture=preload("res://tests/arbalist_fixture.gd")
 _ranged_role=WorkerAI.Role.ARBALIST;_weapon_surfaces=4;_paid_materials=[37,33,38];_class_label="Arbalist";_png_name="arbalist-projectile.png"
 super._initialize()
