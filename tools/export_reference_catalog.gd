extends SceneTree
const Catalog = preload("res://scripts/reference_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data := Catalog.build()
	if not Catalog.validate(data):
		printerr("FAIL: invalid reference catalogue")
		quit(1)
		return
	for artifact: String in ["json", "md"]:
		var path := "res://output/reference-catalog." + artifact
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			printerr("FAIL: cannot write " + path)
			quit(1)
			return
		file.store_string(JSON.stringify(data, "\t") if artifact == "json" else Catalog.markdown(data))
		file.close()
	print("PASS: exported reference catalogue (%d records)." % data.records.size())
	quit()
