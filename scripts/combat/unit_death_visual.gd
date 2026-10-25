extends Node3D
## Disposable visual copy: no actor, collider, task, resource identity or AI.
const Rig = preload("res://scripts/system/humanoid_visual_rig.gd")
var animation: Tween
func configure(unit: Node3D) -> void:
 name = "UnitDeathVisual"
 process_mode = Node.PROCESS_MODE_PAUSABLE
 for part_name: String in ["MeshInstance3D","Sword","Shield","WornHead","WornBody","WornBack","WornAccessory1","WornAccessory2","WornAmmunition"]:
  var source := unit.get_node_or_null(part_name) as MeshInstance3D
  if source == null or not source.visible or source.mesh == null: continue
  var part := MeshInstance3D.new()
  part.name = part_name
  part.mesh = source.mesh
  part.material_override = source.material_override
  part.transform = source.transform
  add_child(part)
  var original: Node3D = source.get_node_or_null("HumanoidRig")
  if original != null:
   var rig := Rig.new()
   rig.configure(part,original.style == "hostile")
   rig.set_knight(original.style == "knight")
   for bone in range(rig.skeleton.get_bone_count()):
    rig.skeleton.set_bone_pose_rotation(bone,original.skeleton.get_bone_pose_rotation(bone))
 animation = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
 animation.tween_property(self,"rotation:x",PI*0.5,0.28).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
 animation.tween_interval(0.15)
 animation.tween_property(self,"scale",Vector3.ONE*0.001,0.25)
 animation.tween_callback(queue_free)
