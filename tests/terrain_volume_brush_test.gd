extends SceneTree
const Brush=preload("res://scripts/system/terrain_brush.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var center:=Vector3i(64,32,64)
 for shape:String in ["cube","sphere"]:
  for index:int in range(4):
   var width:int=[1,3,5,7][index];var cells:Array[Vector3i]=Brush.cells_3d(center,width,shape)
   check(cells.size()==([1,27,125,343][index] if shape=="cube" else [1,7,33,123][index]),"volume footprint has exact three-dimensional cell count")
   var unique:Dictionary={}
   for cell:Vector3i in cells:unique[cell]=true
   check(unique.size()==cells.size(),"volume footprint never duplicates a cell")
 check(Brush.cells_3d(Vector3i.ZERO,3,"cube").size()==8 and Brush.cells_3d(Vector3i.ZERO,3,"sphere").size()==4,"volume brush clips all three axes at lower corner")
 check(Brush.cells_3d(Vector3i(127,63,127),3,"cube").size()==8 and Brush.cells_3d(Vector3i(127,63,127),3,"sphere").size()==4,"volume brush clips all three axes at upper corner")
 for width:int in [-1,0,2,8,100000]:check(Brush.cells_3d(center,width).is_empty(),"unsupported prototype width is rejected before enumeration")
 check(Brush.cells_3d(center,3,"circle").is_empty() and Brush.cells_3d(Vector3i(-1,0,0),3).is_empty(),"wrong volume shape and out-of-world center rejected")
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);var draft:=Draft.new();draft.configure(raw)
 var edits:Array=[]
 for cell:Vector3i in Brush.cells_3d(center,7,"cube"):edits.append({"cell":cell,"material":2})
 var result:Dictionary=draft.apply_cells(edits)
 check(result.accepted and result.changed==343 and draft.snapshot().count(2)==343,"one volume fits the existing atomic authoring contract")
 check(draft.material_at(center+Vector3i.UP*3)==2 and draft.material_at(center+Vector3i.DOWN*3)==2,"volume actually spans above and below selected center")
 check(draft.undo().accepted and draft.snapshot()==raw,"one shared Undo removes full volume")
 check(draft.redo().accepted and draft.snapshot().count(2)==343,"one shared Redo restores full volume")
 print("%s: volume terrain brush (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
