extends Node
## Portable map projects; never imports match entities or settings.
const Document=preload("res://scripts/system/map_project.gd")
const Palette=preload("res://scripts/ui/game_menu_theme.gd")
var editor:Control
var dialog:FileDialog
var save_button:Button
var load_button:Button
var feedback:Label
var active:bool=false
var exporting:bool=false
var pending:=PackedByteArray()
var pending_definition:Dictionary={}
var pending_rules:Variant=null
var pending_biome:String="summer.v1"
func _ready()->void:
 editor=get_parent()
 var heading:HBoxContainer=editor.close_button.get_parent()
 save_button=editor._button(heading,"Zapisz projekt")
 load_button=editor._button(heading,"Wczytaj projekt")
 heading.move_child(save_button,1);heading.move_child(load_button,2)
 save_button.pressed.connect(open_picker.bind(true));load_button.pressed.connect(open_picker.bind(false))
 save_button.tooltip_text="Zapisuje teren, nazwę i znaczniki mapy, także nieukończone. Nie zapisuje partii."
 load_button.tooltip_text="Poprawny plik zastąpi projekt mapy i wyczyści historię cofania."
 feedback=Label.new();feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;feedback.add_theme_font_size_override("font_size",14)
 var column:VBoxContainer=heading.get_parent();column.add_child(feedback);column.move_child(feedback,1);feedback.hide()
 dialog=FileDialog.new();dialog.name="TerrainDocumentDialog";dialog.access=FileDialog.ACCESS_FILESYSTEM
 dialog.use_native_dialog=false;dialog.mode_overrides_title=false;dialog.deleting_enabled=false;dialog.exclusive=true;dialog.transient=true
 dialog.add_filter("*.json","Projekt mapy Blockhold");add_child(dialog);dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
 dialog.file_selected.connect(selected_file);dialog.canceled.connect(cancel)
 editor.visibility_changed.connect(func():
  if not editor.visible:cancel())
func message(text:String,failed:bool)->void:
 feedback.text=text;feedback.add_theme_color_override("font_color",Palette.RED if failed else Palette.GOLD);feedback.show()
func open_picker(save:bool)->void:
 if not editor.visible or editor.host._switching:return
 cancel();editor.canvas.cancel_stroke();exporting=save
 if save:
  editor.authoring.commit_title();pending=editor.draft.snapshot();pending_definition=editor.draft.definition_snapshot();pending_rules=editor.draft.playtest_rules_snapshot();pending_biome=editor.draft.biome_snapshot()
 active=true;dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
 dialog.title="Zapisz projekt mapy" if save else "Wczytaj projekt — zastąpi teren i historię"
 dialog.current_file="projekt-mapy.json" if save else ""
 var bounds:Vector2i=Vector2i(editor.get_viewport().get_visible_rect().size) if dialog.is_embedded() else editor.get_window().size
 dialog.size=Vector2i(mini(760,maxi(360,bounds.x-40)),mini(520,maxi(280,bounds.y-80)))
 dialog.popup_centered();dialog.invalidate();dialog.deselect_all()
func cancel()->void:
 active=false;pending.clear();pending_definition.clear();pending_rules=null;pending_biome="summer.v1"
 if is_instance_valid(dialog):dialog.hide()
func selected_file(path:String)->void:
 if not active:return
 if not editor.visible or editor.host._switching:cancel();return
 if exporting:
  var error:Error=Document.write_file(pending,pending_definition,path,pending_rules,pending_biome)
  if error==OK:message("Zapisano projekt mapy wraz ze znacznikami. To nie jest zapis partii.",false)
  elif error==ERR_ALREADY_EXISTS:message("Zachowano plik odzyskiwania .tmp. Wybierz inną nazwę projektu.",true)
  elif error==ERR_UNAUTHORIZED:message("Wybierz folder poza aktywnym profilem gry. Projekt zachowano.",true)
  else:message("Nie można zapisać projektu. Wybierz plik .json i folder z prawem zapisu.",true)
 else:
  var result:Dictionary=Document.read_file(path)
  if result.error!=OK:message(_import_failure(str(result.get("reason","READ"))),true)
  elif editor.draft.configure(result.terrain,result.definition,result.get("rules"),result.get("biome","summer.v1"))==OK:
   editor.canvas.cancel_stroke();editor.refresh();message("Wczytano wcześniejszy teren z pustymi znacznikami." if result.get("legacy",false) else "Wczytano projekt mapy. Historia poprzedniego projektu została wyczyszczona.",false)
 cancel()

func _import_failure(reason:String)->String:
 var explanation:String
 match reason:
  "JSON":explanation="Plik projektu zawiera niepoprawny JSON."
  "SCHEMA","FORMAT","VERSION":explanation="Plik nie jest obsługiwanym projektem mapy."
  "RULES":explanation="Reguły próby mapy są nieobsługiwane lub niezgodne z trybem."
  "BIOME":explanation="Nieobsługiwana paleta biomu mapy."
  "METADATA":explanation="Znaczniki mapy mają nieprawidłowy format."
  "HASH":explanation="Teren ma niezgodną sumę kontrolną."
  "DIMENSIONS":explanation="Mapa używa nieobsługiwanych wymiarów terenu."
  "MATERIAL":explanation="Teren zawiera nieobsługiwane materiały."
  "VOXELS","ENCODING":explanation="Zapis terenu jest uszkodzony."
  "TOO_LARGE":explanation="Plik projektu przekracza dopuszczalny rozmiar."
  _:explanation="Nie można odczytać pliku projektu."
 return explanation+" Bieżący teren i historię zachowano."
