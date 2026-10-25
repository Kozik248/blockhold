extends "res://tests/station_recipe_physics_test.gd"
const Audio = preload("res://scripts/system/audio_manager.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
var events: Array[Dictionary] = []
func _run() -> void:
 var audio: Node = root.get_node("AudioManager")
 audio.sound_played.connect(func(kind: String,point: Vector3,_voice: int,_pitch: float): events.append({"kind":kind,"point":point}))
 var hit: AudioStreamWAV = audio._streams[Audio.UNIT_HIT]
 var equip: AudioStreamWAV = audio._streams[Audio.EQUIP_ARMOR]
 _check(hit != null and equip != null and hit.data != equip.data and not hit.stereo and not equip.stereo,"new impact and equipment categories have distinct finite mono samples")
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var worker := world.get_workers()[0] as WorkerAI
 worker.set_physics_process(false)
 var rack := world.get_weapon_rack()
 rack.set_active(true)
 audio.stop_all()
 events.clear()
 _check(not rack.request_equip(worker) and events.is_empty(),"unpaid/failed equip requests produce no misleading equipment sound")
 _check(RackFixture.supply(world,rack),"fixture delivers an original sword")
 worker.reset_to(rack.get_access_cell(worker.current_cell))
 worker.autonomy_enabled = true
 audio.stop_all()
 events.clear()
 _check(rack.request_equip(worker) and events.is_empty(),"accepted reservation alone is silent before the physical equip commit")
 _check(rack.equip(worker) and events.size() == 1 and events[0].kind == Audio.EQUIP_ARMOR,"completed paid equip emits exactly one equipment sound")
 audio.stop_all()
 events.clear()
 worker.command_return_work()
 _check(events.size() == 1 and events[0].kind == Audio.EQUIP_ARMOR,"returning the original equipment emits one corresponding change sound")
 audio.stop_all()
 events.clear()
 worker.command_return_work()
 _check(events.is_empty(),"repeat return by a civilian emits no phantom equipment sound")
 audio.stop_all()
 worker.take_damage(0)
 _check(events.is_empty(),"zero damage remains silent")
 var before := worker.health
 worker.take_damage(7)
 _check(worker.health == before-7 and events.size() == 1 and events[0].kind == Audio.UNIT_HIT and events[0].point.is_equal_approx(worker.global_position+Vector3.UP*0.9),"committed unit damage emits one spatial impact at the actual actor")
 audio.stop_all()
 events.clear()
 world.get_enemy_spawner().spawn_cell = Vector3i(6,0,3)
 var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
 enemy.set_physics_process(false)
 enemy.take_damage(0)
 _check(events.is_empty(),"rejected enemy hit remains silent")
 enemy.take_damage(9)
 _check(enemy.health == enemy.max_health-9 and events.size() == 1 and events[0].kind == Audio.UNIT_HIT,"enemy damage uses the same committed-impact category")
 audio.stop_all()
 events.clear()
 world.audio_feedback_enabled = false
 worker.take_damage(1)
 _check(events.is_empty() and worker.health == before-8,"world feedback setting suppresses sound without changing damage")
 world.audio_feedback_enabled = true
 paused = true
 _check(not world.play_world_sound(Audio.UNIT_HIT,worker.global_position) and events.is_empty(),"paused audio rejects new world impacts")
 paused = false
 audio.stop_all()
 events.clear()
 var children := audio.get_child_count()
 for i in range(20): worker.take_damage(1)
 _check(events.size() == Audio.BURST_LIMIT and audio.get_child_count() == children and worker.health == before-28,"battle burst uses fixed shared voice/limiter budget while every actual hit still applies")
 audio.stop_all()
 events.clear()
 var saved := world.serialize()
 _check(world.deserialize(saved) == OK and events.is_empty(),"Load reconstructs classes and damaged actors without replaying equipment or impact sounds")
 scene.free()
 await process_frame
 print("%s: combat audio (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
