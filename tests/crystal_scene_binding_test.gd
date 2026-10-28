extends SceneTree
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var scene:Node=load("res://scenes/main.tscn").instantiate()
 var crystal:Node=scene.get_node("VoxelWorldManager/HomeCrystal")
 check(crystal.has_node("CrystalTop") and crystal.has_node("CrystalBottom") and crystal.has_node("GoldBase"),"actual gameplay scene binds visible authored home-crystal geometry")
 if not crystal.has_node("CrystalTop"):scene.free();finish();return
 for name:String in ["CrystalTop","CrystalBottom","GoldBase"]:
  var mesh:Node=crystal.get_node(name)
  check(mesh is MeshInstance3D and mesh.mesh!=null and mesh.visible,"authored crystal mesh is available in ordinary scene instance")
 check(crystal.has_node("PickArea/CollisionShape3D") and crystal.get_node("PickArea/CollisionShape3D").shape!=null,"same crystal instance owns the actual pick collision shape")
 check(crystal.get_script()==load("res://scripts/world/home_crystal.gd"),"scene model keeps original crystal gameplay and identity script")
 scene.free();finish()
func finish()->void:
 print("%s: home crystal scene binding (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
