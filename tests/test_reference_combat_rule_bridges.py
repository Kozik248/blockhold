import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_combat_rule_bridges as r

def body(name='ArrowSpeedMultiplier',setter=False):
 f=r.OWNER+'::<'+name+'>k__BackingField'
 return [dict(offset=i*5+1,op=op,value=v) for i,(op,v) in enumerate([('ldarg.0',None),('stsfld',f),('ret',None)] if setter else [('ldsfld',f),('ret',None)])]
def metadata():
 methods=[];fields=[]
 for i,(name,kind) in enumerate(r.PROPERTIES.items()):
  code='0c' if kind=='float32' else '02'
  for prefix,sig in [('get_','0000'+code),('set_','000101'+code)]:methods.append(dict(name=r.OWNER+'::'+prefix+name,rva=100+i*10+(prefix=='set_'),signature=sig,static=True,virtual=False))
  fields.append(dict(property=name,name=r.OWNER+'::<'+name+'>k__BackingField',signature='06'+code,static=True,literal=False,init_only=False))
 return methods,fields
class RuleBridges(unittest.TestCase):
 def test_each_typed_pair_is_mutable_not_a_default_value(self):
  for name in r.PROPERTIES:
   for setter in [False,True]:
    rows=body(name,setter);old=copy.deepcopy(rows);d=r.bridge(rows,name,setter);self.assertEqual(rows,old);self.assertIsNone(d['effective_runtime_value']);self.assertIsNone(d['units']);self.assertEqual(d['declared_kind'],r.PROPERTIES[name])
 def test_sibling_rule_cannot_be_misattributed(self):
  for setter in [False,True]:
   with self.assertRaises(ValueError):r.bridge(body('ArrowDamageMultiplier',setter),'ArrowSpeedMultiplier',setter)
 def test_extra_validation_or_effect_cannot_be_ignored(self):
  for setter in [False,True]:
   for rows in [body(setter=setter)[:-1],body(setter=setter)+[dict(offset=99,op='call',value='Other')]]:
    with self.assertRaises(ValueError):r.bridge(rows,'ArrowSpeedMultiplier',setter)
 def test_instance_field_wrong_argument_and_missing_return_rejected(self):
  for i,key,v in [(0,'op','ldarg.1'),(1,'op','stfld'),(2,'op','nop')]:
   rows=body(setter=True);rows[i][key]=v
   with self.assertRaises(ValueError):r.bridge(rows,'ArrowSpeedMultiplier',True)
 def test_unknown_property_and_invalid_offsets_rejected(self):
  with self.assertRaises(ValueError):r.bridge(body(),'Other')
  rows=body();rows[1]['offset']=rows[0]['offset']
  with self.assertRaises(ValueError):r.bridge(rows,'ArrowSpeedMultiplier')
 def test_independent_declared_fields_and_method_signatures(self):
  methods,fields=metadata();m,f=r.validate_metadata(methods,fields);self.assertEqual((len(m),len(f)),(22,11));self.assertEqual(f['UseMagicArrows']['signature'],'0602')
 def test_missing_and_duplicate_declarations_rejected(self):
  methods,fields=metadata()
  for mm,ff in [(methods[:-1],fields),(methods[:-1]+[methods[0]],fields),(methods,fields[:-1]),(methods,fields[:-1]+[fields[0]])]:
   with self.assertRaises(ValueError):r.validate_metadata(mm,ff)
 def test_nonstatic_virtual_or_differently_typed_accessor_rejected(self):
  for key,value in [('static',False),('static',1),('virtual',True),('signature','000002'),('rva',True)]:
   methods,fields=metadata();methods[0][key]=value
   with self.assertRaises(ValueError):r.validate_metadata(methods,fields)
 def test_backing_field_must_match_type_and_be_mutable(self):
  for key,value in [('static',False),('literal',True),('init_only',True),('signature','0602'),('name',r.OWNER+'::<Other>k__BackingField')]:
   methods,fields=metadata();fields[0][key]=value
   with self.assertRaises(ValueError):r.validate_metadata(methods,fields)
if __name__=='__main__':unittest.main()
