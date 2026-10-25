extends "res://tests/halberdier_production_physics_test.gd"
var checked_rack_root := false
func queue_kit(_scene:Node3D) -> void:
 check(world.serialize().task_intents.is_empty(),"rack demand alone drives automatic gear production")
func partial_heat() -> Dictionary:
 var task := super.partial_heat()
 if not task.is_empty() and not checked_rack_root:
  checked_rack_root = true
  check(task.get("heat_dependency",{}).get("kind",-1) == 3,"automatic heat pins stable rack owner rather than transient task")
 return task
