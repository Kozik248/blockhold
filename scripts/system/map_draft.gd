extends RefCounted
## One chronological authoring history. Terrain remains a compact delta model.
const Terrain=preload("res://scripts/system/terrain_draft.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var revision:int=0
var _terrain:RefCounted=Terrain.new()
var _definition:Dictionary={}
var _configured:bool=false
var _undo:Array[Dictionary]=[]
var _redo:Array[Dictionary]=[]
static func blank_definition()->Dictionary:
 return {"title":"Nowa mapa","crystal":null,"spawns":[null,null,null,null],"trees":[],"fiber_plants":[],"anchors":[],"enemy_spawn":null}
static func valid_definition(value:Variant)->bool:
 if not value is Dictionary or value.size()!=Definition.FIELDS.size():return false
 for field:String in Definition.FIELDS:
  if not value.has(field):return false
 if not value.title is String or value.title.length()>64:return false
 for field:String in ["crystal","enemy_spawn"]:
  if value[field]!=null and not Grid.contains(Definition._cell(value[field])):return false
 for field:String in ["spawns","trees","fiber_plants","anchors"]:
  if not value[field] is Array or value[field].size()>Definition.LIMIT:return false
  if field=="spawns" and value[field].size()!=4:return false
  for cell:Variant in value[field]:
   if field=="spawns" and cell==null:continue
   if not Grid.contains(Definition._cell(cell)):return false
 return true
func configure(raw:PackedByteArray,definition:Dictionary={})->Error:
 var chosen:Dictionary=blank_definition() if definition.is_empty() else definition.duplicate(true)
 if not valid_definition(chosen):return ERR_INVALID_DATA
 var error:Error=_terrain.configure(raw)
 if error!=OK:return error
 _definition=chosen;_configured=true;_undo.clear();_redo.clear();revision+=1
 return OK
func snapshot()->PackedByteArray:return _terrain.snapshot()
func definition_snapshot()->Dictionary:return _definition.duplicate(true)
func material_at(cell:Vector3i)->int:return _terrain.material_at(cell)
func can_undo()->bool:return not _undo.is_empty()
func can_redo()->bool:return not _redo.is_empty()
func _done(count:int)->Dictionary:return {"accepted":true,"changed":count,"revision":revision}
func _reject(reason:String)->Dictionary:return {"accepted":false,"changed":0,"revision":revision,"reason":reason}
func _push(action:Dictionary)->void:
 _undo.append(action)
 if _undo.size()>Terrain.MAX_HISTORY_STROKES:_undo.pop_front()
 _redo.clear();revision+=1
func apply_cells(edits:Array)->Dictionary:
 var result:Dictionary=_terrain.apply_cells(edits)
 if not result.accepted:return _reject(result.reason)
 if result.changed>0:_push({"kind":"terrain"})
 return _done(result.changed)
func _metadata(next:Dictionary)->Dictionary:
 if next==_definition:return _done(0)
 var previous:Dictionary=_definition.duplicate(true)
 _definition=next
 _push({"kind":"metadata","before":previous,"after":next.duplicate(true)})
 return _done(1)
func set_title(title:String)->Dictionary:
 if not _configured:return _reject("NO_TERRAIN")
 if title.length()>64:return _reject("TITLE")
 var next:Dictionary=_definition.duplicate(true);next.title=title
 return _metadata(next)
func set_marker(kind:String,cell:Vector3i,slot:int=0)->Dictionary:
 if not _configured:return _reject("NO_TERRAIN")
 if not Grid.contains(cell) or kind not in ["crystal","enemy_spawn","spawns","trees","fiber_plants","anchors"]:return _reject("MARKER")
 var next:Dictionary=_definition.duplicate(true);var coordinate:Array=[cell.x,cell.y,cell.z]
 if kind in ["crystal","enemy_spawn"]:next[kind]=coordinate
 elif kind=="spawns":
  if slot<0 or slot>=4:return _reject("SLOT")
  next.spawns[slot]=coordinate
 else:
  var index:int=next[kind].find(coordinate)
  if index>=0:next[kind].remove_at(index)
  elif next[kind].size()<Definition.LIMIT:next[kind].append(coordinate)
  else:return _reject("COUNT")
 return _metadata(next)
func undo()->Dictionary:
 if _undo.is_empty():return _reject("NO_UNDO")
 var action:Dictionary=_undo.back()
 if action.kind=="terrain":
  if not _terrain.undo().accepted:return _reject("HISTORY")
 else:_definition=action.before.duplicate(true)
 _undo.pop_back();_redo.append(action);revision+=1
 return _done(1)
func redo()->Dictionary:
 if _redo.is_empty():return _reject("NO_REDO")
 var action:Dictionary=_redo.back()
 if action.kind=="terrain":
  if not _terrain.redo().accepted:return _reject("HISTORY")
 else:_definition=action.after.duplicate(true)
 _redo.pop_back();_undo.append(action);revision+=1
 return _done(1)
func inspect_playability()->Dictionary:return Definition.inspect(snapshot(),_definition)
