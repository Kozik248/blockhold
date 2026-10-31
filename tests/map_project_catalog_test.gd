extends SceneTree
const Catalog=preload("res://scripts/system/map_project_catalog.gd")
const Project=preload("res://scripts/system/map_project.gd")
const Terrain=preload("res://scripts/system/terrain_document.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func put(path:String,text:String)->void:
 var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(text);file.close()
func _initialize()->void:call_deferred("run")
func run()->void:
 var folder:String="res://output/catalog-fixtures";DirAccess.make_dir_recursive_absolute(folder)
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);raw[0]=2
 var definition:Dictionary=Draft.blank_definition();definition.title="Wyspa Łódź"
 var first:String=folder.path_join("a.json");var second:String=folder.path_join("b.JSON")
 check(Project.write_file(raw,definition,first)==OK,"catalog fixture project saved through real atomic writer")
 put(second,JSON.stringify(Terrain.make(raw)));put(folder.path_join("c.json"),"{broken");put(folder.path_join("ignored.json.tmp"),"recovery")
 DirAccess.make_dir_recursive_absolute(folder.path_join("subdir"));put(folder.path_join("subdir/hidden.json"),"{}")
 var listing:Dictionary=Catalog.scan(folder)
 check(listing.error==OK and listing.entries.size()==2 and listing.rejected.size()==1 and listing.matching_files==3,"scan includes only direct JSON files and reports invalid document")
 check(listing.entries[0].file=="a.json" and listing.entries[1].file=="b.JSON","scan order deterministic and extension case insensitive")
 var entry:Dictionary=listing.entries[0]
 check(entry.title==definition.title and not entry.legacy and entry.sha256.length()==64 and not entry.runtime_validated,"catalog preserves Unicode title and does not claim runtime playability")
 var loaded:Dictionary=Catalog.load_entry(entry)
 check(loaded.error==OK and loaded.terrain==raw and loaded.definition==definition,"selected entry loads exact bytes and unfinished metadata")
 check(listing.entries[1].legacy and Catalog.load_entry(listing.entries[1]).definition==Draft.blank_definition(),"legacy terrain catalog entry loads without inventing markers")
 var limited:Dictionary=Catalog.scan(folder,1)
 check(limited.entries.size()==1 and limited.truncated and limited.matching_files==3,"bounded scan reports omitted files explicitly")
 check(Catalog.scan(folder,0).error==ERR_INVALID_PARAMETER and Catalog.scan(folder,33).error==ERR_INVALID_PARAMETER,"invalid work bounds rejected")
 check(Catalog.scan(folder.path_join("missing")).error!=OK,"missing directory returns actual failure")
 definition.title="Nowa nazwa";check(Project.write_file(raw,definition,first)==OK,"external replacement prepared")
 var stale:Dictionary=Catalog.load_entry(entry)
 check(stale.error==ERR_BUSY and stale.reason=="CHANGED","stale selection refuses replaced map")
 var refreshed:Dictionary=Catalog.scan(folder)
 check(refreshed.entries[0].title==definition.title and Catalog.load_entry(refreshed.entries[0]).error==OK,"refresh sees external change and permits explicit new selection")
 check(Catalog.load_entry({}).error!=OK,"malformed entry rejected")
 var page:Dictionary=Catalog.scan(folder,1,1)
 check(page.offset==1 and page.entries.size()==1 and page.entries[0].file=="b.JSON" and page.page_count==3,"second page reads bounded ordered slice")
 check(Catalog.scan(folder,1,100).offset==2 and Catalog.scan(folder,1,-1).error==ERR_INVALID_PARAMETER,"out-of-date page offset clamps and negative offset rejects")
 DirAccess.remove_absolute(first)
 check(Catalog.load_entry(refreshed.entries[0]).error!=OK,"deleted selected file cannot load cached terrain")
 print("%s: local map project catalog (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
