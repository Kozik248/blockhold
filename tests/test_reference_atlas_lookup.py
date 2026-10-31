import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_atlas_lookup as r
def rows(name):
 result=[{'op':op,'value':value,'offset':17+i*9,**attrs} for i,(op,value,attrs) in enumerate(r.SHAPES[name])]
 for row in result:
  if r.branch(row['op']):row['value']=result[row['value']]['offset']
 return result
class AtlasLookupTests(unittest.TestCase):
 def test_fifteen_complete_paths(self):
  self.assertEqual(len(r.SHAPES),15)
  for name in r.SHAPES:self.assertIn('scope',r.verify_flow(rows(name),name))
 def test_each_opcode_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_each_operand_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['value']='changed'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_signatures_generic_arguments_and_delegate_targets_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    for key in set(row)-{'op','value','offset'}:
     bad=rows(name);bad[i][key]='changed'
     with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_extra_metadata_or_missing_call_attribute_rejected(self):
  name=r.A+'::GetEntry';bad=rows(name);bad[0]['invented']='x'
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
  bad=rows(name);i=next(i for i,row in enumerate(bad) if 'generic_signature' in row);bad[i].pop('generic_signature')
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_all_branch_entries_and_lengths_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if not r.branch(row['op']):continue
    bad=rows(name);bad[i]['value']=bad[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
   for bad in [rows(name)[:-1],rows(name)+[{'op':'ret','value':None,'offset':99999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_offsets_are_strict_metadata(self):
  name=r.A+'::Init'
  for value in [-1,True,17]:
   bad=rows(name);bad[1]['offset']=value
   with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_method_generic_missing_value_not_type_generic(self):
  name='.Donnees::GetValueOrDefault';bad=rows(name);i=next(i for i,row in enumerate(bad) if row['op']=='initobj');self.assertEqual(bad[i]['value'],'!!1');bad[i]['value']='!1'
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_cache_and_registration_scopes_distinguished(self):
  self.assertFalse(r.verify_flow(rows(r.A+'::Clear'),r.A+'::Clear')['conversion_cache_cleared']);self.assertTrue(r.verify_flow(rows(r.A+'::Init'),r.A+'::Init')['conversion_cache_built_only_when_null']);self.assertEqual(r.verify_flow(rows(r.AC+'::Init'),r.AC+'::Init')['flow'],'Assign static dicoAtlas[atlas.name] = atlas.')
 def test_declarations_storage_types_and_nested_parent_checked(self):
  d=copy.deepcopy(r.DECLARATIONS);self.assertEqual(r.verify_declarations(d)['selected_fields'],22)
  for key in d['fields']:
   for sub,value in [('signature','06ff'),('type',{'kind':'primitive','type':'System.Boolean'}),('static',not d['fields'][key]['static']),('static',1)]:
    bad=copy.deepcopy(d);bad['fields'][key][sub]=value
    if bad==d:continue
    with self.assertRaises(ValueError):r.verify_declarations(bad)
  bad=copy.deepcopy(d);bad['closure_parent']='Other'
  with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_missing_declaration_or_changed_base_rejected(self):
  bad=copy.deepcopy(r.DECLARATIONS);bad['fields'].pop(next(iter(bad['fields'])))
  with self.assertRaises(ValueError):r.verify_declarations(bad)
  bad=copy.deepcopy(r.DECLARATIONS);bad['bases'][r.E]='System.ValueType'
  with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_field_signature_primitives_arrays_and_generics(self):
  self.assertEqual(r.field_type(bytes([6,8]),lambda _:None),{'kind':'primitive','type':'System.Int32'})
  self.assertEqual(r.field_type(bytes([6,29,18,5]),lambda _:r.E),{'kind':'array','element':{'kind':'class','type':r.E}})
  d=r.field_type(bytes([6,21,18,5,2,8,18,9]),lambda token:'System.Collections.Generic.Dictionary`2' if token==5 else r.E);self.assertEqual(d['definition']['type'],'System.Collections.Generic.Dictionary`2');self.assertEqual(d['arguments'][1]['type'],r.E)
 def test_invalid_field_signature_domains_and_depth(self):
  for data in [None,'0608',b'',bytes([6]),bytes([7,8]),bytes([6,8,0]),bytes([6,18,0]),bytes([6,18,7]),bytes([6,21,8,1,8]),bytes([6,21,18,5,0]),bytes([6,29,29,29,29,29,29,8])]:
   with self.assertRaises(ValueError):r.field_type(data,lambda _:r.E)
 def test_instantiation_arity_and_trailing_checked(self):
  d=r.instantiation(bytes([10,2,8,18,5]),lambda _:r.E);self.assertEqual(d[1],{'kind':'class','type':r.E})
  for data in [None,bytes([10,0,8]),bytes([10,17,8]),bytes([10,2,8]),bytes([10,1,8,0]),bytes([10,1,19,0]),bytes([11,1,8])]:
   with self.assertRaises(ValueError):r.instantiation(data,lambda _:r.E)
 def test_lookup_null_default_requires_concrete_reference_entry(self):
  integer={'kind':'primitive','type':'System.Int32'};d={'lookup':[integer,{'kind':'class','type':r.E}],'conversions':[{'kind':'class','type':r.C},integer,integer]};self.assertTrue(r.verify_instantiations(d)['missing_value_default_is_reference_null'])
  for value in [integer,{'kind':'value','type':r.E},{'kind':'class','type':'Other'}]:
   bad=copy.deepcopy(d);bad['lookup'][1]=value
   with self.assertRaises(ValueError):r.verify_instantiations(bad)
 def test_conversion_generic_key_value_not_swapped(self):
  integer={'kind':'primitive','type':'System.Int32'};d={'lookup':[integer,{'kind':'class','type':r.E}],'conversions':[{'kind':'class','type':r.C},integer,integer]};d['conversions'][1]={'kind':'class','type':r.E}
  with self.assertRaises(ValueError):r.verify_instantiations(d)
 def test_disabled_transition_and_special_keep_explicit_one_call(self):
  for name in [r.A+'::GetUvTransition',r.A+'::GetUvSpecial']:
   bad=rows(name);i=next(i for i,row in enumerate(bad) if row.get('value')=='UnityEngine.Vector2::get_one');bad[i]['value']='UnityEngine.Vector2::get_zero'
   with self.assertRaises(ValueError):r.verify_flow(bad,name)
if __name__=='__main__':unittest.main()
