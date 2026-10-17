extends "res://tests/station_recipe_physics_test.gd"
const RackFixture = preload("res://tests/rack_fixture.gd")
func _run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var worker := world.get_workers()[0] as WorkerAI
 worker.set_physics_process(false)
 var rack := world.get_weapon_rack()
 rack.set_active(true)
 _check(not rack.request_equip(worker) and worker._feedback.equipment_effects_started == 0,"unpaid request cannot play a misleading equip cue")
 _check(RackFixture.supply(world,rack),"fixture supplies one conserved physical sword")
 var original_id := rack.get_equipment_resource_id()
 worker.health = 73
 worker.autonomy_enabled = true
 worker.move_speed = 8.0
 worker.set_physics_process(true)
 _check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"ordinary owned rearm command begins native movement")
 _check(worker.role == WorkerAI.Role.CIVILIAN and worker._feedback.equipment_effects_started == 0,"reservation and approach are silent visually before payment")
 _check(await _until(func(): return worker.role == WorkerAI.Role.KNIGHT,12.0),"native Jolt reaches the rack and completes the paid promotion")
 worker.set_physics_process(false)
 var feedback: UnitVisualFeedback = worker._feedback
 var rig: Node3D = worker.get_node("MeshInstance3D/HumanoidRig")
 _check(worker.health == 73 and worker.equipment_resource_id == original_id and rack.charges == 0 and feedback.equipment_effects_started == 1,"one real equip cue follows exactly one original item, without healing")
 _check(feedback._equip_tween != null,"paid promotion starts the short authored visual tween")
 _check(not rack.request_equip(worker) and feedback.equipment_effects_started == 1,"failed repeat request does not restart or duplicate the cue")
 var logical := worker.serialize()
 var collider: Transform3D = worker.get_node("CollisionShape3D").transform
 feedback._set_equip_amount(1.0)
 _check(rig.skeleton.get_bone_pose_rotation(3).get_euler().x < -1.1 and not worker.get_node("Sword").transform.basis.is_equal_approx(Basis.IDENTITY),"equip pose raises the actual hand and its attached public sword mesh")
 _check(worker.serialize() == logical and worker.get_node("CollisionShape3D").transform == collider,"cosmetic equip progress cannot delay ownership, move physics or alter logical state")
 paused = true
 var amount: float = feedback._equip_amount
 for frame in range(5): await process_frame
 _check(is_equal_approx(feedback._equip_amount,amount),"pause freezes the equip cue")
 feedback.set_combat(worker.global_position+Vector3.RIGHT,0.5)
 feedback.update_motion(false,0.0)
 _check(rig.skeleton.get_bone_pose_rotation(3).get_euler().x > 0.0,"validated combat presentation overrides equipping rather than delaying the actual fight")
 feedback.begin_tick()
 feedback.update_motion(false,0.0)
 _check(rig.skeleton.get_bone_pose_rotation(3).get_euler().x < -1.1,"cleared combat overlay exposes the still-paused equip pose")
 paused = false
 var snap := world.serialize()
 var worker_id := world.get_entity_id(worker)
 _check(world.deserialize(snap) == OK,"snapshot while the visual cue is active restores exact paid equipment")
 worker = world.resolve_entity(worker_id)
 worker.set_physics_process(false)
 feedback = worker._feedback
 _check(worker.equipment_resource_id == original_id and worker.health == 73 and feedback._equip_tween == null and feedback.equipment_effects_started == 0 and not snap.workers[0].has("equip_animation"),"Load keeps class/inventory while deriving rest visuals without replaying the cue")
 # Exercise the visual reset contract; this utility cannot create gameplay equipment.
 feedback.play_equipping()
 feedback._set_equip_amount(1.0)
 worker.abort_task("interrupt presentation")
 _check(feedback._equip_tween == null and feedback._equip_amount == 0.0 and worker.equipment_resource_id == original_id,"abort cancels transient equipping without refunding or duplicating the held original item")
 feedback.play_equipping()
 _check(await _until(func(): return feedback._equip_tween == null,3.0),"authored cue naturally ends without an animation-state save")
 _check(is_zero_approx(feedback._equip_amount),"finished cue returns to the ordinary knight pose")
 if DisplayServer.get_name() != "headless":
  root.size = Vector2i(1280,800)
  scene.get_node("MainHUD").hide()
  scene.get_node("HUD").hide()
  worker.set_selected(true)
  feedback._set_equip_amount(1.0)
  scene.get_node("CameraBase").set_view(worker.global_position+Vector3.UP*0.9,20,-25,5,true)
  await process_frame
  await process_frame
  await RenderingServer.frame_post_draw
  _check(root.get_texture().get_image().save_png("res://output/equipping-animation.png") == OK,"GPU captures the actual paid knight's raised equipment pose")
  feedback.reset_pose()
 scene.free()
 await process_frame
 print("%s: equipping animation (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
