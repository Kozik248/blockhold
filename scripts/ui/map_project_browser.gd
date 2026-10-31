extends Control
const Catalog=preload("res://scripts/system/map_project_catalog.gd")
var editor:Control
var open_button:Button
var refresh_button:Button
var load_button:Button
var close_button:Button
var folder_button:Button
var path_label:LineEdit
var status:Label
var listing:ItemList
var picker:FileDialog
var directory:String=""
var entries:Array=[]
var selected:int=-1
var offset:int=0
var previous_button:Button
var next_button:Button
var page_label:Label
var thread:Thread
var busy:bool=false
func _ready()->void:
 editor=get_parent();set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hide()
 open_button=editor._button(editor.undo_button.get_parent(),"Przeglądaj mapy");open_button.pressed.connect(open_browser)
 var bg:=ColorRect.new();bg.color=Color("0b151e");bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(bg)
 var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 for edge:String in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,16)
 add_child(margin);var column:=VBoxContainer.new();column.add_theme_constant_override("separation",10);margin.add_child(column)
 var heading:=HFlowContainer.new();column.add_child(heading)
 var title:=Label.new();title.text="Lokalne projekty map";title.add_theme_font_size_override("font_size",22);heading.add_child(title)
 folder_button=editor._button(heading,"Wybierz folder");refresh_button=editor._button(heading,"Odśwież");close_button=editor._button(heading,"Wróć do projektu")
 previous_button=editor._button(heading,"Poprzednia");next_button=editor._button(heading,"Następna");page_label=Label.new();heading.add_child(page_label);previous_button.disabled=true;next_button.disabled=true
 previous_button.pressed.connect(go_page.bind(-1));next_button.pressed.connect(go_page.bind(1))
 folder_button.pressed.connect(choose_folder);refresh_button.pressed.connect(refresh_list);close_button.pressed.connect(close_browser)
 path_label=LineEdit.new();path_label.editable=false;path_label.placeholder_text="Folder z projektami .json";column.add_child(path_label)
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(status)
 listing=ItemList.new();listing.size_flags_vertical=Control.SIZE_EXPAND_FILL;listing.custom_minimum_size.y=80;listing.add_theme_font_size_override("font_size",16);column.add_child(listing);listing.item_selected.connect(select_entry)
 load_button=editor._button(column,"Wczytaj wybrany projekt");load_button.pressed.connect(load_selected);load_button.disabled=true
 picker=FileDialog.new();picker.access=FileDialog.ACCESS_FILESYSTEM;picker.file_mode=FileDialog.FILE_MODE_OPEN_DIR;picker.use_native_dialog=false;picker.exclusive=true;picker.transient=true;picker.title="Folder projektów map";add_child(picker);picker.dir_selected.connect(set_directory)
 editor.visibility_changed.connect(func():
  if not editor.visible:close_browser())
func open_browser()->void:
 if editor.host._switching or not editor.visible:return
 editor.authoring.commit_title();editor.canvas.cancel_stroke();editor.get_node("TerrainFileTool").cancel();show();move_to_front()
 if directory.is_empty():status.text="Wybierz folder. Lista obejmuje projekty map i wcześniejsze pliki terenu."
 else:refresh_list()
 close_button.grab_focus()
func close_browser()->void:hide();picker.hide()
func choose_folder()->void:
 if busy:return
 picker.current_dir=directory if not directory.is_empty() else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
 var bounds:Vector2=get_viewport().get_visible_rect().size;picker.popup_centered(Vector2i(mini(700,int(bounds.x)-40),mini(500,int(bounds.y)-80)))
func set_directory(value:String)->void:
 if busy:return
 offset=0;directory=value;path_label.text=value;picker.hide();refresh_list()
func refresh_list()->void:
 if busy or directory.is_empty():return
 previous_button.disabled=true;next_button.disabled=true
 selected=-1;entries.clear();listing.clear();load_button.disabled=true;busy=true;refresh_button.disabled=true;folder_button.disabled=true;status.text="Odczytywanie projektów…";thread=Thread.new()
 var error:Error=thread.start(Catalog.scan.bind(directory,Catalog.MAX_FILES,offset))
 if error!=OK:busy=false;refresh_button.disabled=false;folder_button.disabled=false;status.text="Nie można rozpocząć odczytu folderu."
func _process(_delta:float)->void:
 if not busy or thread==null or thread.is_alive():return
 var result:Dictionary=thread.wait_to_finish();thread=null;busy=false;refresh_button.disabled=false;folder_button.disabled=false
 if result.error!=OK:status.text="Nie można odczytać folderu. Wybierz dostępny folder.";return
 offset=result.offset;previous_button.disabled=offset==0;next_button.disabled=offset+Catalog.MAX_FILES>=result.matching_files;page_label.text="Strona %d/%d" % [int(float(offset)/float(Catalog.MAX_FILES))+1,result.page_count]
 entries=result.entries
 for entry:Dictionary in entries:listing.add_item(("[Teren] " if entry.legacy else "")+str(entry.title)+" — "+str(entry.file))
 status.text="Projekty: %d. Odrzucone pliki: %d. Wczytanie zastąpi szkic i historię cofania." % [entries.size(),result.rejected.size()]
 status.text+=" Plików JSON w folderze: %d." % result.matching_files
 if entries.is_empty():status.text+=" Brak poprawnych projektów w odczytanej części folderu."
func select_entry(index:int)->void:
 if busy or index<0 or index>=entries.size():return
 selected=index;load_button.disabled=false
 var entry:Dictionary=entries[index];status.text=str(entry.title)+" · "+str(entry.file)+" · "+str(entry.bytes)+" B. "
 status.text+="Starszy teren otrzyma puste znaczniki. " if entry.legacy else "Projekt może być nieukończony. "
 status.text+="Testuj mapę sprawdzi start rozgrywki. Wczytanie zastąpi szkic i historię."
func load_selected()->void:
 if busy or selected<0 or selected>=entries.size() or editor.host._switching or not editor.visible:return
 var result:Dictionary=Catalog.load_entry(entries[selected])
 if result.error!=OK:status.text="Plik zmienił się lub jest niedostępny. Odśwież listę i wybierz ponownie. Bieżący projekt zachowano.";load_button.disabled=true;return
 if editor.draft.configure(result.terrain,result.definition,result.get("rules"),result.get("biome","summer.v1"))!=OK:status.text="Nie można wczytać projektu. Bieżący szkic zachowano.";return
 editor.canvas.cancel_stroke();editor.refresh();close_browser();editor.get_node("TerrainFileTool").message("Wczytano projekt z przeglądarki. Poprzednia historia cofania została wyczyszczona.",false)
func _input(event:InputEvent)->void:
 if is_visible_in_tree() and not picker.visible and event.is_action_pressed("ui_cancel"):close_browser();get_viewport().set_input_as_handled()
func _exit_tree()->void:
 if thread!=null and thread.is_started():thread.wait_to_finish()

func go_page(direction:int)->void:
 if busy or direction not in [-1,1]:return
 offset=maxi(0,offset+direction*Catalog.MAX_FILES);refresh_list()
