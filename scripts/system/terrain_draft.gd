extends RefCounted
## Editor-owned terrain only. No live-world nodes, workers, inventories or file writes.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const PALETTE=[0,1,2,3,4,214,225]
const MAX_STROKE_CELLS=4096
const MAX_HISTORY_STROKES=64
var revision:int=0
var _voxels:=PackedByteArray()
var _undo:Array[PackedInt32Array]=[]
var _redo:Array[PackedInt32Array]=[]
func configure(data:PackedByteArray)->Error:
 if data.size()!=Grid.VOLUME:return ERR_INVALID_DATA
 for material:int in data:
  if material not in PALETTE:return ERR_INVALID_DATA
 _voxels=data.duplicate()
 _undo.clear();_redo.clear();revision+=1
 return OK
func snapshot()->PackedByteArray:return _voxels.duplicate()
func material_at(cell:Vector3i)->int:
 return int(_voxels[Grid.index_of(cell)]) if _voxels.size()==Grid.VOLUME and Grid.contains(cell) else -1
func can_undo()->bool:return not _undo.is_empty()
func can_redo()->bool:return not _redo.is_empty()
func _reject(reason:String)->Dictionary:return {"accepted":false,"changed":0,"revision":revision,"reason":reason}
func _done(count:int)->Dictionary:return {"accepted":true,"changed":count,"revision":revision}
func apply_cells(edits:Array)->Dictionary:
 if _voxels.size()!=Grid.VOLUME:return _reject("NO_TERRAIN")
 if edits.is_empty() or edits.size()>MAX_STROKE_CELLS:return _reject("STROKE_SIZE")
 var seen:Dictionary={}
 var stroke:=PackedInt32Array()
 for value:Variant in edits:
  if not value is Dictionary or value.size()!=2 or not value.has("cell") or not value.has("material"):return _reject("SCHEMA")
  if not value.cell is Vector3i or not Grid.contains(value.cell):return _reject("CELL")
  if not value.material is int or value.material not in PALETTE:return _reject("MATERIAL")
  var index:int=Grid.index_of(value.cell)
  if seen.has(index):return _reject("DUPLICATE_CELL")
  seen[index]=true
  var previous:int=int(_voxels[index])
  if previous!=value.material:stroke.append_array(PackedInt32Array([index,previous,value.material]))
 if stroke.is_empty():return _done(0)
 _write(stroke,true)
 _undo.append(stroke)
 if _undo.size()>MAX_HISTORY_STROKES:_undo.pop_front()
 _redo.clear();revision+=1
 return _done(stroke.size()/3)
func _write(stroke:PackedInt32Array,forward:bool)->void:
 for offset in range(0,stroke.size(),3):_voxels[stroke[offset]]=stroke[offset+(2 if forward else 1)]
func undo()->Dictionary:
 if _undo.is_empty():return _reject("NO_UNDO")
 var stroke:PackedInt32Array=_undo.pop_back()
 _write(stroke,false);_redo.append(stroke);revision+=1
 return _done(stroke.size()/3)
func redo()->Dictionary:
 if _redo.is_empty():return _reject("NO_REDO")
 var stroke:PackedInt32Array=_redo.pop_back()
 _write(stroke,true);_undo.append(stroke);revision+=1
 return _done(stroke.size()/3)
