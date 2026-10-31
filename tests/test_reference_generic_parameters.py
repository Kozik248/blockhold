import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from read_reference_combat_timing import generic_parameter_name
class GenericParameterTypeTests(unittest.TestCase):
 def test_var_and_mvar_remain_distinct(self):
  self.assertEqual(generic_parameter_name(bytes([0x13,1])),'!1');self.assertEqual(generic_parameter_name(bytes([0x1e,1])),'!!1')
 def test_canonical_index_widths(self):
  for prefix in [0x13,0x1e]:
   for encoded,value in [(bytes([0]),0),(bytes([127]),127),(bytes([0x80,128]),128),(bytes([0xbf,255]),16383),(bytes([0xc0,0,64,0]),16384),(bytes([0xc0,0,255,255]),65535)]:self.assertTrue(generic_parameter_name(bytes([prefix])+encoded).endswith(str(value)))
 def test_truncation_or_trailing_bytes_rejected(self):
  for data in [bytes([0x1e]),bytes([0x1e,0x80]),bytes([0x1e,0xc0,0,64]),bytes([0x1e,1,0]),bytes([0x13,0x80,128,0])]:
   with self.assertRaises(ValueError):generic_parameter_name(data)
 def test_noncanonical_compression_rejected(self):
  for data in [bytes([0x1e,0x80,1]),bytes([0x13,0xc0,0,0,1]),bytes([0x1e,0xe0]),bytes([0x13,0xff,0,0,0])]:
   with self.assertRaises(ValueError):generic_parameter_name(data)
 def test_metadata_position_domain_checked(self):
  with self.assertRaises(ValueError):generic_parameter_name(bytes([0x1e,0xc0,1,0,0]))
 def test_concrete_types_and_retyped_payloads_rejected(self):
  for data in [None,'1e01',bytearray([0x1e,1]),bytes([0x12,1]),bytes([0x15,1]),bytes([0x11,1])]:
   with self.assertRaises(ValueError):generic_parameter_name(data)
if __name__=='__main__':unittest.main()
