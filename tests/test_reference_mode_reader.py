from pathlib import Path
import sys,unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_modes as m

class ModeReaderTests(unittest.TestCase):
    def test_trailing_commas_are_removed_outside_strings_only(self):
        self.assertEqual(m.json_with_trailing_commas('{"value":"x,}","list":[1,2,],}'),{"value":"x,}","list":[1,2]})
    def test_escaped_strings_survive(self):
        self.assertEqual(m.json_with_trailing_commas('{"x":"a\\\"b,}",}')['x'],'a"b,}')
    def test_duplicate_and_nonfinite_json_rejected(self):
        for text in ['{"x":1,"x":2}','{"x":NaN}','[]']:
            with self.assertRaises(ValueError):m.json_with_trailing_commas(text)
    def test_literal_lua_settings_preserve_types_and_null(self):
        text='sv_Settings = {\n cap=15, -- info\n enabled=true,\n ratio=0.7,\n color=nil\n}'
        self.assertEqual(m.literal_settings(text),{"cap":15,"enabled":True,"ratio":0.7,"color":None})
    def test_dynamic_or_duplicate_lua_setting_rejected(self):
        for text in ['sv_Settings={\n a=getValue(),\n}','sv_Settings={\n a=1,\n a=2\n}']:
            with self.assertRaises(ValueError):m.literal_settings(text)
    def test_preset_scope_and_types_verified(self):
        data,meta=m.preset_settings('{"__PRESET_GAMEMODE":"invasion","__ASSETVERSION":1,"waveDuration":600,}',"invasion")
        self.assertEqual(data,{"waveDuration":600})
        self.assertIsNone(meta['__PRESET_ISDEFAULT'])
        for text in ['{"__PRESET_GAMEMODE":"conquest","__ASSETVERSION":1}', '{"__PRESET_GAMEMODE":"invasion","__ASSETVERSION":1,"x":1e999}']:
            with self.assertRaises(ValueError):m.preset_settings(text,'invasion')
    def test_character_budget_is_not_health(self):
        text='Characters={\n Minitron={ Ref=fy_Minitron, Cost=1.5 },\n}'
        self.assertEqual(m.character_costs(text),[{"character":"Minitron","factory":"fy_Minitron","raid_budget_cost":1.5}])
    def test_character_cost_must_have_factory(self):
        with self.assertRaises(ValueError):m.character_costs('Characters={\n Minitron={Cost=3},\n}')

if __name__=='__main__':unittest.main()
