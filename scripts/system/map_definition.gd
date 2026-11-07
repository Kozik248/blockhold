extends RefCounted
const Biome=preload("res://scripts/system/map_biome.gd")
## Authored single-player map metadata. Structural checks are not a playability proof.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Terrain=preload("res://scripts/system/terrain_document.gd")
const FIELDS=["title","crystal","spawns","trees","fiber_plants","anchors","enemy_spawn"]
const LIMIT=4096

static func display_title(title: String) -> String:
 var cleaned := title.replace("\n", " ").strip_escapes().strip_edges()
 return "Mapa autorska" if cleaned.is_empty() else "Mapa autorska · " + cleaned

static func _bad(reason:String)->Dictionary:return {"valid":false,"issues":[reason]}
static func _cell(value:Variant)->Vector3i:
 if not value is Array or value.size()!=3:return Vector3i(-1,-1,-1)
 for number:Variant in value:
  if not (number is int or number is float) or not is_finite(float(number)) or number!=int(number):return Vector3i(-1,-1,-1)
 for axis:int in range(3):
  if value[axis]<0 or value[axis]>=[Grid.SIZE_X,Grid.SIZE_Y,Grid.SIZE_Z][axis]:return Vector3i(-1,-1,-1)
 var cell:=Vector3i(int(value[0]),int(value[1]),int(value[2]))
 return cell if Grid.contains(cell) else Vector3i(-1,-1,-1)
static func _clear(raw:PackedByteArray,cell:Vector3i,height:int)->bool:
 if not Grid.contains(cell) or raw[Grid.index_of(cell)] not in [1,2,3,4]:return false
 for step in range(1,height+1):
  var above:Vector3i=cell+Vector3i.UP*step
  if not Grid.contains(above) or raw[Grid.index_of(above)]!=0:return false
 return true
static func inspect(raw:PackedByteArray,data:Variant)->Dictionary:
 if not Terrain._valid(raw):return _bad("TERRAIN")
 if not data is Dictionary or data.size()!=FIELDS.size():return _bad("SCHEMA")
 for field:String in FIELDS:
  if not data.has(field):return _bad("SCHEMA")
 if not data.title is String or data.title.strip_edges().is_empty() or data.title.length()>64:return _bad("TITLE")
 var crystal:Vector3i=_cell(data.crystal);var enemy:Vector3i=_cell(data.enemy_spawn)
 if not _clear(raw,crystal,2):return _bad("CRYSTAL")
 if not _clear(raw,enemy,2):return _bad("ENEMY_SPAWN")
 if crystal==enemy:return _bad("OVERLAP")
 var claimed:Dictionary={crystal:true,enemy:true}
 for field:String in ["spawns","trees","fiber_plants","anchors"]:
  var entries:Variant=data[field]
  if not entries is Array or entries.size()>LIMIT:return _bad("COUNT_"+field.to_upper())
  if field=="spawns" and entries.size()!=4:return _bad("SPAWN_COUNT")
  if field=="anchors" and entries.is_empty():return _bad("ANCHORS")
  var seen:Dictionary={}
  for value:Variant in entries:
   var cell:Vector3i=_cell(value)
   if not Grid.contains(cell) or seen.has(cell):return _bad("CELL_"+field.to_upper())
   seen[cell]=true
   if field=="anchors":
    if raw[Grid.index_of(cell)]==0:return _bad("ANCHOR_SUPPORT")
   else:
    if claimed.has(cell):return _bad("OVERLAP")
    claimed[cell]=true
    var height:int=3 if field=="trees" else (1 if field=="fiber_plants" else 2)
    if not _clear(raw,cell,height):return _bad("CLEARANCE_"+field.to_upper())
 return {"valid":true,"issues":[],"runtime_navigation_checked":false,"resource_access_checked":false}

static func make_source(raw:PackedByteArray,definition:Dictionary,biome:String=Biome.DEFAULT)->Dictionary:
 if not Biome.valid(biome) or not inspect(raw,definition).valid:return {}
 var result:Dictionary={"version":1,"terrain":raw.duplicate(),"definition":definition.duplicate(true)}
 if biome!=Biome.DEFAULT:result.version=2;result.biome=biome
 return result
static func valid_source(value:Variant)->bool:
 if not value is Dictionary or not value.has("version") or not value.has("terrain") or not value.has("definition"):return false
 if not (value.version is int or value.version is float) or (value.version!=1 and value.version!=2) or not value.terrain is PackedByteArray:return false
 if value.size()!=(4 if value.version==2 else 3):return false
 if value.version==2 and (not value.has("biome") or not Biome.valid(value.biome)):return false
 return inspect(value.terrain,value.definition).valid
