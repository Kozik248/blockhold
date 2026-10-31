import sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_editor_biomes as r

def metadata(kind):
 keys=r.TERRAIN if kind=='Terrain' else list(range(1,7))
 return r.HEADER+'\n'+ '\n'.join('_t.Add(%s, { Name = ||"##fixture_%s", Icon = ||IconKeys._Fixture:Get64() })' % (key,index) for index,key in enumerate(keys))+'\nreturn _t'
def flow(kind):
 function='GetAppropriateTerrain' if kind=='Terrain' else 'GetAppropriatePlants';dest='_terrainMeta' if kind=='Terrain' else '_plantMeta'
 return 'local '+function+' = function() '+''.join(('if' if i==0 else 'elseif')+' GetBiomeName() == "'+biome+'" then return Meta.'+prefix+kind+'Type ' for i,(biome,prefix) in enumerate(r.BIOMES.items()))+'end end\nlocal '+dest+' = '+function+'()'
class EditorBiomeTests(unittest.TestCase):
 def test_literal_terrain_keys_are_symbols_not_invented_integers(self):self.assertEqual([x['key'] for x in r.palette(metadata('Terrain'),'Terrain')],r.TERRAIN)
 def test_literal_plant_slots(self):self.assertEqual([x['key'] for x in r.palette(metadata('Plant'),'Plant')],list(range(1,7)))
 def test_dispatch_routes_green_to_summer_metadata(self):
  for kind in ['Terrain','Plant']:
   self.assertEqual(r.dispatch(flow(kind),kind),{b:p+kind+'Type' for b,p in r.BIOMES.items()})
 def test_missing_or_duplicate_rows_reject(self):
  text=metadata('Terrain');row=text.splitlines()[1]
  for bad in [text.replace(row,''),text.replace(row,row+'\n'+row)]:
   with self.assertRaises(ValueError):r.palette(bad,'Terrain')
 def test_reordered_enum_rows_reject(self):
  text=metadata('Terrain').replace('TerrainType.Grass','TerrainType.Z').replace('TerrainType.Snow','TerrainType.Grass').replace('TerrainType.Z','TerrainType.Snow')
  with self.assertRaises(ValueError):r.palette(text,'Terrain')
 def test_dynamic_row_expressions_reject(self):
  for bad in [metadata('Plant').replace('_t.Add(1,','_t.Add(GetType(),'),metadata('Plant').replace('||"##fixture_0"','GetName()'),metadata('Plant').replace(':Get64()',':Get128()')]:
   with self.assertRaises(ValueError):r.palette(bad,'Plant')
 def test_extra_executable_palette_content_rejects(self):
  for extra in ['error("execute")','os.execute("command")','_t.Other = true']:
   with self.assertRaises(ValueError):r.palette(metadata('Terrain')+'\n'+extra,'Terrain')
 def test_unknown_or_redirected_biome_rejects(self):
  for bad in [flow('Terrain').replace('"Winter"','"Alien"'),flow('Terrain').replace('Meta.WinterTerrainType','Meta.SummerTerrainType')]:
   with self.assertRaises(ValueError):r.dispatch(bad,'Terrain')
 def test_mutated_dispatch_call_or_side_effect_rejects(self):
  for bad in [flow('Plant').replace('GetBiomeName()','OtherBiome()'),flow('Plant').replace('return Meta.SummerPlantType','error("x"); return Meta.SummerPlantType')]:
   with self.assertRaises(ValueError):r.dispatch(bad,'Plant')
 def test_duplicate_dispatch_rejects(self):
  with self.assertRaises(ValueError):r.dispatch(flow('Terrain')+'\n'+flow('Terrain'),'Terrain')
 def test_input_bounds_reject(self):
  for value in [None,42,'x'*65537]:
   with self.assertRaises(ValueError):r.palette(value,'Terrain')
if __name__=='__main__':unittest.main()
