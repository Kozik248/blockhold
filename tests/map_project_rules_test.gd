extends SceneTree
const Draft=preload("res://scripts/system/map_draft.gd")
const Project=preload("res://scripts/system/map_project.gd")
const Catalog=preload("res://scripts/system/map_project_catalog.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 check(ResourceLoader.exists("res://scripts/system/map_playtest_rules.gd"),"portable projects can preserve an explicit supported trial mode/profile")
 if not ResourceLoader.exists("res://scripts/system/map_playtest_rules.gd"):finish();return
 var rules:Variant=load("res://scripts/system/map_playtest_rules.gd");var project:Variant=Project;var raw:=PackedByteArray();raw.resize(Grid.VOLUME);var definition:Dictionary=Draft.blank_definition();var training:Dictionary={"mode":1,"profile":"training.v1"};var sandbox:Dictionary={"mode":0,"profile":"standard.v1"}
 check(rules.valid(null) and rules.valid(training) and rules.valid(sandbox),"menu fallback and two supported explicit trial configurations are valid")
 for bad:Variant in [[],{},true,{"mode":true,"profile":"training.v1"},{"mode":0.5,"profile":"standard.v1"},{"mode":2,"profile":"standard.v1"},{"mode":0,"profile":"training.v1"},{"mode":1,"profile":"unknown"},{"mode":1,"profile":"training.v1","script":"x"}]:check(not rules.valid(bad),"unknown or incompatible trial authority is rejected")
 check(rules.valid({"mode":1.0,"profile":"training.v1"}) and typeof(rules.canonical({"mode":1.0,"profile":"training.v1"}).mode)==TYPE_INT,"whole JSON floating mode is accepted and canonicalized without weakening type guards")
 var legacy:Dictionary=project.make(raw,definition);check(legacy.version==1 and legacy.size()==4 and not legacy.has("rules"),"unspecified trial settings retain exact version1 envelope")
 var data:Dictionary=project.make(raw,definition,training);check(data.version==2 and data.size()==5 and data.rules==training,"explicit trial settings use strict version2 rather than extending version1")
 var decoded:Dictionary=project.decode(JSON.parse_string(JSON.stringify(data)));check(decoded.error==OK and decoded.terrain==raw and decoded.definition==definition and decoded.rules==training and typeof(decoded.rules.mode)==TYPE_INT,"version2 canonicalizes JSON mode to integer and preserves full project")
 if decoded.error!=OK:finish();return
 decoded.rules.profile="changed";check(project.decode(data).rules==training,"decoded trial settings are an owned copy")
 for bad:Variant in [null,{},[],{"mode":0,"profile":"training.v1"},{"mode":1,"profile":"unknown"}]:
  var value:Dictionary=data.duplicate(true);value.rules=bad;check(project.decode(value).error!=OK,"malformed version2 rules never fall back silently to menu")
 var missing:Dictionary=data.duplicate(true);missing.erase("rules");check(project.decode(missing).error!=OK,"version2 requires its explicit rules field")
 var extra:Dictionary=data.duplicate(true);extra.workers=[];check(project.decode(extra).error!=OK,"project rules cannot carry match entities or runtime authority")
 var draft:RefCounted=Draft.new();check(draft.configure(raw,definition)==OK and draft.playtest_rules_snapshot()==null,"old configure defaults to menu-selected trial rules")
 draft.apply_cells([{"cell":Vector3i(4,0,4),"material":2}]);draft.set_title("Profil mapy");var before:Dictionary=training.duplicate(true);check(draft.set_playtest_rules(before).accepted,"trial selection participates in ordinary map history");before.profile="changed";check(draft.playtest_rules_snapshot()==training,"draft owns selected rules independently of caller")
 draft.undo();check(draft.playtest_rules_snapshot()==null and draft.definition_snapshot().title=="Profil mapy","first Undo restores prior trial choice only")
 draft.undo();check(draft.definition_snapshot()==definition and draft.material_at(Vector3i(4,0,4))==2,"second Undo restores title without undoing terrain")
 draft.undo();check(draft.snapshot()==raw,"third Undo restores original terrain")
 draft.redo();draft.redo();draft.redo();check(draft.playtest_rules_snapshot()==training and draft.definition_snapshot().title=="Profil mapy" and draft.material_at(Vector3i(4,0,4))==2,"mixed terrain/metadata/rules Redo keeps chronological order")
 var revision:int=draft.revision;var terrain:PackedByteArray=draft.snapshot();check(draft.configure(raw,definition,{"mode":0,"profile":"training.v1"})!=OK and draft.snapshot()==terrain and draft.revision==revision and draft.playtest_rules_snapshot()==training,"invalid reconfigure preserves complete existing project and history")
 check(not draft.set_playtest_rules({"mode":2,"profile":"standard.v1"}).accepted and draft.revision==revision,"invalid rule selection cannot mutate draft")
 draft.configure(raw,definition);check(draft.playtest_rules_snapshot()==null and not draft.can_undo(),"loading version1 clears explicit override and prior history")
 var folder:String="res://output/map-project-rules-"+str(Time.get_ticks_usec());DirAccess.make_dir_recursive_absolute(folder);var path:String=folder+"/reguly-mapy.json"
 check(project.write_file(raw,definition,path,training)==OK,"actual version2 file writes outside active save profile")
 var loaded:Dictionary=project.read_file(path);check(loaded.error==OK and loaded.rules==training,"actual version2 file preserves selected profile")
 var listing:Dictionary=Catalog.scan(folder);check(listing.error==OK and listing.entries.size()==1 and not listing.entries[0].runtime_validated,"local catalog accepts version2 while keeping playability unclaimed")
 check(Catalog.load_entry(listing.entries[0]).rules==training,"fresh SHA-verified catalog load preserves rules")
 check(project.write_file(raw,definition,"user://rules.json",training)==ERR_UNAUTHORIZED,"version2 cannot overwrite active game-save profile")
 finish()
func finish()->void:
 print("%s: portable map trial rules (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
