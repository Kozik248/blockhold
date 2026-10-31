extends SceneTree
const Biome=preload("res://scripts/system/map_biome.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Project=preload("res://scripts/system/map_project.gd")
const Definition=preload("res://scripts/system/map_definition.gd")
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Mesher=preload("res://scripts/world/voxel_chunk_mesher.gd")
const Blocks=preload("res://scripts/economy/block_catalog.gd")
const Models=preload("res://tests/map_object_preview_test.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 for bad:Variant in [null,true,0,[],{},"summer","WINTER.V1","unknown.v1"]:check(not Biome.valid(bad),"unknown biome authority is rejected")
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);var definition:Dictionary=Draft.blank_definition();var rules:Dictionary={"mode":1,"profile":"training.v1"}
 check(Biome.top_color(Biome.DEFAULT)==Blocks.GREEN_LIGHT and Biome.render_snapshot(Biome.DEFAULT).is_empty(),"default palette and empty renderer metadata retain established summer output")
 check(Project.make(raw,definition).size()==4 and Project.make(raw,definition).version==1,"default project retains exact version1 envelope")
 check(Project.make(raw,definition,rules).size()==5 and Project.make(raw,definition,rules).version==2,"default explicit rules retain exact version2 envelope")
 for biome:String in [Biome.DESERT,Biome.WINTER]:
  for chosen:Variant in [null,rules]:
   var data:Dictionary=Project.make(raw,definition,chosen,biome);var decoded:Dictionary=Project.decode(JSON.parse_string(JSON.stringify(data)))
   check(data.version==3 and data.size()==6 and decoded.error==OK and decoded.terrain==raw and decoded.definition==definition and decoded.rules==chosen and decoded.biome==biome,"version3 JSON roundtrip preserves biome, terrain, markers and nullable rules")
   for bad:Variant in [null,true,{},0,"unknown.v1"]:
    var invalid:Dictionary=data.duplicate(true);invalid.biome=bad;check(Project.decode(invalid).error!=OK,"version3 rejects malformed or unsupported biome")
   for field:String in ["rules","biome"]:
    var invalid:Dictionary=data.duplicate(true);invalid.erase(field);check(Project.decode(invalid).error!=OK,"version3 requires both explicit fields")
   for version:Variant in [true,3.1,0,4,"3"]:
    var invalid:Dictionary=data.duplicate(true);invalid.version=version;check(Project.decode(invalid).error!=OK,"version domain cannot silently reinterpret schema")
   var extra:Dictionary=data.duplicate(true);extra.entities=[];check(Project.decode(extra).error!=OK,"biome envelope cannot smuggle match state")
 var draft:RefCounted=Draft.new();draft.configure(raw,definition);draft.set_title("Chronology");draft.set_biome(Biome.WINTER);draft.set_playtest_rules(rules);draft.apply_cells([{"cell":Vector3i(2,2,2),"material":1}])
 draft.undo();draft.undo();check(draft.biome_snapshot()==Biome.WINTER and draft.playtest_rules_snapshot()==null and draft.snapshot()==raw,"terrain and rules undo independently of previous biome")
 draft.undo();check(draft.biome_snapshot()==Biome.DEFAULT and draft.definition_snapshot().title=="Chronology","biome has one chronological Undo entry")
 draft.redo();draft.redo();draft.redo();check(draft.biome_snapshot()==Biome.WINTER and draft.playtest_rules_snapshot()==rules and draft.material_at(Vector3i(2,2,2))==1,"mixed Redo restores palette, rules and geometry")
 var rev:int=draft.revision;check(not draft.set_biome(true).accepted and draft.configure(raw,definition,null,"unknown")!=OK and draft.revision==rev and draft.biome_snapshot()==Biome.WINTER,"invalid replacement is atomic for complete existing project")
 draft.set_biome(Biome.WINTER);check(draft.revision==rev,"same palette does not create spurious history")
 draft.configure(raw,definition);check(draft.biome_snapshot()==Biome.DEFAULT and not draft.can_undo(),"loading legacy project clears previous biome")
 var fixture:Dictionary=Models.model_fixture();var original:Dictionary=Definition.make_source(fixture.raw,fixture.metadata);var source:Dictionary=Definition.make_source(fixture.raw,fixture.metadata,Biome.WINTER)
 check(original.version==1 and original.size()==3 and Definition.valid_source(original),"legacy authored source remains exact version1")
 check(source.version==2 and source.size()==4 and Definition.valid_source(source),"authored world source uses explicit version2 with supported biome")
 var invalid:Dictionary=source.duplicate(true);invalid.biome="unknown";check(not Definition.valid_source(invalid),"match-save source validation rejects unsupported biome before restore")
 invalid=source.duplicate(true);invalid.version=1;check(not Definition.valid_source(invalid),"version1 source rejects extra biome field")
 # Material-isolated boxes exercise upper, side and lower faces plus ore surfaces.
 for x:int in range(2,7):raw[Grid.index_of(Vector3i(x,2,2))]=x-1
 var base:Dictionary=Mesher.build(raw,{},{});var explicit_default:Dictionary=Mesher.build(raw,Biome.render_snapshot(Biome.DEFAULT),{})
 check(base==explicit_default,"explicit summer produces byte-identical surface arrays and collision faces")
 for biome:String in [Biome.DESERT,Biome.WINTER]:
  var built:Dictionary=Mesher.build(raw,Biome.render_snapshot(biome),{});var changed:int=0
  check(built.faces==base.faces and built.surfaces.size()==base.surfaces.size(),"new palette preserves exact physics triangles and surface partition")
  for si:int in range(base.surfaces.size()):
   var a:Array=base.surfaces[si].arrays;var b:Array=built.surfaces[si].arrays
   for index:int in range(a.size()):
    if index!=Mesh.ARRAY_COLOR:check(a[index]==b[index],"palette preserves geometry, normals, index winding and all non-color arrays")
   for index:int in range(a[Mesh.ARRAY_COLOR].size()):
    var old:Color=a[Mesh.ARRAY_COLOR][index];var value:Color=b[Mesh.ARRAY_COLOR][index]
    if old==Blocks.GREEN_LIGHT:changed+=1;check(a[Mesh.ARRAY_NORMAL][index]==Vector3.UP and value==Biome.top_color(biome),"only existing exposed Dirt caps receive authored biome color")
    else:check(value==old,"soil sides, stone, ores and other material colors remain exact")
  check(changed>0,"fixture actually contains recolored upper Dirt vertices")
 print("%s: authored biome schema and geometry (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
