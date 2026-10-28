extends SceneTree
const I=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var path:String="res://scripts/system/terrain_draft.gd"
 check(ResourceLoader.exists(path),"terrain authoring draft service exists")
 if not ResourceLoader.exists(path):finish();return
 var script:Script=load(path)
 var draft:RefCounted=script.new()
 var base:=PackedByteArray();base.resize(I.VOLUME)
 var a:=Vector3i(8,20,8);var b:=Vector3i(9,20,8)
 base[I.index_of(a)]=2
 check(draft.configure(base)==OK,"draft accepts existing engine dimensions")
 base[I.index_of(a)]=3
 check(draft.material_at(a)==2,"draft owns a copy of generator terrain")
 var exposed:PackedByteArray=draft.snapshot();exposed[I.index_of(a)]=1
 check(draft.material_at(a)==2,"snapshot cannot mutate editor authority")
 check(not draft.can_undo() and not draft.can_redo(),"new terrain has empty history")
 var result:Dictionary=draft.apply_cells([{"cell":a,"material":0},{"cell":b,"material":3}])
 check(result.accepted and result.changed==2 and draft.material_at(a)==0 and draft.material_at(b)==3,"one stroke sculpts and paints two exact cells")
 check(draft.undo().accepted and draft.material_at(a)==2 and draft.material_at(b)==0,"undo restores entire stroke")
 check(draft.redo().accepted and draft.material_at(a)==0 and draft.material_at(b)==3,"redo restores whole stroke")
 draft.undo()
 var revision:int=draft.revision
 var before:PackedByteArray=draft.snapshot()
 for invalid:Array in [[{"cell":a,"material":1},{"cell":Vector3i(-1,0,0),"material":2}],[{"cell":a,"material":1},{"cell":a,"material":2}],[{"cell":a,"material":10}],[{"cell":a,"material":true}],[{"cell":Vector3(1,2,3),"material":2}],[{"cell":a,"material":2,"entity_id":1}],[]]:
  result=draft.apply_cells(invalid)
  check(not result.accepted and draft.snapshot()==before and draft.revision==revision and draft.can_redo(),"invalid stroke is atomic and retains redo")
 check(draft.apply_cells([{"cell":a,"material":2}]).changed==0 and draft.can_redo() and draft.revision==revision,"no-op does not erase redo or create history")
 check(draft.apply_cells([{"cell":b,"material":1}]).accepted and not draft.can_redo(),"new stroke after undo branches history")
 check(draft.configure(PackedByteArray([1,2]))==ERR_INVALID_DATA and draft.material_at(b)==1,"invalid replacement preserves current work")
 var bad:PackedByteArray=draft.snapshot();bad[0]=10
 check(draft.configure(bad)==ERR_INVALID_DATA and draft.material_at(b)==1,"saved-game prefab bytes cannot enter terrain-only draft")
 check(draft.configure(before)==OK and not draft.can_undo() and not draft.can_redo(),"valid replacement resets history")
 check(not draft.undo().accepted and not draft.redo().accepted,"empty history cannot alter terrain")
 for material:int in [0,1,2,3,4,214,225]:check(draft.apply_cells([{"cell":b,"material":material}]).accepted,"existing natural terrain palette remains available")
 var blank:=PackedByteArray();blank.resize(I.VOLUME)
 var bounded:RefCounted=script.new()
 check(not bounded.apply_cells([{"cell":a,"material":1}]).accepted and bounded.material_at(a)==-1,"unconfigured draft cannot write or read terrain")
 check(bounded.configure(blank)==OK,"independent blank authoring document opens")
 var stroke:Array=[]
 for index in range(4096):stroke.append({"cell":I.cell_of(index),"material":2})
 result=bounded.apply_cells(stroke)
 check(result.accepted and result.changed==4096,"full brush capacity edits all4096 distinct cells")
 stroke[0].material=3
 check(bounded.undo().accepted and bounded.snapshot()==blank,"maximum stroke undo owns original values independently of caller edits")
 check(bounded.redo().accepted and bounded.material_at(Vector3i.ZERO)==2,"maximum stroke redo owns new values independently of caller edits")
 var maximum_before:PackedByteArray=bounded.snapshot()
 stroke.append({"cell":I.cell_of(4096),"material":2})
 check(not bounded.apply_cells(stroke).accepted and bounded.snapshot()==maximum_before,"oversized stroke leaves all terrain unchanged")
 bounded.configure(blank)
 check(not bounded.apply_cells([{"cell":I.DIMENSIONS,"material":2}]).accepted,"exclusive upper grid boundary is rejected")
 for index in range(65):bounded.apply_cells([{"cell":a,"material":1 if index%2==0 else 2}])
 var undos:int=0
 while bounded.can_undo():bounded.undo();undos+=1
 check(undos==64 and bounded.material_at(a)==1,"bounded history retains64 reversible strokes and baseline after eviction")
 var redos:int=0
 while bounded.can_redo():bounded.redo();redos+=1
 check(redos==64 and bounded.material_at(a)==1,"bounded history redoes all retained strokes exactly")

 finish()
func finish()->void:
 print("%s: reversible terrain authoring draft (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
