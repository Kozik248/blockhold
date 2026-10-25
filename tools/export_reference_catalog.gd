extends SceneTree
const Catalog = preload("res://scripts/system/reference_catalog.gd")
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
 var name := "reference-catalog"
 for argument: String in OS.get_cmdline_user_args():
  if argument.begins_with("--name="): name = argument.trim_prefix("--name=")
  else:
   printerr("FAIL: unknown export argument")
   quit(1)
   return
 var match := RegEx.create_from_string("^[a-z0-9][a-z0-9_-]{0,63}$").search(name)
 if match == null or match.get_string() != name:
  printerr("FAIL: invalid artifact name")
  quit(1)
  return
 var data := Catalog.build()
 if not Catalog.validate(data):
  printerr("FAIL: invalid reference catalogue")
  quit(1)
  return
 for artifact: String in ["json","md"]:
  var path := "res://output/" + name + "." + artifact
  var temporary := path + ".tmp"
  var encoded := JSON.stringify(data,"\t") if artifact == "json" else Catalog.markdown(data)
  var file := FileAccess.open(temporary,FileAccess.WRITE)
  if file == null:
   printerr("FAIL: cannot open artifact temporary file: %s (error=%d)" % [temporary,FileAccess.get_open_error()])
   quit(1)
   return
  file.store_string(encoded)
  file.flush()
  var write_error: int = file.get_error()
  file.close()
  if write_error != OK or FileAccess.get_file_as_string(temporary) != encoded:
   printerr("FAIL: artifact flush/readback failed: %s (error=%d)" % [temporary,write_error])
   quit(1)
   return
  var rename_error := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))
  if rename_error != OK:
   printerr("FAIL: cannot replace artifact: %s (error=%d); validated temporary remains at %s" % [path,rename_error,temporary])
   quit(1)
   return
 print("PASS: exported reference catalogue (%d records) to res://output/%s.json/.md." % [data.records.size(),name])
 quit()
