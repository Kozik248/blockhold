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
 var center:=Vector3i(50,20,50)
 check(Brush.cells(center)==[center],"default footprint preserves single-cell editor behavior")
 var cross:Array[Vector3i]=[center+Vector3i(0,0,-1),center+Vector3i(-1,0,0),center,center+Vector3i(1,0,0),center+Vector3i(0,0,1)]
 check(Brush.cells(center,3,"circle")==cross,"small round footprint is exact five-cell cross")
 for width:int in [1,3,5,7]:
  var cells:Array[Vector3i]=Brush.cells(center,width,"square");check(cells.size()==width*width,"square footprint has exact area")
  var unique:Dictionary={}
  for cell:Vector3i in cells:unique[cell]=true
  check(unique.size()==cells.size() and cells.all(func(c:Vector3i)->bool:return c.y==20 and Grid.contains(c)),"footprint has unique cells on chosen layer")
 check(Brush.cells(center,5,"circle").size()==13 and Brush.cells(center,7,"circle").size()==29,"larger integer circles have expected areas")
 check(Brush.cells(Vector3i(0,63,0),3).size()==4 and Brush.cells(Vector3i(0,0,0),3,"circle").size()==3,"world corners clip safely on top and bottom layers")
 for width:int in [0,2,8,100]:check(Brush.cells(center,width).is_empty(),"unsupported work bounds reject")
 check(Brush.cells(Vector3i(-1,20,0),3).is_empty() and Brush.cells(center,3,"other").is_empty(),"invalid center or shape cannot create edits")
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);var draft:=Draft.new();draft.configure(raw);var edits:Array=[]
 for cell:Vector3i in Brush.cells(center,5,"circle"):edits.append({"cell":cell,"material":2})
 var result:Dictionary=draft.apply_cells(edits);check(result.accepted and result.changed==13,"round stroke integrates with actual combined draft")
 draft.undo();check(draft.snapshot()==raw,"one Undo reverses whole footprint")
 draft.redo();check(draft.material_at(center)==2 and not draft.can_redo(),"Redo restores whole brush action")
 print("%s: terrain brush footprints (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
