extends RefCounted
## Portable generator identity only: no saved entities, resources or executable content.
const Layouts=preload("res://scripts/world/world_map_layout.gd")
const FORMAT="blockhold.map-preset"
const GENERATOR="blockhold.terrain.v1"
const MAX_BYTES=4096
static func _seed(value:Variant)->bool:
 return (value is int or value is float) and is_finite(float(value)) and value>=1 and value<=2147483647 and float(value)==floor(float(value))
static func make(seed:Variant,layout:Variant)->Dictionary:
 if not _seed(seed) or not Layouts.valid(layout):return {}
 return {"format":FORMAT,"version":1,"generator":GENERATOR,"seed":int(seed),"layout":layout}
static func _invalid(reason:String,field:String="")->Dictionary:
 var result:Dictionary={"error":ERR_INVALID_DATA,"reason":reason}
 if not field.is_empty():result.field=field
 return result
static func decode(data:Variant)->Dictionary:
 if not data is Dictionary:return _invalid("SCHEMA")
 for field:String in ["format","version","generator","seed","layout"]:
  if not data.has(field):return _invalid("FIELD_MISSING",field)
 if data.size()!=5:return _invalid("FIELD_UNEXPECTED")
 if not data.format is String or data.format!=FORMAT:return _invalid("FORMAT")
 var version:Variant=data.version
 if not (version is int or version is float) or version!=1:return _invalid("VERSION")
 if not data.generator is String or data.generator!=GENERATOR:return _invalid("GENERATOR")
 if not _seed(data.seed):return _invalid("SEED")
 if not Layouts.valid(data.layout):return _invalid("LAYOUT")
 return {"error":OK,"preset":make(data.seed,data.layout)}
static func read_file(path:String)->Dictionary:
 if not FileAccess.file_exists(path):return {"error":ERR_FILE_NOT_FOUND,"reason":"NOT_FOUND"}
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null:return {"error":FileAccess.get_open_error(),"reason":"READ"}
 if file.get_length()>MAX_BYTES:file.close();return _invalid("TOO_LARGE")
 var parser:=JSON.new();var error:=parser.parse(file.get_as_text());file.close()
 return decode(parser.data) if error==OK else _invalid("JSON")
static func write_file(data:Variant,path:String)->Error:
 var decoded:=decode(data)
 if decoded.error!=OK or path.is_empty() or path.get_extension().to_lower()!="json":return ERR_INVALID_DATA
 var chosen:=ProjectSettings.globalize_path(path).replace("\\","/").simplify_path()
 var profile:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
 if OS.has_feature("windows"):chosen=chosen.to_lower();profile=profile.to_lower()
 if chosen==profile or chosen.begins_with(profile+"/"):return ERR_UNAUTHORIZED
 var temporary:=path+".tmp"
 if FileAccess.file_exists(temporary):return ERR_ALREADY_EXISTS
 var content:=JSON.stringify(decoded.preset)
 if content.to_utf8_buffer().size()>MAX_BYTES:return ERR_INVALID_DATA
 var file:=FileAccess.open(temporary,FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_string(content);file.flush();var error:=file.get_error();file.close()
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path)) if error==OK else error
