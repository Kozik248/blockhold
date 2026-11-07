"""Index installed-reference reports without promoting static metadata to runtime observations."""
from __future__ import annotations
import argparse,hashlib,json,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SPECS=[
 ('recipes','m0-installed-direct-recipes.json','installed_build_static_default','recipes','name','runtime_recipe_observed'),
 ('plant-work','m0-installed-plant-work.json','installed_build_static_semantics',None,None,'runtime_observed'),
 ('bundles','m0-installed-recipe-bundles.json','installed_build_static_menus_and_bundles','bundles','name','runtime_observed'),
 ('modes','m0-installed-mode-presets.json','installed_literal_mode_configuration','modes','mode','runtime_observed'),
 ('characters','m0-installed-character-prefabs.json','installed_serialized_character_prefabs','characters','actor','runtime_observed'),
 ('gear','m0-installed-expanded-gear-prefabs.json','installed_serialized_gear_templates','equipment','factory_handle','runtime_observed'),
 ('statistics','m0-installed-semantic-statistics.json','installed_serialized_semantic_statistics','equipment','factory_handle','runtime_observed'),
 ('combat-timing','m0-installed-combat-timing.json','installed_combat_clock_metadata','methods',None,'runtime_observed'),
 ('projectile-rules','m0-installed-projectile-rules.json','installed_projectile_availability_metadata','methods',None,'runtime_observed'),
 ('structures','m0-installed-structure-prefabs.json','installed_serialized_structure_prefabs','structures','object_name','runtime_observed'),
 ('damage-rules','m0-installed-damage-rules.json','installed_damage_and_regeneration_metadata','methods',None,'runtime_observed'),
 ('blueprint-capacities','m0-installed-blueprint-capacities.json','installed_serialized_blueprint_capacities','blueprints','object_name','runtime_observed'),
 ('blueprint-lifecycle','m0-installed-blueprint-lifecycle.json','installed_blueprint_lifecycle_metadata','methods',None,'runtime_observed'),
 ('resource-descriptors','m0-installed-resource-descriptors.json','installed_serialized_resource_descriptors','resources','object_name','runtime_observed'),
 ('behavior-waiter','m0-installed-behavior-waiter.json','installed_behavior_waiter_metadata','methods',None,'runtime_observed'),
 ('projectile-parameters','m0-installed-projectile-parameters.json','installed_projectile_range_stamina_metadata','methods',None,'runtime_observed'),
 ('projectile-firing','m0-installed-projectile-firing.json','installed_projectile_firing_metadata','methods',None,'runtime_observed'),
 ('projectile-motion','m0-installed-projectile-motion.json','installed_projectile_motion_metadata','methods',None,'runtime_observed'),
 ('physics-settings','m0-installed-physics-settings.json','installed_serialized_physics_settings','settings','object_type','runtime_observed'),
 ('projectile-contact','m0-installed-projectile-contact.json','installed_projectile_contact_metadata','methods',None,'runtime_observed'),
 ('projectile-damage','m0-installed-projectile-damage.json','installed_projectile_damage_metadata','methods',None,'runtime_observed'),
 ('projectile-ammo','m0-installed-projectile-ammo.json','installed_projectile_ammo_bridge_metadata','methods',None,'runtime_observed'),
 ('projectile-resolution','m0-installed-projectile-resolution.json','installed_projectile_resolution_metadata','methods',None,'runtime_observed'),
 ('factory-keys','m0-installed-factory-keys.json','installed_static_factory_asset_keys','keys','symbol','runtime_observed'),
 ('template-links','m0-installed-template-links.json','installed_serialized_factory_template_links','links','static_symbol','runtime_observed'),
 ('furnace-fuel','m0-installed-furnace-fuel.json','installed_furnace_fuel_method_local_metadata','methods',None,'runtime_observed'),
 ('character-level','m0-installed-character-level.json','installed_static_profession_level_initialization','methods',None,'runtime_observed'),
 ('occupation-tool-maps','m0-installed-occupation-tool-maps.json','installed_static_occupation_tool_maps','methods',None,'runtime_observed'),
 ('job-modifiers','m0-installed-job-modifiers.json','installed_profession_job_modifiers','methods',None,'runtime_observed'),
 ('combat-rule-bridges','m0-installed-combat-rule-bridges.json','installed_mutable_combat_rule_bridges','methods',None,'runtime_observed'),
 ('lua-timer','m0-installed-lua-timer.json','installed_lua_timer_clock_flows','methods',None,'runtime_observed'),
 ('lua-timer-construction','m0-installed-lua-timer-construction.json','installed_lua_timer_construction','methods',None,'runtime_observed'),
 ('lua-timer-running','m0-installed-lua-timer-running.json','installed_lua_timer_running_transitions','methods',None,'runtime_observed'),
 ('lua-timer-mutators','m0-installed-lua-timer-mutators.json','installed_lua_timer_mutators','methods',None,'runtime_observed'),
 ('editor-biomes','m0-installed-editor-biome-palettes.json','installed_static_editor_biome_palettes','biomes','name','runtime_observed'),
 ('biome-selection','m0-installed-biome-selection.json','installed_biome_selection_metadata','methods',None,'runtime_observed'),
 ('biome-assets','m0-installed-biome-assets.json','installed_serialized_biome_index','biomes','name','runtime_observed'),
 ('biome-materials','m0-installed-biome-materials.json','installed_serialized_biome_material_metadata','biomes','name','runtime_observed'),
 ('terrain-uv','m0-installed-terrain-uv.json','installed_packed_terrain_uv_metadata','methods',None,'runtime_observed'),
 ('lua-terrain-binding','m0-installed-lua-terrain-binding.json','installed_lua_terrain_enum_binding_metadata','methods',None,'runtime_observed'),
 ('column-surfaces','m0-installed-column-surfaces.json','installed_column_surface_metadata','methods',None,'runtime_observed'),
 ('lua-terrain-settings','m0-installed-lua-terrain-settings.json','installed_lua_terrain_settings_bridge_metadata','methods',None,'runtime_observed'),
 ('brush-size','m0-installed-brush-size.json','installed_base_brush_size_metadata','methods',None,'runtime_observed'),
 ('brush-highlight','m0-installed-brush-highlight.json','installed_brush_highlight_consumers_metadata','methods',None,'runtime_observed'),
 ('terrain-atlas','m0-installed-terrain-atlas.json','installed_serialized_terrain_atlas_metadata','entries','id','runtime_observed'),
 ('atlas-lookup','m0-installed-atlas-lookup.json','installed_atlas_lookup_metadata','methods',None,'runtime_observed'),
 ('atlas-classification','m0-installed-atlas-classification.json','installed_atlas_classification_metadata','methods',None,'runtime_observed'),
 ('release-identity','m0-installed-release-identity.json','installed_serialized_release_identity','methods',None,'runtime_observed'),
]
SHA=re.compile(r'^[0-9a-f]{64}$')
def unique_object(pairs):
 result={}
 for key,value in pairs:
  if key in result:raise ValueError('Duplicate JSON property')
  result[key]=value
 return result
def nonfinite(value):raise ValueError('Non-finite JSON number')
def source_pairs(value):
 if isinstance(value,dict):
  if 'sha256' in value:
   path=value.get('path',value.get('assembly'))
   if path is not None:yield path,value['sha256']
  for key,item in value.items():
   if key.endswith('_sha256') and key[:-7] in value and isinstance(value[key[:-7]],str):yield value[key[:-7]],item
   yield from source_pairs(item)
 elif isinstance(value,list):
  for item in value:yield from source_pairs(item)

def subject_names(report,collection,key):
 if collection is None:
  result=['plant_harvest','crafting_work','animation_wait']
  if any(not isinstance(report.get(field),dict) for field in result):raise ValueError('Missing plant/work evidence')
  return result
 value=report.get(collection)
 if isinstance(value,dict) and key is None:result=list(value)
 elif isinstance(value,list) and key is not None:
  if any(not isinstance(item,dict) for item in value):raise ValueError('Invalid evidence row')
  result=[item.get(key) for item in value]
 else:raise ValueError('Unsupported evidence collection')
 if not result or any(not isinstance(item,str) or not item or len(item)>256 for item in result) or len(result)!=len(set(result)):
  raise ValueError('Missing or duplicate evidence subject')
 return sorted(result)

def index_reports(entries,installation):
 installation=Path(installation).resolve();sources={};indexed=[];ids=set()
 for spec,path in entries:
  report_id,_,origin,collection,key,runtime_flag=spec
  if report_id in ids:raise ValueError('Duplicate report ID')
  ids.add(report_id);path=Path(path)
  raw=path.read_bytes()
  if len(raw)>8*1024*1024:raise ValueError('Report exceeds bound')
  report=json.loads(raw.decode('utf-8-sig'),object_pairs_hook=unique_object,parse_constant=nonfinite)
  if not isinstance(report,dict) or type(report.get('schema_version')) is not int or report['schema_version']!=1 or report.get('origin')!=origin:
   raise ValueError('Unexpected report schema/origin')
  if report.get(runtime_flag) is not False:raise ValueError('Static evidence index requires explicit unobserved runtime')
  subjects=subject_names(report,collection,key);local_sources=set()
  for source,digest in source_pairs(report):
   if not isinstance(source,str) or not isinstance(digest,str) or not SHA.fullmatch(digest):raise ValueError('Malformed source provenance')
   source_path=Path(source).resolve()
   if installation not in source_path.parents:raise ValueError('Source escapes named installation')
   canonical=str(source_path).casefold()
   previous=sources.get(canonical)
   if previous is not None and previous['sha256']!=digest:raise ValueError('Conflicting hashes for one installed source')
   sources[canonical]={'path':str(source_path),'sha256':digest}
   local_sources.add(canonical)
  if not local_sources:raise ValueError('Report has no installed source provenance')
  row={'id':report_id,'report':str(path),'report_sha256':hashlib.sha256(raw).hexdigest(),'origin':origin,'runtime_observed':False,
       'subject_count':len(subjects),'subjects':subjects,'source_count':len(local_sources)}
  if report_id=='modes':row['preset_count']=sum(len(mode.get('presets',[])) for mode in report['modes'])
  indexed.append(row)
 # Verify once per distinct source, after all report agreement checks.
 for source in sources.values():
  if hashlib.sha256(Path(source['path']).read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Installed source changed: '+source['path'])
 assemblies=[source['sha256'] for source in sources.values() if Path(source['path']).name.casefold()=='assembly-csharp-firstpass.dll']
 if len(assemblies)!=1:raise ValueError('One authoritative firstpass assembly is required')
 return {'schema_version':1,'origin':'installed_reference_evidence_index','runtime_observed':False,'target_game_version_verified':False,
         'installation_root':str(installation),'assembly_sha256':assemblies[0],'sources_currently_match':True,
         'report_count':len(indexed),'source_count':len(sources),'reports':indexed,'sources':sorted(sources.values(),key=lambda row:row['path']),
         'notes':['This index links static facts/formulas to source fingerprints; it never fills runtime observations or gameplay parameters.',
                  'No asset extraction, game code execution, account statistics or user saves are accessed.',
                  'Subject counts have different domains and must not be added as unique game entities.']}

def markdown(report):
 lines=['# Indeks dowodów zainstalowanej referencji','',f"Raporty: {report['report_count']}; unikalne sprawdzone pliki źródłowe: {report['source_count']}.",
  'Wersja gry i wyniki runtime pozostają niepotwierdzone. Liczniki dziedzin nie są sumą unikalnych przedmiotów.','',
  '| Zakres | Liczba wpisów | Raport |','| --- | ---: | --- |']
 for row in report['reports']:lines.append(f"| {row['id']} | {row['subject_count']} | [{Path(row['report']).name}]({Path(row['report']).name}) |")
 lines+=['','SHA-256 Assembly-CSharp-firstpass.dll: `'+report['assembly_sha256']+'`.','',
  'Indeks nie zmienia katalogu gry, statystyk ani statusów pomiarów runtime. Każdy raport zachowuje własne surowe pola, warunki i lokalizatory.','']
 return '\n'.join(lines)

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output-dir',type=Path,default=ROOT/'output')
 args=p.parse_args();report=index_reports([(spec,args.output_dir/spec[1]) for spec in SPECS],args.installation)
 for suffix,text in [('json',json.dumps(report,ensure_ascii=False,indent=2)+'\n'),('md',markdown(report))]:
  dest=args.output_dir/('reference-evidence-index.'+suffix);temporary=dest.with_suffix(dest.suffix+'.tmp');temporary.write_text(text,encoding='utf-8');temporary.replace(dest)
 print('Indexed',report['report_count'],'static reports; verified',report['source_count'],'distinct installed sources. Runtime remains unobserved.')
if __name__=='__main__':main()
