extends "res://tests/map_project_browser_test.gd"
const Native=preload("res://tests/native_window_input.gd")
func click(control:Control,point:Vector2=Vector2.INF)->void:
 var actual:Vector2=control.get_global_rect().get_center() if point==Vector2.INF else point
 var target:Dictionary=Native.route(control.get_viewport(),actual);Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 for i in range(3):await process_frame
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/"+name+".png")==OK,"actual browser renderer image saved")
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var original:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn")
 for i in range(6):await process_frame
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var browser:Node=editor.get_node("MapProjectBrowser")
 var folder:String=ProjectSettings.globalize_path("res://output/native-browser-fixtures");DirAccess.make_dir_recursive_absolute(folder)
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);raw[0]=2
 var definition:Dictionary=Draft.blank_definition();var path:String=folder.path_join("map.json")
 var broken:=FileAccess.open(folder.path_join("broken.json"),FileAccess.WRITE);broken.store_string("{bad");broken.close()
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=original.duplicate(true);values.ui_scale=factor;values.window_mode=2;values.resolution=Vector2i(1280,720)
  check(settings.apply_settings(values,false)==OK,"native browser scale applies")
  for i in range(4):await process_frame
  definition.title="Mapa Łódź "+str(int(factor*100));check(Project.write_file(raw,definition,path)==OK,"native browser map fixture prepared")
  await click(browser.open_button)
  if browser.busy:await wait_scan(browser)
  check(browser.visible,"native browser button opens catalog")
  await click(browser.folder_button)
  check(browser.picker.visible,"native folder button opens actual directory picker")
  browser.picker.current_dir=folder
  for i in range(4):await process_frame
  await shot("map-browser-folder-"+str(int(factor*100)))
  await click(browser.picker.get_ok_button());await wait_scan(browser)
  check(browser.directory.replace("\\","/").trim_suffix("/")==folder.replace("\\","/").trim_suffix("/") and browser.entries.size()==1,"native directory confirmation scans exact chosen folder")
  check(browser.status.text.contains("Odrzucone pliki: 1") and browser.listing.item_count==1,"browser reports rejected malformed JSON")
  var row:Rect2=browser.listing.get_item_rect(0)
  await click(browser.listing,browser.listing.global_position+row.get_center())
  check(browser.selected==0 and not browser.load_button.disabled and browser.status.text.contains(definition.title),"native row selects actual named project")
  check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(browser.load_button.get_global_rect()),"browser load action fits supported viewport")
  await shot("map-browser-list-"+str(int(factor*100)))
  var before:PackedByteArray=editor.draft.snapshot();definition.title="Zmieniona "+str(int(factor*100));Project.write_file(raw,definition,path)
  await click(browser.load_button)
  check(browser.visible and browser.load_button.disabled and editor.draft.snapshot()==before,"native stale load preserves editor draft")
  await shot("map-browser-stale-"+str(int(factor*100)))
  await click(browser.refresh_button);await wait_scan(browser)
  row=browser.listing.get_item_rect(0);await click(browser.listing,browser.listing.global_position+row.get_center());await click(browser.load_button)
  check(not browser.visible and editor.visible and editor.draft.snapshot()==raw and editor.draft.definition_snapshot()==definition,"native refresh/reselection/load restores exact current file")
  await shot("map-browser-loaded-"+str(int(factor*100)))
  var pages:String=folder.path_join("pages");DirAccess.make_dir_recursive_absolute(pages)
  for index:int in range(32):
   var bad:=FileAccess.open(pages.path_join("%02d.json" % index),FileAccess.WRITE);bad.store_string("{bad");bad.close()
  definition.title="Mapa druga strona";Project.write_file(raw,definition,pages.path_join("zz-map.json"))
  await click(browser.open_button);await wait_scan(browser);browser.set_directory(pages);await wait_scan(browser)
  check(browser.entries.is_empty() and not browser.next_button.disabled,"native first page exposes navigation beyond32 rejected files")
  await click(browser.next_button);await wait_scan(browser)
  check(browser.entries.size()==1 and browser.offset==32 and browser.next_button.disabled and not browser.previous_button.disabled,"native Next reaches exact second page")
  row=browser.listing.get_item_rect(0);await click(browser.listing,browser.listing.global_position+row.get_center())
  await shot("map-browser-page-"+str(int(factor*100)))
  await click(browser.previous_button);await wait_scan(browser)
  check(browser.selected==-1 and browser.load_button.disabled and browser.offset==0,"native Previous clears selected project")
  await click(browser.next_button);await wait_scan(browser);row=browser.listing.get_item_rect(0);await click(browser.listing,browser.listing.global_position+row.get_center());await click(browser.load_button)
  check(not browser.visible and editor.draft.definition_snapshot()==definition,"native second-page selection loads exact map")
  await click(browser.open_button);await wait_scan(browser)
  var target:Dictionary=Native.route(root)
  for pressed:bool in [true,false]:Native.key(target,KEY_ESCAPE,pressed);await process_frame
  check(editor.visible and not browser.visible,"native Escape closes browser while preserving editor")
 settings.apply_settings(original,false);DisplayServer.warp_mouse(cursor)
 print("%s: map browser native input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
