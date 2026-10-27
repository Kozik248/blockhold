extends RefCounted
## A single portable design, never a world snapshot or a replacement library.
const Library=preload("res://scripts/system/blueprint_library.gd")
static func _valid_design(design:Variant)->bool:
 return design is Dictionary and Library.decode(Library.encode([design])).error==OK
static func read_file(path:String)->Dictionary:
 if not FileAccess.file_exists(path):return {"error":ERR_FILE_NOT_FOUND}
 var file:FileAccess=FileAccess.open(path,FileAccess.READ)
 if file==null:return {"error":FileAccess.get_open_error()}
 if file.get_length()>Library.MAX_BYTES:file.close();return {"error":ERR_INVALID_DATA}
 var parser:=JSON.new();var parse_error:Error=parser.parse(file.get_as_text());file.close()
 if parse_error!=OK:return {"error":ERR_INVALID_DATA}
 var data:Dictionary=Library.decode(parser.data)
 if data.error!=OK or data.get("designs",[]).size()!=1:return {"error":ERR_INVALID_DATA}
 return {"error":OK,"design":data.designs[0].duplicate(true)}
static func merge(existing:Array,design:Variant)->Dictionary:
 if Library.decode(Library.encode(existing)).error!=OK or not _valid_design(design):return {"error":ERR_INVALID_DATA}
 if existing.size()>=Library.MAX_DESIGNS:return {"error":ERR_OUT_OF_MEMORY}
 var used:Dictionary={}
 for item:Dictionary in existing:used[item.name]=true
 var caption:String=design.name
 if used.has(caption):
  for index:int in range(2,Library.MAX_DESIGNS+2):
   var suffix:String=" ("+str(index)+")"
   var candidate:String=caption.left(64-suffix.length()).strip_edges()+suffix
   if not used.has(candidate):caption=candidate;break
 if used.has(caption):return {"error":ERR_ALREADY_EXISTS}
 var updated:Array=existing.duplicate(true)
 var imported:Dictionary=design.duplicate(true);imported.name=caption;updated.append(imported)
 return {"error":OK,"designs":updated,"imported_name":caption,"renamed":caption!=design.name}
static func duplicate_saved(existing:Array,expected:Variant)->Dictionary:
 if Library.decode(Library.encode(existing)).error!=OK or not _valid_design(expected):return {"error":ERR_INVALID_DATA}
 if existing.find(expected)<0:return {"error":ERR_DOES_NOT_EXIST}
 var copied:Dictionary=merge(existing,expected)
 if copied.error!=OK:return copied
 return {"error":OK,"designs":copied.designs,"index":copied.designs.size()-1,"copied_name":copied.imported_name}
static func _library_path(path:String)->bool:
 var selected:String=ProjectSettings.globalize_path(path).replace("\\","/").simplify_path()
 var owned:String=ProjectSettings.globalize_path(Library.PATH).replace("\\","/").simplify_path()
 if OS.has_feature("windows"):selected=selected.to_lower();owned=owned.to_lower()
 return selected==owned
static func write_file(design:Variant,path:String)->Error:
 if not _valid_design(design) or path.is_empty() or path.get_extension().to_lower()!="json":return ERR_INVALID_DATA
 if _library_path(path):return ERR_UNAUTHORIZED
 var content:String=JSON.stringify(Library.encode([design]))
 if content.to_utf8_buffer().size()>Library.MAX_BYTES:return ERR_INVALID_DATA
 var temporary:String=path+".tmp"
 if FileAccess.file_exists(temporary):return ERR_ALREADY_EXISTS
 var file:FileAccess=FileAccess.open(temporary,FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_string(content);file.flush();var error:Error=file.get_error();file.close()
 if error!=OK:return error
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))
