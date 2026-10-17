from pathlib import Path
import sys,unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_bundles as m

def r(op,value=None): return {"op":op,"value":value,"offset":0}
def sample():
    return [r("ldarg.0"),r("ldind.ref"),r("ldc.i4.s",19),r("newobj","MemberRef::.ctor"),r("stloc.2"),r("ldloc.2"),r("ldsfld","Brix.Game.Components.CookBook::Sword"),r("callvirt","MemberRef::Add"),r("ldloc.2"),r("ldsfld","Brix.Game.Components.CookBook::Shield"),r("callvirt","MemberRef::Add"),r("ldloc.2"),r("callvirt","MemberRef::Add"),r("ret")]

class BundleReaderTests(unittest.TestCase):
    def test_explicit_components_keep_order(self):
        self.assertEqual(m.decode_bundles(sample(),{19:"KnightKit"})[0]["components"],["Sword","Shield"])
    def test_missing_bundle_is_not_guessed(self):
        with self.assertRaises(ValueError):m.decode_bundles(sample(),{19:"KnightKit",20:"ArbalistKit"})
    def test_unpublished_or_dynamic_bundle_rejected(self):
        with self.assertRaises(ValueError):m.decode_bundles(sample()[:-3],{19:"KnightKit"})
        rows=sample();rows[7]=r("callvirt","other::Add")
        with self.assertRaises(ValueError):m.decode_bundles(rows,{19:"KnightKit"})
    def test_duplicate_bundle_rejected(self):
        with self.assertRaises(ValueError):m.decode_bundles(sample()+sample(),{19:"KnightKit"})
    def test_station_order_is_preserved(self):
        text="_t:Add(fy_Loom, {\n Recipes={Recipe.FabricPile, Recipe.RopeBallot},\n})"
        self.assertEqual(m.station_menus(text,{"FabricPile","RopeBallot"})[0]["menu_recipes_in_order"],["FabricPile","RopeBallot"])
    def test_dynamic_unknown_or_duplicate_station_rejected(self):
        for text in ["_t:Add(fy_Loom, {\n Recipes={createRecipe()},\n})","_t:Add(fy_Loom, {\n Recipes={Recipe.Unknown},\n})","_t:Add(fy_Loom, {\n Recipes={Recipe.A},\n})"*2]:
            with self.assertRaises(ValueError):m.station_menus(text,{"A"})
    def test_costs_add_without_time_inference(self):
        data={name:{"inputs":[{"lua_resource":"Iron","quantity":quantity}],"outputs":[{"factory_resource":name,"quantity":1}],"work_units":10} for name,quantity in [("Sword",2),("Shield",2),("Helmet",1)]}
        result=m.expand_bundle({"components":["Sword","Shield","Helmet"]},data)
        self.assertEqual(result["inputs_total"],[{"lua_resource":"Iron","quantity":5}])
        self.assertEqual(result["work_units_total"],30)
        self.assertIsNone(result["elapsed_seconds"])
    def test_unknown_component_is_not_synthesized(self):
        with self.assertRaises(ValueError):m.expand_bundle({"components":["Unknown"]},{})

if __name__ == "__main__":unittest.main()
