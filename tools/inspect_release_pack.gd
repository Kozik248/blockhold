extends SceneTree
var entries:Array[String] = []
func scan(path:String) -> void:
 var directory := DirAccess.open(path)
 if directory == null:return
 directory.include_hidden = true
 directory.list_dir_begin()
 var name := directory.get_next()
 while not name.is_empty():
  if name != "." and name != "..":
   var full := path.path_join(name)
   if directory.current_is_dir():scan(full)
   else:entries.append(full)
  name = directory.get_next()
 directory.list_dir_end()
func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 2 or not ProjectSettings.load_resource_pack(args[0],false):
  printerr("FAIL: cannot inspect exact exported pack");quit(1);return
 scan("res://")
 entries.sort()
 var forbidden:Array[String] = []
 for path in entries:
  var relative := path.trim_prefix("res://")
  if relative.begins_with("tests/") or relative.begins_with("tools/") or relative.begins_with("output/") or relative.begins_with("diagnostics/") or relative.begins_with(".git/") or relative.begins_with(".godot/editor/") or relative.get_extension() in ["md","py","ps1","sav","zip","tpz"]:forbidden.append(path)
 var economy:Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/economy_catalog.json"))
 var passed:bool = entries.size() > 0 and forbidden.is_empty() and economy is Dictionary and economy.resources.size() == 25 and economy.recipes.size() == 20 and ResourceLoader.exists("res://scenes/main_menu.tscn") and ResourceLoader.exists("res://scenes/main.tscn") and ResourceLoader.exists("res://audio/menu.wav")
 var file := FileAccess.open(args[1],FileAccess.WRITE)
 if file == null:printerr("FAIL: cannot write pack inspection");quit(1);return
 file.store_string(JSON.stringify({"passed":passed,"entries":entries,"entry_count":entries.size(),"forbidden":forbidden,"resources":economy.resources.size() if economy is Dictionary else -1,"recipes":economy.recipes.size() if economy is Dictionary else -1},"\t"))
 file.close()
 print("%s: exported pack audit (%d entries, %d forbidden)." % ["PASS" if passed else "FAIL",entries.size(),forbidden.size()])
 quit(0 if passed else 1)
