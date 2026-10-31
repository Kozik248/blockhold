import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_brush_highlight as r
def rows(name):
 result=[{'op':op,'value':value,'offset':11+i*7,**({'signature':sig} if sig is not None else {})} for i,(op,value,sig) in enumerate(r.SHAPES[name])]
 for row in result:
  if r.branch(row['op']):row['value']=result[row['value']]['offset']
 return result
class BrushHighlightTests(unittest.TestCase):
 def test_seven_complete_consumers(self):
  self.assertEqual(len(r.SHAPES),7)
  for name in r.SHAPES:self.assertIn('scope',r.verify_flow(rows(name),name))
 def test_every_opcode_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_every_operand_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['value']='different'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_call_signatures_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if 'signature' not in row:continue
    bad=rows(name);bad[i]['signature']='200001'
    if row['signature']=='200001':bad[i]['signature']='000001'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_control_flow_entries_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if not r.branch(row['op']):continue
    bad=rows(name);bad[i]['value']=bad[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_offsets_and_flow_length_checked(self):
  for name in r.SHAPES:
   original=rows(name)
   for bad in [original[:-1],original+[{'op':'ret','value':None,'offset':99999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
   for value in [-1,True,original[0]['offset']]:
    bad=rows(name);bad[1]['offset']=value
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_float32_half_factor_cannot_be_retyped(self):
  for name in [r.G+'::get_Size',r.G+'::set_Size']:
   i=next(i for i,row in enumerate(rows(name)) if row['op']=='ldc.r4')
   for value in [2,True,0.5,float('nan'),float('inf')]:
    bad=rows(name);bad[i]['value']=value
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_numeric_parameter_name_not_shader_geometry(self):
  self.assertFalse(r.verify_flow(rows(r.H+'::set_Size'),r.H+'::set_Size')['world_space_extent_proven']);self.assertFalse(r.verify_flow(rows(r.G+'::set_Size'),r.G+'::set_Size')['shader_interpretation_proven'])
  name='Brix.Input.WorldEditor.BrushComponent::UpdateBrushHighlight';self.assertFalse(r.verify_flow(rows(name),name)['size_assignment_conditional_on_active'])
 def test_color_sources_not_literal_appearance(self):
  for owner,field in [('GrassBrush','DefaultBrushColor'),('RemoveGrassBrush','DefaultRemoverColor')]:
   name='Brix.Input.WorldEditor.'+owner+'::UpdateBrushHighlight';d=r.verify_flow(rows(name),name);self.assertEqual(d['selected_color_field'],r.H+'::'+field);self.assertFalse(d['literal_color_or_biome_appearance_proven'])
 def test_field_kinds_types_and_storage_checked(self):
  self.assertTrue(r.verify_fields(copy.deepcopy(r.FIELDS))['single_size_storage'])
  for name in r.FIELDS:
   for key,value in [('type','Unknown'),('kind','Unknown'),('static',not r.FIELDS[name]['static']),('static',1)]:
    bad=copy.deepcopy(r.FIELDS);bad[name][key]=value
    with self.assertRaises(ValueError):r.verify_fields(bad)
 def test_missing_or_added_interpreted_field_rejected(self):
  bad=copy.deepcopy(r.FIELDS);bad.pop(next(iter(bad)))
  with self.assertRaises(ValueError):r.verify_fields(bad)
  bad=copy.deepcopy(r.FIELDS);bad['Other']={}
  with self.assertRaises(ValueError):r.verify_fields(bad)
 def test_scalar_and_class_signature_semantics(self):
  self.assertEqual(r.field_signature(bytes([6,12]),lambda _:None),{'kind':'primitive','type':'System.Single'})
  self.assertEqual(r.field_signature(bytes([6,2]),lambda _:None),{'kind':'primitive','type':'System.Boolean'})
  for kind,label in [(17,'value'),(18,'class')]:self.assertEqual(r.field_signature(bytes([6,kind,5]),lambda token:'UnityEngine.Color' if token==5 else None),{'kind':label,'type':'UnityEngine.Color'})
 def test_unsupported_or_noncanonical_signatures_rejected(self):
  for value in [None,'060c',b'',bytes([7,12]),bytes([6,8]),bytes([6,12,0]),bytes([6,18]),bytes([6,18,0]),bytes([6,18,7]),bytes([6,18,5,0]),bytes([6,18,128,5])]:
   with self.assertRaises(ValueError):r.field_signature(value,lambda _:r.H)
  for bad in [None,'',1]:
   with self.assertRaises(ValueError):r.field_signature(bytes([6,18,5]),lambda _:bad)
 def test_unknown_flow_and_color_fallback_rejected(self):
  with self.assertRaises(ValueError):r.verify_flow(rows(r.H+'::get_Size'),'unknown')
  name='Brix.Input.WorldEditor.GrassBrush::UpdateBrushHighlight';bad=rows(name);i=next(i for i,row in enumerate(bad) if row.get('value')==r.H+'::DefaultBrushColor');bad[i]['value']=r.H+'::DesertBrushColor'
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
if __name__=='__main__':unittest.main()
