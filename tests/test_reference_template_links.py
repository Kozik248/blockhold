import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from read_reference_template_links import template_links
class TemplateLinksTest(unittest.TestCase):
 def setUp(self):
  self.keys=[{'factory':'Accessories','name':'Crossbow','symbol':'Brix.External.Factories.Accessories::Crossbow'}]
  self.factories=[{'name':'Accessories','game_object_path_id':58,'component_path_id':953}]
  self.templates=[{'name':'Crossbow','game_object_path_id':94,'parent_game_object_path_id':58,'component_path_id':1212,'lua_handle':'fy_ArbalistWeapon','driver_component_path_id':1230}]
 def run_links(self):return template_links(self.keys,self.factories,self.templates)
 def test_verified_direct_link_retains_exact_locators(self):
  row=self.run_links()[0]
  self.assertEqual((row['factory'],row['name'],row['lua_handle']),('Accessories','Crossbow','fy_ArbalistWeapon'))
  self.assertEqual(row['template_game_object_path_id'],94);self.assertEqual(row['driver_component_path_id'],1230)
  self.assertFalse(row['runtime_asset_resolved'])
 def test_inputs_not_mutated(self):
  before=copy.deepcopy((self.keys,self.factories,self.templates));self.run_links();self.assertEqual(before,(self.keys,self.factories,self.templates))
 def test_name_alone_never_resolves_foreign_or_nested_parent(self):
  for parent in (76,205,999):
   with self.subTest(parent=parent):self.templates[0]['parent_game_object_path_id']=parent;self.assertEqual(self.run_links(),[])
 def test_static_key_must_match_factory_and_name(self):
  for field,value in [('factory','Test'),('name','HeldCrossbow')]:
   with self.subTest(field=field):
    keys=copy.deepcopy(self.keys);keys[0][field]=value;self.assertEqual(template_links(keys,self.factories,self.templates),[])
 def test_absent_template_does_not_fabricate_handle(self):
  self.templates=[];self.assertEqual(self.run_links(),[])
 def test_template_without_driver_retains_unknown(self):
  del self.templates[0]['lua_handle'];del self.templates[0]['driver_component_path_id']
  row=self.run_links()[0];self.assertIsNone(row['lua_handle']);self.assertIsNone(row['driver_component_path_id'])
 def test_missing_graph_rejected(self):
  for value in (None,{},[],False):
   with self.subTest(value=value),self.assertRaises(ValueError):template_links(value,self.factories,self.templates)
 def test_duplicate_factories_rejected(self):
  self.factories.append(copy.deepcopy(self.factories[0]))
  with self.assertRaises(ValueError):self.run_links()
 def test_duplicate_factory_name_rejected_even_with_distinct_ids(self):
  self.factories.append({'name':'Accessories','game_object_path_id':100,'component_path_id':101})
  with self.assertRaises(ValueError):self.run_links()
 def test_duplicate_template_id_rejected(self):
  self.templates.append(copy.deepcopy(self.templates[0]))
  with self.assertRaises(ValueError):self.run_links()
 def test_duplicate_template_key_rejected(self):
  row=copy.deepcopy(self.templates[0]);row.update(game_object_path_id=100,component_path_id=101);self.templates.append(row)
  with self.assertRaises(ValueError):self.run_links()
 def test_duplicate_static_key_rejected(self):
  self.keys.append(copy.deepcopy(self.keys[0]))
  with self.assertRaises(ValueError):self.run_links()
 def test_invalid_names_rejected(self):
  for key in ('name','lua_handle'):
   for value in ('',None,'x/y','x\\y','x y','ą','a'*129,False):
    if key=='lua_handle' and value is None:continue
    with self.subTest(key=key,value=value):
     rows=copy.deepcopy(self.templates);rows[0][key]=value
     with self.assertRaises(ValueError):template_links(self.keys,self.factories,rows)
 def test_invalid_path_ids_rejected(self):
  for key in ('game_object_path_id','parent_game_object_path_id','component_path_id','driver_component_path_id'):
   for value in (0,-1,True,1.0,'94',None):
    with self.subTest(key=key,value=value):
     rows=copy.deepcopy(self.templates);rows[0][key]=value
     with self.assertRaises(ValueError):template_links(self.keys,self.factories,rows)
 def test_peek_template_remains_a_distinct_template_kind(self):
  self.templates[0]['template_component_type']='Brix.External.Factories.Templates.PeekTemplate'
  row=self.run_links()[0];self.assertEqual(row['template_component_type'],'Brix.External.Factories.Templates.PeekTemplate');self.assertFalse(row['runtime_asset_resolved'])
 def test_foreign_component_is_not_a_template(self):
  self.templates[0]['template_component_type']='UnityEngine.Rigidbody'
  with self.assertRaises(ValueError):self.run_links()
class TemplateTypeProofTest(unittest.TestCase):
 def rows(self):return [{'type':'Brix.External.Factories.Templates.'+name,'base':'Brix.External.Factories.Templates.FactoryTemplate'} for name in ['CloneTemplate','PeekTemplate']]
 def verify(self,rows):
  import read_reference_template_links as reader
  return reader.verify_template_type_bases(rows)
 def test_both_concrete_types_have_verified_common_base(self):self.assertEqual(self.verify(self.rows()),{row['type'] for row in self.rows()})
 def test_incorrect_or_missing_base_refused(self):
  for base in ('UnityEngine.Object',None,'Brix.External.Factories.Templates.CloneTemplate'):
   rows=self.rows();rows[1]['base']=base
   with self.subTest(base=base),self.assertRaises(ValueError):self.verify(rows)
 def test_missing_duplicate_or_foreign_types_refused(self):
  for rows in (self.rows()[:1],[self.rows()[0],self.rows()[0]],[*self.rows(),{'type':'Foreign','base':'Brix.External.Factories.Templates.FactoryTemplate'}]):
   with self.subTest(rows=rows),self.assertRaises(ValueError):self.verify(rows)
class SceneBindingsTest(unittest.TestCase):
 def setUp(self):
  self.scenes=['Assets/Scenes/SceneMenu.unity',*[f'Assets/Scenes/Factories/{name}Factory.unity' for name in ['Props','Resources','StoneBlocks','TerrainBlocks','WoodBlocks','RopeBridge']]]
 def bind(self,settings=None):
  import read_reference_template_links as reader
  return reader.factory_scene_bindings({'m_Version':'5.6.5f1','scenes':self.scenes} if settings is None else settings)
 def test_all_required_factories_have_actual_scene_indices(self):
  rows=self.bind();self.assertEqual(len(rows),6);self.assertEqual([r['source_level'] for r in rows],[f'level{i}' for i in range(1,7)])
  self.assertEqual([r['factory'] for r in rows],['Accessories','BuildResources','Blocks','Blocks','Blocks','Blocks'])
 def test_inserted_scene_shifts_indices_instead_of_using_fixed_levels(self):
  self.scenes.insert(0,'Assets/Scenes/Intro.unity');self.assertEqual([r['source_level'] for r in self.bind()],[f'level{i}' for i in range(2,8)])
 def test_duplicate_scene_leaf_is_ambiguous(self):
  self.scenes.append('Assets/Alternate/PropsFactory.unity')
  with self.assertRaises(ValueError):self.bind()
 def test_missing_factory_scene_refused(self):
  self.scenes.pop(4)
  with self.assertRaises(ValueError):self.bind()
 def test_unsupported_unity_schema_refused(self):
  for version in ('5.6.4','2026',None,True):
   with self.subTest(version=version),self.assertRaises(ValueError):self.bind({'m_Version':version,'scenes':self.scenes})
 def test_scene_paths_require_inert_local_assets_names(self):
  for value in ('../PropsFactory.unity','Assets/../PropsFactory.unity','C:/PropsFactory.unity','Assets/x\n.unity',5):
   with self.subTest(value=value),self.assertRaises(ValueError):self.bind({'m_Version':'5.6.5f1','scenes':[value,*self.scenes]})
 def test_duplicate_scene_path_refused(self):
  self.scenes.append(self.scenes[0])
  with self.assertRaises(ValueError):self.bind()
 def test_empty_or_nonlist_scene_map_refused(self):
  for scenes in ([],None,{},'Assets/a.unity'):
   with self.subTest(scenes=scenes),self.assertRaises(ValueError):self.bind({'m_Version':'5.6.5f1','scenes':scenes})
if __name__=='__main__':unittest.main()
