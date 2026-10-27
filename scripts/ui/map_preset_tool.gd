extends Node
## Menu-only exchange of deterministic generator presets; never loads a saved world.
const Preset=preload("res://scripts/system/map_preset.gd")
const Seed=preload("res://scripts/ui/world_seed_input.gd")
var host:MainMenu
var dialog:FileDialog
var import_button:Button
var export_button:Button
var pending:Dictionary={}
var exporting:=false
var active:=false
func _ready()->void:
 host=get_parent() as MainMenu
 var row:HBoxContainer=host.get_node("Center/Card/Content/Spacer/WorldSeed")
 import_button=Button.new();import_button.name="ImportMapPreset";import_button.text="Mapa ↓"
 export_button=Button.new();export_button.name="ExportMapPreset";export_button.text="Mapa ↑"
 for button:Button in [import_button,export_button]:
  button.custom_minimum_size.y=32;button.add_theme_font_size_override("font_size",14)
  button.tooltip_text="Zapis lub odczyt ziarna i układu generatora. Nie przenosi partii, jednostek ani ręcznie zmienionego terenu."
  row.add_child(button)
 import_button.tooltip_text="Wczytaj mapę z pliku ziarna i układu. Nie wczytuje zapisanej partii."
 export_button.tooltip_text="Eksportuj mapę: jawne ziarno i układ. Nie eksportuje ręcznie zmienionego terenu."
 import_button.pressed.connect(open_picker.bind(false));export_button.pressed.connect(open_picker.bind(true))
 dialog=FileDialog.new();dialog.name="MapPresetDialog";dialog.access=FileDialog.ACCESS_FILESYSTEM
 dialog.use_native_dialog=false;dialog.mode_overrides_title=false;dialog.deleting_enabled=false
 dialog.exclusive=true;dialog.transient=true;dialog.add_filter("*.json","Mapa Blockhold (ziarno i układ)")
 add_child(dialog);dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
 dialog.file_selected.connect(selected_file);dialog.canceled.connect(cancel)
 for button:Button in [host._start,host._load,host._options,host._quit]:button.pressed.connect(cancel)
func message(text:String,failed:bool=true)->void:
 host.show_status(text,failed)
func open_picker(save:bool)->void:
 if host._switching or not host._center.visible:return
 cancel();exporting=save
 if save:
  var parsed:=Seed.parse(host._seed_input.text)
  if not parsed.valid or parsed.seed==0:
   message("Eksport mapy wymaga jawnego ziarna 1–2147483647. Wpisz je przed zapisem.");return
  pending=Preset.make(parsed.seed,host._layout.get_item_metadata(host._layout.selected))
  if pending.is_empty():message("Nie można wyeksportować tego układu mapy.");return
 active=true
 dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
 dialog.title="Eksport mapy z ziarna" if save else "Wczytaj mapę z ziarna"
 dialog.current_file="mapa-blockhold.json" if save else ""
 var bounds:Vector2i=Vector2i(get_viewport().get_visible_rect().size) if dialog.is_embedded() else get_window().size
 dialog.size=Vector2i(mini(760,maxi(360,bounds.x-40)),mini(520,maxi(280,bounds.y-80)))
 dialog.popup_centered();dialog.invalidate();dialog.deselect_all()
func cancel()->void:
 active=false
 pending.clear()
 if is_instance_valid(dialog):dialog.hide()
func selected_file(path:String)->void:
 if not active:return
 if host._switching or not host._center.visible:cancel();return
 if exporting:
  var error:=Preset.write_file(pending,path)
  message("Zapisano mapę z ziarna. Układ i ziarno można wczytać w innym menu Blockhold." if error==OK else _write_failure(error),error!=OK)
 else:
  var loaded:=Preset.read_file(path)
  if loaded.error!=OK:
   message(_import_failure(loaded));cancel();return
  var preset:Dictionary=loaded.preset;var index:=-1
  for i:int in range(host._layout.item_count):
   if host._layout.get_item_metadata(i)==preset.layout:index=i;break
  if index<0:message("Ten układ mapy nie jest obsługiwany.");cancel();return
  host._seed_input.text=str(preset.seed);host._layout.select(index);host._seed_error.hide()
  message("Wczytano mapę z ziarna. Wybierz tryb i naciśnij Nowa Gra, aby rozpocząć nową partię.",false)
 cancel()

func _import_failure(result:Dictionary)->String:
 var explanation:String
 match str(result.get("reason","")):
  "SCHEMA":explanation="Plik nie zawiera opisu mapy."
  "FIELD_MISSING":explanation="W pliku brakuje wymaganego opisu mapy."
  "FIELD_UNEXPECTED":explanation="Konfiguracja mapy zawiera nieobsługiwane dane."
  "FORMAT":explanation="To nie jest obsługiwany plik mapy Blockhold."
  "VERSION":explanation="Ta wersja formatu mapy nie jest obsługiwana."
  "GENERATOR":explanation="Mapa wymaga innej wersji generatora terenu."
  "SEED":explanation="Mapa ma nieprawidłowe ziarno (1–2147483647)."
  "LAYOUT":explanation="Mapa używa nieobsługiwanego układu terenu."
  "TOO_LARGE":explanation="Plik mapy przekracza "+str(Preset.MAX_BYTES)+" bajtów."
  "JSON":explanation="Plik mapy zawiera nieprawidłowy JSON."
  _:explanation="Nie można odczytać wskazanego pliku mapy."
 return explanation+" Poprzednie ziarno, układ i tryb zachowano."
func _write_failure(error:int)->String:
 match error:
  ERR_ALREADY_EXISTS:return "Nie udało się zapisać mapy. Zachowano plik odzyskiwania (.tmp); wybierz inną nazwę eksportu."
  ERR_UNAUTHORIZED:return "Nie udało się zapisać mapy. Eksport nie może nadpisywać aktywnych zapisów i ustawień; wybierz folder poza profilem gry."
  ERR_INVALID_DATA:return "Nie udało się zapisać mapy. Wymagana jest obsługiwana konfiguracja i rozszerzenie .json."
  _:return "Nie udało się zapisać mapy. Sprawdź możliwość zapisu i wybierz inną nazwę lub folder."
