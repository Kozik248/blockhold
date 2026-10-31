extends RefCounted
## Portable authoring project, including incomplete marker placements. Never a match save.
const Biome=preload("res://scripts/system/map_biome.gd")
const PlayRules=preload("res://scripts/system/map_playtest_rules.gd")
const Terrain=preload("res://scripts/system/terrain_document.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const FORMAT="blockhold.map-project"
const MAX_BYTES=3*1024*1024
static func _invalid(reason:String)->Dictionary:return {"error":ERR_INVALID_DATA,"reason":reason}
static func _canonical_definition(value:Dictionary)->Dictionary:
 var result:Dictionary=value.duplicate(true)
 for field:String in ["crystal","enemy_spawn"]:
  if result[field]!=null:
   var cell:Vector3i=Definition._cell(result[field]);result[field]=[cell.x,cell.y,cell.z]
 for field:String in ["spawns","trees","fiber_plants","anchors"]:
  var rows:Array=[]
  for coordinate:Variant in result[field]:
   if coordinate==null:rows.append(null)
   else:
    var cell:Vector3i=Definition._cell(coordinate);rows.append([cell.x,cell.y,cell.z])
  result[field]=rows
 return result
static func make(raw:PackedByteArray,definition:Dictionary,rules:Variant=null,biome:String=Biome.DEFAULT)->Dictionary:
 if not Draft.valid_definition(definition) or not PlayRules.valid(rules) or not Biome.valid(biome):return {}
 var terrain:Dictionary=Terrain.make(raw)
 if terrain.is_empty():return {}
 var result:Dictionary={"format":FORMAT,"version":1,"terrain":terrain,"definition":_canonical_definition(definition)}
 if rules!=null:result.version=2;result.rules=PlayRules.canonical(rules)
 if biome!=Biome.DEFAULT:result.version=3;result.rules=PlayRules.canonical(rules);result.biome=biome
 return result
static func decode(value:Variant)->Dictionary:
 if not value is Dictionary:return _invalid("SCHEMA")
 for field:String in ["format","version","terrain","definition"]:
  if not value.has(field):return _invalid("SCHEMA")
 if not value.format is String or value.format!=FORMAT:return _invalid("FORMAT")
 if not (value.version is int or value.version is float) or (value.version!=1 and value.version!=2 and value.version!=3):return _invalid("VERSION")
 if value.size()!=(6 if value.version==3 else (5 if value.version==2 else 4)):return _invalid("SCHEMA")
 if value.version==2 and (not value.has("rules") or value.rules==null or not PlayRules.valid(value.rules)):return _invalid("RULES")
 if value.version==3:
  if not value.has("rules") or not PlayRules.valid(value.rules):return _invalid("RULES")
  if not value.has("biome") or not Biome.valid(value.biome):return _invalid("BIOME")
 if not Draft.valid_definition(value.definition):return _invalid("METADATA")
 var decoded:Dictionary=Terrain.decode(value.terrain)
 if decoded.error!=OK:return decoded
 var result:Dictionary={"error":OK,"terrain":decoded.voxels,"definition":_canonical_definition(value.definition),"legacy":false}
 if value.version>=2:result.rules=PlayRules.canonical(value.rules)
 if value.version==3:result.biome=value.biome
 return result
static func read_file(path:String)->Dictionary:
 if not FileAccess.file_exists(path):return {"error":ERR_FILE_NOT_FOUND,"reason":"NOT_FOUND"}
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null:return {"error":FileAccess.get_open_error(),"reason":"READ"}
 if file.get_length()>MAX_BYTES:file.close();return _invalid("TOO_LARGE")
 var parser:=JSON.new();var error:Error=parser.parse(file.get_as_text());file.close()
 if error!=OK:return _invalid("JSON")
 if parser.data is Dictionary and parser.data.get("format")==Terrain.FORMAT:
  var legacy:Dictionary=Terrain.decode(parser.data)
  if legacy.error!=OK:return legacy
  return {"error":OK,"terrain":legacy.voxels,"definition":Draft.blank_definition(),"legacy":true}
 return decode(parser.data)
static func write_file(raw:PackedByteArray,definition:Dictionary,path:String,rules:Variant=null,biome:String=Biome.DEFAULT)->Error:
 if path.is_empty() or path.get_extension().to_lower()!="json":return ERR_INVALID_DATA
 var chosen:=ProjectSettings.globalize_path(path).replace("\\","/").simplify_path()
 var profile:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
 if OS.has_feature("windows"):chosen=chosen.to_lower();profile=profile.to_lower()
 if chosen==profile or chosen.begins_with(profile+"/"):return ERR_UNAUTHORIZED
 var temporary:=path+".tmp"
 if FileAccess.file_exists(temporary) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(temporary)):return ERR_ALREADY_EXISTS
 var data:Dictionary=make(raw,definition,rules,biome)
 if data.is_empty():return ERR_INVALID_DATA
 var text:=JSON.stringify(data)
 if text.to_utf8_buffer().size()>MAX_BYTES:return ERR_INVALID_DATA
 var file:=FileAccess.open(temporary,FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_string(text);file.flush();var error:=file.get_error();file.close()
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path)) if error==OK else error
