extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var path:String="res://scripts/system/map_draft.gd"
 check(ResourceLoader.exists(path),"map authoring model combines terrain and marker undo history")
 if not ResourceLoader.exists(path):finish();return
 var service:Script=load(path);var draft:RefCounted=service.new()
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 check(draft.configure(raw)==OK,"unfinished blank map is a valid editable project")
 var metadata:Dictionary=draft.definition_snapshot()
 check(metadata.spawns==[null,null,null,null] and metadata.crystal==null and metadata.enemy_spawn==null,"unplaced starts remain explicit rather than invented")
 metadata.spawns[0]=[0,0,0];raw.fill(2)
 check(draft.definition_snapshot().spawns[0]==null and draft.material_at(Vector3i.ZERO)==0,"caller cannot mutate terrain or marker state through snapshots")
 var a:=Vector3i(50,20,50)
 check(draft.apply_cells([{"cell":a,"material":2}]).accepted,"terrain stroke enters combined editor history")
 check(draft.set_marker("crystal",a).accepted,"placing home crystal is an authoring action even before playability validation")
 check(draft.set_marker("spawns",a+Vector3i.RIGHT,0).accepted,"explicit civilian start can be placed")
 check(draft.undo().accepted and draft.definition_snapshot().spawns[0]==null and draft.definition_snapshot().crystal==[50,20,50] and draft.material_at(a)==2,"Undo reverses latest marker without touching prior terrain")
 check(draft.undo().accepted and draft.definition_snapshot().crystal==null and draft.material_at(a)==2,"next Undo reverses crystal marker")
 check(draft.undo().accepted and draft.material_at(a)==0,"third Undo reverses earlier terrain stroke")
 check(draft.redo().accepted and draft.redo().accepted and draft.redo().accepted and draft.material_at(a)==2 and draft.definition_snapshot().spawns[0]==[51,20,50],"Redo restores mixed terrain and marker actions in order")
 check(draft.set_marker("trees",a+Vector3i.BACK).accepted and draft.definition_snapshot().trees==[[50,20,51]],"vegetation marker is stored as portable coordinates")
 check(draft.set_marker("trees",a+Vector3i.BACK).accepted and draft.definition_snapshot().trees.is_empty(),"clicking existing vegetation toggles that marker")
 draft.undo()
 check(draft.definition_snapshot().trees==[[50,20,51]],"marker removal is reversible")
 var revision:int=draft.revision
 check(not draft.set_marker("workers",a).accepted and not draft.set_marker("spawns",a,4).accepted and not draft.set_marker("crystal",Vector3i(-1,0,0)).accepted and draft.revision==revision,"invalid authoring actions preserve revision and history")
 check(draft.can_redo(),"invalid authoring actions preserve redo branch")
 check(draft.set_title("Moja mapa").accepted and not draft.can_redo(),"new title edit after Undo discards old combined redo branch")
 draft.set_marker("spawns",a,0)
 var overlapping:Dictionary=draft.definition_snapshot()
 check(draft.clear_markers_at(a).accepted and draft.definition_snapshot().crystal==null and draft.definition_snapshot().spawns[0]==null and draft.material_at(a)==2,"marker eraser clears every overlapping marker without touching terrain")
 check(draft.undo().accepted and draft.definition_snapshot()==overlapping,"one Undo restores all erased marker categories")
 var before:PackedByteArray=draft.snapshot();var definition:Dictionary=draft.definition_snapshot();revision=draft.revision
 var invalid:Dictionary=definition.duplicate(true);invalid.spawns=[]
 check(draft.configure(before,invalid)!=OK and draft.snapshot()==before and draft.definition_snapshot()==definition and draft.revision==revision,"invalid project configuration is atomic across terrain and metadata")
 check(draft.configure(before,definition)==OK and not draft.can_undo() and not draft.can_redo(),"loading another project resets combined history")
 check(service.valid_definition(definition) and not service.valid_definition({"workers":[]}),"project metadata schema accepts unfinished state and rejects runtime authority")
 var empty:=PackedByteArray();empty.resize(Grid.VOLUME);draft.configure(empty)
 for index in range(65):
  if index%2==0:draft.apply_cells([{"cell":Vector3i(index,0,0),"material":2}])
  else:draft.set_title("Mapa "+str(index))
 var final:PackedByteArray=draft.snapshot();var final_meta:Dictionary=draft.definition_snapshot();var undone:int=0
 while draft.can_undo():draft.undo();undone+=1
 check(undone==64 and draft.material_at(Vector3i.ZERO)==2 and draft.snapshot().count(2)==1,"combined64-action bound keeps oldest committed terrain while evicting history")
 var redone:int=0
 while draft.can_redo():draft.redo();redone+=1
 check(redone==64 and draft.snapshot()==final and draft.definition_snapshot()==final_meta,"bounded mixed-history replay restores exact final project")
 finish()
func finish()->void:
 print("%s: combined map authoring draft (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
