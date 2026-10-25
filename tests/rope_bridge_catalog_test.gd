extends SceneTree
const C = preload("res://scripts/economy/block_catalog.gd")
const Reference = preload("res://scripts/system/reference_catalog.gd")
const BRIDGE: C.BlockType = 205 as C.BlockType
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func run() -> void:
 C.reload_defaults()
 check(C.is_buildable(BRIDGE) and not C.is_functional(BRIDGE),"shipped original bridge is structural normal content")
 check(C.dimensions(BRIDGE) == Vector3i(3,1,1) and C.footprint(BRIDGE).size() == 3,"authored three-cell span has stable footprint")
 check(C.build_materials(BRIDGE) == [6,6,6,209,209],"authored cost pays three planks and two real ropes")
 check(not C.navigation_obstacle(BRIDGE) and is_equal_approx(C.walk_surface_height(BRIDGE),0.15),"actual deck uses its low physical floor, not reserved height")
 check(C.required_support_cells(BRIDGE,0) == [Vector3i(-1,0,0),Vector3i(3,0,0)],"both independent end contacts are required")
 for rotation in range(4):
  check(C.footprint(BRIDGE,rotation).size() == 3 and C.required_support_cells(BRIDGE,rotation).size() == 2,"rotation preserves footprint and both supports")
 check(C.build_category(BRIDGE) == "Drewno" and C.build_subcategory(BRIDGE) == "Mosty","normal wood build menu exposes actual bridge")
 check(Reference.build().records.size() == 92,"actual bridge record exports authored parameters without reference measurements")
 print("%s: normal rope bridge catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
