extends SceneTree
const Project=preload("res://scripts/system/map_project.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func wait_scan(browser:Node)->void:
 var deadline:int=Time.get_ticks_msec()+1200000
 while browser.busy and Time.get_ticks_msec()<deadline:await process_frame
 check(not browser.busy,"background folder scan completes")
func run()->void:
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i in range(6):await process_frame
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var browser:Node=editor.get_node("MapProjectBrowser")
 var folder:String="res://output/browser-fixtures";DirAccess.make_dir_recursive_absolute(folder)
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);raw[0]=2;var definition:Dictionary=Draft.blank_definition();definition.title="Mapa Łódź"
 var path:String=folder.path_join("map.json");check(Project.write_file(raw,definition,path)==OK,"browser real project fixture prepared")
 browser.open_browser();browser.set_directory(folder);await wait_scan(browser)
 check(browser.visible and browser.entries.size()==1 and browser.listing.item_count==1 and browser.load_button.disabled,"ordinary browser opens and lists project without implicit selection")
 browser.select_entry(0);check(not browser.load_button.disabled and browser.status.text.contains(definition.title),"selection explains actual project identity")
 definition.title="Zmieniona";Project.write_file(raw,definition,path);var before:PackedByteArray=editor.draft.snapshot();browser.load_selected()
 check(browser.visible and browser.load_button.disabled and editor.draft.snapshot()==before,"changed selected file is refused without replacing draft")
 browser.refresh_list();await wait_scan(browser);browser.select_entry(0);browser.load_selected()
 check(not browser.visible and editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==definition and not editor.draft.can_undo(),"refresh then explicit selection loads exact current project and resets prior history")
 browser.open_browser();await wait_scan(browser);browser.close_browser()
 check(editor.visible and not browser.visible,"closing browser returns to same editor")
 var pages:String=folder.path_join("pages");DirAccess.make_dir_recursive_absolute(pages)
 for index:int in range(32):
  var bad:=FileAccess.open(pages.path_join("%02d.json" % index),FileAccess.WRITE);bad.store_string("{bad");bad.close()
 var tail:String=pages.path_join("zz-map.json");Project.write_file(raw,definition,tail)
 browser.open_browser();await wait_scan(browser);browser.set_directory(pages);await wait_scan(browser)
 check(browser.entries.is_empty() and browser.previous_button.disabled and not browser.next_button.disabled,"first page reports rejected files without hiding valid later page")
 browser.go_page(1);await wait_scan(browser)
 check(browser.offset==32 and browser.entries.size()==1 and not browser.previous_button.disabled and browser.next_button.disabled,"next page reaches valid map beyond initial32 files")
 browser.select_entry(0);browser.go_page(-1);await wait_scan(browser)
 check(browser.selected==-1 and browser.load_button.disabled and browser.offset==0,"page change clears stale selection")
 browser.go_page(1);await wait_scan(browser);DirAccess.remove_absolute(tail);browser.refresh_list();await wait_scan(browser)
 check(browser.offset==0 and browser.previous_button.disabled and browser.next_button.disabled,"refresh after final-page deletion clamps to existing page")
 browser.close_browser()
 print("%s: map project browser UI (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
