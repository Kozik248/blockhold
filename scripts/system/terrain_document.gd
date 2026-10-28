extends RefCounted
## Portable terrain authoring document, not a saved match or playable map definition.
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Draft=preload("res://scripts/system/terrain_draft.gd")
const FORMAT="blockhold.terrain-draft"
const MAX_BYTES=2097152
const ENCODED_LENGTH=int((Grid.VOLUME+2)/3)*4
static func _valid(data:PackedByteArray)->bool:
 if data.size()!=Grid.VOLUME:return false
 for value:int in data:
  if value not in Draft.PALETTE:return false
 return true
static func _sha(data:PackedByteArray)->String:
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(data);return hash.finish().hex_encode()
static func make(data:PackedByteArray)->Dictionary:
 if not _valid(data):return {}
 return {"format":FORMAT,"version":1,"dimensions":[Grid.SIZE_X,Grid.SIZE_Y,Grid.SIZE_Z],"encoding":"base64","voxels":Marshalls.raw_to_base64(data),"sha256":_sha(data)}
static func _invalid(reason:String)->Dictionary:return {"error":ERR_INVALID_DATA,"reason":reason}
static func decode(data:Variant)->Dictionary:
 if not data is Dictionary or data.size()!=6:return _invalid("SCHEMA")
 for field:String in ["format","version","dimensions","encoding","voxels","sha256"]:
  if not data.has(field):return _invalid("SCHEMA")
 if not data.format is String or data.format!=FORMAT:return _invalid("FORMAT")
 if not (data.version is int or data.version is float) or data.version!=1:return _invalid("VERSION")
 if not data.dimensions is Array or data.dimensions.size()!=3:return _invalid("DIMENSIONS")
 var dimensions:Array=[Grid.SIZE_X,Grid.SIZE_Y,Grid.SIZE_Z]
 for index in range(3):
  if not (data.dimensions[index] is int or data.dimensions[index] is float) or data.dimensions[index]!=dimensions[index]:return _invalid("DIMENSIONS")
 if not data.encoding is String or data.encoding!="base64":return _invalid("ENCODING")
 if not data.voxels is String or data.voxels.length()!=ENCODED_LENGTH:return _invalid("VOXELS")
 var syntax:=RegEx.create_from_string("^[A-Za-z0-9+/]*={0,2}$")
 if syntax.search(data.voxels)==null:return _invalid("VOXELS")
 var raw:PackedByteArray=Marshalls.base64_to_raw(data.voxels)
 if raw.size()!=Grid.VOLUME or Marshalls.raw_to_base64(raw)!=data.voxels:return _invalid("VOXELS")
 if not data.sha256 is String or data.sha256!=_sha(raw):return _invalid("HASH")
 if not _valid(raw):return _invalid("MATERIAL")
 return {"error":OK,"voxels":raw}
static func read_file(path:String)->Dictionary:
 if not FileAccess.file_exists(path):return {"error":ERR_FILE_NOT_FOUND,"reason":"NOT_FOUND"}
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null:return {"error":FileAccess.get_open_error(),"reason":"READ"}
 if file.get_length()>MAX_BYTES:file.close();return _invalid("TOO_LARGE")
 var parser:=JSON.new();var error:=parser.parse(file.get_as_text());file.close()
 return decode(parser.data) if error==OK else _invalid("JSON")
static func write_file(raw:PackedByteArray,path:String)->Error:
 if path.is_empty() or path.get_extension().to_lower()!="json":return ERR_INVALID_DATA
 var chosen:=ProjectSettings.globalize_path(path).replace("\\","/").simplify_path()
 var profile:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
 if OS.has_feature("windows"):chosen=chosen.to_lower();profile=profile.to_lower()
 if chosen==profile or chosen.begins_with(profile+"/"):return ERR_UNAUTHORIZED
 var temporary:=path+".tmp"
 if FileAccess.file_exists(temporary) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(temporary)):return ERR_ALREADY_EXISTS
 var data:Dictionary=make(raw)
 if data.is_empty():return ERR_INVALID_DATA
 var text:=JSON.stringify(data)
 if text.to_utf8_buffer().size()>MAX_BYTES:return ERR_INVALID_DATA
 var file:=FileAccess.open(temporary,FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_string(text);file.flush();var error:=file.get_error();file.close()
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path)) if error==OK else error
