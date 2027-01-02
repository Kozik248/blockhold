extends SceneTree
## Controlled paid-equipment checkpoint; no natural-economy claim.
const F=preload("res://tests/task_marker_fixture.gd")
const RF=preload("res://tests/rack_fixture.gd")
class PhysicsRestore:
 extends Node
 var action:Callable
 func _physics_process(_delta:float)->void:
  set_physics_process(false)
  action.call()
var checks:=0
var failures:=0
var completed:=false
var world:VoxelWorldManager
var saved:Dictionary
var paid_id:int
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func restore_in_physics()->void:
 check(Engine.is_in_physics_frame() and paused,"real paused-load callback runs inside native physics frame")
 var original:PackedByteArray=var_to_bytes(saved)
 check(world.deserialize(saved)==OK,"ordinary transaction restores paid knight while paused")
 check(var_to_bytes(saved)==original,"restoration leaves caller-owned checkpoint unchanged")
 var actors:Array[WorkerAI]=world.get_workers()
 check(actors.size()==1 and actors[0].role==WorkerAI.Role.KNIGHT and actors[0].get_equipment_resource_id()==paid_id,"actual restored population owns original paid sword")
 var label:Label=current_scene.get_node("HUD/Panel/Text/TaskCounts")
 check(label.text.contains("Cywile: 0") and label.text.contains("Wojsko: 1"),"visible population matches restored roster before Resume or polling")
 check(str(label.get_meta("status_details","")).contains("Wojsko: 1") and label.tooltip_text.contains("Wojsko: 1"),"accessible status details and tooltip publish the same completed transaction")
 completed=true
func run()->void:
 var scene:Node3D=F.create(self);current_scene=scene;world=scene.get_node("VoxelWorldManager")
 var civilian:Dictionary=world.serialize()
 var actor:WorkerAI=world.get_workers()[0]
 var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(8,0,4);rack.set_active(true);rack.set_physics_process(false)
 check(RF.supply(world,rack),"fixture supplies one finite sword through ownership API")
 paid_id=rack.get_equipment_resource_id();actor.autonomy_enabled=true
 check(actor.reset_to(rack.get_access_cell(actor.current_cell)),"fixture positions civilian at a supported actual rack access")
 check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm accepts paid sword at access")
 actor._tick_equipping()
 check(actor.role==WorkerAI.Role.KNIGHT and actor.get_equipment_resource_id()==paid_id,"physical access commits exact paid equipment before Save")
 saved=world.serialize()
 check(world.deserialize(civilian)==OK and world.get_workers()[0].role==WorkerAI.Role.CIVILIAN,"earlier checkpoint restores actual civilian population")
 var probe:=PhysicsRestore.new();probe.process_mode=Node.PROCESS_MODE_ALWAYS;probe.action=restore_in_physics;scene.add_child(probe);paused=true
 var last_tick:int=Engine.get_physics_frames()+3*Engine.physics_ticks_per_second
 while not completed and Engine.get_physics_frames()<last_tick:await process_frame
 check(completed,"paused world completes native restore without Resume")
 if DisplayServer.get_name()!="headless":
  for frame:int in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/load-population.png")==OK,"actual paused frame records restored population labels")
 paused=false
 print("%s: paused restore population (%d checks,%d failures)"%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
