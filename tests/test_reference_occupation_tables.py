import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_occupation_tables as reader

def fixture():
 rows=[]
 values=[[1,1,2,2,2,2,2,1,1],[2,3,4,5,6,1],[1,2,3,4,5,6]]
 def add(op,value=None,signature=None):
  d={'op':op,'value':value,'offset':len(rows)+1}
  if signature is not None:d['signature']=signature
  rows.append(d)
 for local,(field,markers) in enumerate(zip(reader.FIELDS,reader.MARKERS)):
  add('newobj',reader.DICT+'::.ctor');add('stloc.'+str(local))
  for marker,value in zip(markers,values[local]):
   add('ldloc.'+str(local));add('ldsfld',reader.ADJECTIF+'::'+marker);add('ldc.i4.'+str(value));add('callvirt',reader.DICT+'::Add','20020113001301')
  add('ldloc.'+str(local));add('stsfld',reader.OWNER+'::'+field)
 add('ret');return rows

def constants():return [dict(name=n,constant_type=8,constant_hex=v.to_bytes(4,'little',signed=True).hex(),literal=True,static=True) for n,v in [('Builder',0),('Arbalist',4)]]

class OccupationTableTests(unittest.TestCase):
 def test_three_separate_literal_domains(self):
  rows=fixture();before=copy.deepcopy(rows);d=reader.tables(rows)
  self.assertEqual([len(d[k]) for k in reader.FIELDS],[9,6,6]);self.assertEqual(rows,before)
  def value(field,marker):return next(x['literal_value'] for x in d[field] if x['tool_category_field']==reader.ADJECTIF+'::'+marker)
  self.assertEqual(value('OccupationsPerTools','crossbowTool'),2);self.assertEqual(value('JobPerTools','crossbowTool'),4);self.assertEqual(value('AnimationArchetypePerTools','crossbowTool'),3)
 def test_truncated_or_extra_code_rejected(self):
  for rows in [fixture()[:-1],fixture()+[dict(op='ret',value=None)]]:
   with self.assertRaises(ValueError):reader.tables(rows)
 def test_foreign_adjective_rejected(self):
  rows=fixture();rows[3]['value']='Other::knightTool'
  with self.assertRaises(ValueError):reader.tables(rows)
 def test_duplicate_marker_rejected(self):
  rows=fixture();rows[7]['value']=rows[3]['value']
  with self.assertRaises(ValueError):reader.tables(rows)
 def test_map_store_cannot_be_swapped(self):
  rows=fixture();rows[39]['value']=reader.OWNER+'::JobPerTools'
  with self.assertRaises(ValueError):reader.tables(rows)
 def test_add_signature_checked(self):
  rows=fixture();rows[5]['signature']='2002010808'
  with self.assertRaises(ValueError):reader.tables(rows)
 def test_literal_cannot_be_computed(self):
  rows=fixture();rows[4]=dict(op='call',value='Other::Compute')
  with self.assertRaises(ValueError):reader.tables(rows)
 def test_local_store_and_load_must_agree(self):
  for index,op in [(1,'stloc.1'),(2,'ldloc.1')]:
   rows=fixture();rows[index]['op']=op
   with self.assertRaises(ValueError):reader.tables(rows)
 def test_closed_literal_range(self):
  rows=fixture();rows[4]['op']='ldc.i4.8'
  with self.assertRaises(ValueError):reader.tables(rows)
 def test_enum_constants_are_signed_int32_metadata(self):
  rows=constants();before=copy.deepcopy(rows);self.assertEqual(reader.enum_constants(rows),{'Builder':0,'Arbalist':4});self.assertEqual(rows,before)
 def test_duplicate_enum_name_or_value_rejected(self):
  for key,value in [('name','Builder'),('constant_hex','00000000')]:
   rows=constants();rows[1][key]=value
   with self.assertRaises(ValueError):reader.enum_constants(rows)
 def test_wrong_enum_metadata_rejected(self):
  for key,value in [('constant_type',True),('constant_type',9),('constant_hex','000000'),('constant_hex','ffffffff'),('literal',False),('static',False),('name','bad name')]:
   rows=constants();rows[1][key]=value
   with self.subTest(key=key),self.assertRaises(ValueError):reader.enum_constants(rows)
 def test_dictionary_generic_types(self):
  resolve=lambda token:{5:reader.DICT,8:reader.KEY_TYPE,12:'Occupation+Type'}[token]
  d=reader.dictionary_signature(bytes.fromhex('06151205021208110c'),resolve)
  self.assertEqual(d,{'key_type':reader.KEY_TYPE,'value_type':'Occupation+Type'})
  self.assertEqual(reader.dictionary_signature(bytes.fromhex('0615120502120808'),resolve)['value_type'],'System.Int32')
 def test_foreign_generic_or_key_type_rejected(self):
  for mapping in [{5:'Other',8:reader.KEY_TYPE,12:'Enum'},{5:reader.DICT,8:'Foreign',12:'Enum'}]:
   with self.assertRaises(ValueError):reader.dictionary_signature(bytes.fromhex('06151205021208110c'),mapping.__getitem__)
 def test_wrong_argument_kinds_or_trailing_bytes_rejected(self):
  resolve=lambda token:{5:reader.DICT,8:reader.KEY_TYPE,12:'Enum'}[token]
  for sig in ['06151205021108110c','06151205021208120c','06151205021208110c00','06151205011208110c','06151205021208']:
   with self.subTest(sig=sig),self.assertRaises(ValueError):reader.dictionary_signature(bytes.fromhex(sig),resolve)
 def test_named_enum_and_category_field_domains(self):
  resolve=lambda token:{8:reader.KEY_TYPE,12:'Occupation+Job'}[token]
  self.assertEqual(reader.named_field_signature(bytes.fromhex('061208'),18,reader.KEY_TYPE,resolve),reader.KEY_TYPE)
  self.assertEqual(reader.named_field_signature(bytes.fromhex('06110c'),17,'Occupation+Job',resolve),'Occupation+Job')
 def test_foreign_enum_field_or_class_kind_rejected(self):
  resolve=lambda token:{8:reader.KEY_TYPE,12:'Occupation+Job'}[token]
  for data,kind,target in [('061208',17,reader.KEY_TYPE),('06110c',17,'Occupation+Type'),('06110c00',17,'Occupation+Job')]:
   with self.subTest(data=data),self.assertRaises(ValueError):reader.named_field_signature(bytes.fromhex(data),kind,target,resolve)
 def test_tool_category_singleton_has_verified_base(self):
  d=reader.category_definition('crossbowTool','Brix.Game.AI.CrossbowTool',reader.KEY_TYPE)
  self.assertEqual(d['direct_parent_type'],reader.KEY_TYPE)
 def test_wrong_tool_category_class_or_parent_rejected(self):
  for marker,typ,parent in [('crossbowTool','Brix.Game.AI.ArcherTool',reader.KEY_TYPE),('crossbowTool','Brix.Game.AI.CrossbowTool',reader.ADJECTIF),('unknown','Other',reader.KEY_TYPE)]:
   with self.subTest(marker=marker),self.assertRaises(ValueError):reader.category_definition(marker,typ,parent)
 def test_compressed_integer_boundaries(self):
  for raw,expected in [('7f',127),('8080',128),('bfff',16383),('c0004000',16384)]:self.assertEqual(reader.compressed(bytes.fromhex(raw),0),(expected,len(bytes.fromhex(raw))))
 def test_truncated_noncanonical_or_reserved_compressed_values_rejected(self):
  for raw in ['', '80','8001','c0000001','e0','c001']:
   with self.subTest(raw=raw),self.assertRaises(ValueError):reader.compressed(bytes.fromhex(raw),0)
if __name__=='__main__':unittest.main()
