extends "res://tests/station_recipe_physics_test.gd"
const Indicator = preload("res://scripts/ui/unit_health_indicator.gd")
func _run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var worker := world.get_workers()[0] as WorkerAI
 worker.set_physics_process(false)
 var bar: MeshInstance3D = worker.get_node("HealthIndicator")
 _check(not bar.visible and bar._current == worker.health and bar._maximum == worker.max_health,"healthy unselected actor has an initialized but hidden indicator")
 var logical := worker.serialize()
 var collision: Transform3D = worker.get_node("CollisionShape3D").transform
 var uploads: int = bar.texture_changes
 for repeat in range(120): worker._feedback.update_health(worker.health,worker.max_health)
 _check(bar.texture_changes == uploads,"unchanged health does not allocate or upload an image every tick")
 worker.set_selected(true)
 _check(bar.visible and bar.material_override.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED and not bar.material_override.no_depth_test,"selected health is visible, faces the camera and respects world occlusion")
 _check(worker.serialize() == logical and worker.get_node("CollisionShape3D").transform == collision,"selection indicator cannot alter actor state, inventory or capsule")
 var bar_rest := bar.transform
 worker._feedback.update_motion(true,0.12)
 _check(bar.transform == bar_rest,"body bob and bone poses leave the world-space HP marker at its own stable anchor")
 worker._feedback.reset_pose()
 var peer := Fixture.extra_worker(world,Vector3i(6,0,4))
 peer.set_physics_process(false)
 var other: MeshInstance3D = peer.get_node("HealthIndicator")
 _check(other.texture == bar.texture and other.mesh == bar.mesh and other.material_override == bar.material_override,"equal health bars share immutable geometry, texture and material")
 bar.display_seconds = 0.15
 worker.take_damage(25)
 _check(worker.health == 75 and bar._current == 75 and bar._maximum == 100 and bar.texture_changes == uploads+1,"real committed damage updates actual HP exactly once")
 _check(other._current == peer.health and not other.visible and other.texture != bar.texture,"immutable shared textures isolate neighbors after a health change")
 _check(bar._image.get_pixel(2,3).g > 0.5 and bar._image.get_pixel(61,3).g < 0.1,"filled HP fraction leaves an unfilled end of the bar")
 worker.set_selected(false)
 _check(bar.visible,"recent hit stays readable after deselection")
 paused = true
 for frame in range(5): await process_frame
 _check(bar.visible and bar._recent,"pause freezes the short damage-visibility timer")
 paused = false
 _check(await _until(func(): return not bar.visible,3.0),"unselected recent-damage indicator expires without changing health")
 _check(worker.health == 75,"cosmetic expiration cannot heal or damage")
 worker.set_selected(true)
 _check(bar.visible,"selected damaged unit remains readable without another hit")
 worker.max_health = 125
 worker.health_changed.emit(worker.health,worker.max_health)
 _check(bar._current == worker.health and bar._maximum == 125,"existing health_changed signal also refreshes a changed health maximum without a false hit")
 worker.max_health = 100
 worker.health_changed.emit(worker.health,worker.max_health)
 var snap := world.serialize()
 var worker_id := world.get_entity_id(worker)
 var old_bar: WeakRef = weakref(bar)
 _check(world.deserialize(snap) == OK,"ordinary save restores damaged units without an indicator payload")
 worker = world.resolve_entity(worker_id)
 worker.set_physics_process(false)
 bar = worker.get_node("HealthIndicator")
 await process_frame
 _check(old_bar.get_ref() == null and bar._current == 75 and not bar.visible and not snap.workers[0].has("health_indicator"),"Load frees old feedback, rebuilds exact HP and clears transient visibility")
 worker.set_selected(true)
 world.get_enemy_spawner().spawn_cell = Vector3i(5,0,3)
 var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
 enemy.set_physics_process(false)
 var enemy_bar: MeshInstance3D = enemy.get_node("HealthIndicator")
 enemy.take_damage(20)
 _check(enemy_bar.visible and enemy_bar._current == 60 and enemy_bar._image.get_pixel(2,3).r > 0.8,"actual hostile damage reveals its own distinct red health bar")
 _check(bar.find_children("*","CollisionObject3D",true,false).is_empty() and not bar.is_in_group("voxel_workers"),"indicator adds no collider or logical actor")
 if DisplayServer.get_name() != "headless":
  root.size = Vector2i(1280,800)
  scene.get_node("MainHUD").hide()
  scene.get_node("HUD").hide()
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(4,1,3)),20,-25,7,true)
  await process_frame
  await process_frame
  await RenderingServer.frame_post_draw
  _check(root.get_texture().get_image().save_png("res://output/unit-health-indicators.png") == OK,"GPU captures selected and recently damaged actors at real world positions")
 # Dense mixed health values must not create a per-unit unbounded GPU texture pool.
 for hostile in [false,true]:
  var sample := Indicator.new()
  scene.add_child(sample)
  sample.configure(hostile)
  for hp in range(1001): sample.update_health(hp,1000)
  sample.free()
 _check(Indicator.cached_texture_count() <= Indicator.MAX_CACHED_TEXTURES and Indicator.cached_texture_bytes() <= 122*64*8*4,"thousands of HP values stay within the finite shared texture/material cache")
 enemy.take_damage(10000)
 _check(not enemy_bar.visible,"lethal damage hides the indicator immediately before logical removal")
 worker.take_damage(10000)
 _check(not bar.visible and not worker.is_alive(),"dead worker never leaves a floating selected HP bar")
 scene.free()
 await process_frame
 print("%s: unit health indicators (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
