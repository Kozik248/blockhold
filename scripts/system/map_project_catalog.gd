extends RefCounted
## Read-only local map catalog. Entries are observations, never executable content.
const Project=preload("res://scripts/system/map_project.gd")
const Terrain=preload("res://scripts/system/terrain_document.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const MAX_FILES=32
static func _hash(bytes:PackedByteArray)->String:
 var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(bytes);return context.finish().hex_encode()
static func _read(path:String,expected:String="")->Dictionary:
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null:return {"error":FileAccess.get_open_error(),"reason":"READ"}
 var length:int=file.get_length()
 if length>Project.MAX_BYTES:file.close();return {"error":ERR_INVALID_DATA,"reason":"TOO_LARGE"}
 var bytes:PackedByteArray=file.get_buffer(length);file.close()
 if bytes.size()!=length:return {"error":ERR_FILE_CANT_READ,"reason":"READ"}
 var checksum:String=_hash(bytes)
 if not expected.is_empty() and checksum!=expected:return {"error":ERR_BUSY,"reason":"CHANGED"}
 var parser:=JSON.new()
 if parser.parse(bytes.get_string_from_utf8())!=OK:return {"error":ERR_INVALID_DATA,"reason":"JSON"}
 var result:Dictionary
 if parser.data is Dictionary and parser.data.get("format")==Terrain.FORMAT:
  var old:Dictionary=Terrain.decode(parser.data)
  if old.error!=OK:return old
  result={"error":OK,"terrain":old.voxels,"definition":Draft.blank_definition(),"legacy":true}
 else:result=Project.decode(parser.data)
 if result.error==OK:result["file_sha256"]=checksum;result["file_bytes"]=length
 return result
static func scan(directory:String,limit:int=MAX_FILES,offset:int=0)->Dictionary:
 if limit<1 or limit>MAX_FILES or offset<0 or offset>2147483647:return {"error":ERR_INVALID_PARAMETER,"entries":[]}
 var folder:=DirAccess.open(directory)
 if folder==null:return {"error":DirAccess.get_open_error(),"entries":[]}
 var names:Array[String]=[]
 for name:String in folder.get_files():
  if name.get_extension().to_lower()=="json":names.append(name)
 names.sort()
 var entries:Array=[];var rejected:Array=[]
 var last_offset:int=int(float(maxi(0,names.size()-1))/float(limit))*limit
 var actual_offset:int=mini(offset,last_offset)
 for index:int in range(actual_offset,mini(actual_offset+limit,names.size())):
  var path:String=directory.path_join(names[index]);var result:Dictionary=_read(path)
  if result.error!=OK:rejected.append({"file":names[index],"reason":result.get("reason","READ")});continue
  entries.append({"path":path,"file":names[index],"title":str(result.definition.title),"legacy":result.legacy,"sha256":result.file_sha256,"bytes":result.file_bytes,"runtime_validated":false})
 return {"error":OK,"entries":entries,"rejected":rejected,"truncated":names.size()>limit,"matching_files":names.size(),"offset":actual_offset,"page_count":maxi(1,ceili(float(names.size())/float(limit)))}
static func load_entry(entry:Dictionary)->Dictionary:
 if entry.size()!=7 or not entry.get("path") is String or not entry.get("sha256") is String or entry.sha256.length()!=64:return {"error":ERR_INVALID_DATA,"reason":"ENTRY"}
 return _read(entry.path,entry.sha256)
