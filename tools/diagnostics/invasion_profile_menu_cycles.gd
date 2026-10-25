extends "res://tests/invasion_profile_flow_test.gd"
## CPU-only repeated ordinary scene transitions; no FPS or allocator claim.
var cycle_metrics: Array[Dictionary] = []
func finish() -> void:
 paused = false
 if is_instance_valid(current_scene):
  var scene := current_scene
  current_scene = null
  scene.free()
 for frame in range(4):await process_frame
 await physics_frame
 await physics_frame
func run() -> void:
 var root_children := root.get_child_count()
 var warmed_nodes := -1
 var warmed_orphans := -1
 for cycle in range(3):
  await super.run()
  var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
  var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
  cycle_metrics.append({"cycle":cycle+1,"root_children":root.get_child_count(),"nodes":nodes,"orphans":orphans,"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))})
  check(current_scene == null and root.get_child_count() == root_children, "ordinary Load/restart cycle releases its owned scene roots")
  if cycle == 0:
   warmed_nodes = nodes
   warmed_orphans = orphans
  else:
   check(nodes == warmed_nodes, "node count does not accumulate after warmed scene cycles")
   check(orphans == warmed_orphans, "orphan node count does not accumulate after warmed scene cycles")
  if failures > 0:break
 var file := FileAccess.open("res://output/menu-cycles-cpu-metrics.json",FileAccess.WRITE)
 check(file != null,"cycle metrics open in owned diagnostic snapshot")
 if file != null:
  file.store_string(JSON.stringify({"cycles":cycle_metrics,"checks":checks,"failures":failures,"renderer":DisplayServer.get_name(),"scope":"Root/node/orphan counts only; object/resource counters are diagnostic, not memory/FPS acceptance."},"  "))
  file.close()
 print("%s: repeated menu Load/restart CPU (%d checks,%d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
