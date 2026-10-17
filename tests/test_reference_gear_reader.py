from pathlib import Path
import sys,unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_gear as m

class GearReaderTests(unittest.TestCase):
    def projectile(self):
        return {m.DRIVER:{'Handle':'fy_BowProp'},m.PROJECTILE:{'Power':120.0,'PreferredAngle':45.0,'MinRange':0.5,'MaxRange':30.0,'AmmoCount':9999999,'StaminaCost':0,'ammoAssetKey':{'Factory':'Test','Name':'Arrow'}}}
    def test_projectile_fields_are_not_damage_or_enabled_claims(self):
        r=m.gear_summary('fy_BowProp',self.projectile())
        self.assertEqual(r['serialized_projectile']['Power'],120)
        self.assertIsNone(r['effective_damage'])
        self.assertIsNone(r['runtime_projectile_enabled'])
    def test_melee_range_and_flag_preserved(self):
        r=m.gear_summary('fy_SwordProp',{m.DRIVER:{'Handle':'fy_SwordProp'},m.MELEE:{'Range':2,'CanStrike':1}})
        self.assertEqual(r['serialized_melee'],{'Range':2,'CanStrike':True})
    def test_unknown_or_mismatched_factory_rejected(self):
        for handle in ['fy_Unknown','fy_SwordProp']:
            with self.assertRaises(ValueError):m.gear_summary(handle,self.projectile())
    def test_range_and_ammo_validated(self):
        for key,value in [('MinRange',31),('AmmoCount',-1),('AmmoCount',2.5)]:
            data=self.projectile();data[m.PROJECTILE][key]=value
            with self.assertRaises(ValueError):m.gear_summary('fy_BowProp',data)
    def test_invalid_number_rejected(self):
        for value in [True,float('nan'),float('inf')]:
            data=self.projectile();data[m.PROJECTILE]['Power']=value
            with self.assertRaises(ValueError):m.gear_summary('fy_BowProp',data)
    def test_missing_ammo_asset_rejected(self):
        data=self.projectile();data[m.PROJECTILE]['ammoAssetKey']['Name']=''
        with self.assertRaises(ValueError):m.gear_summary('fy_BowProp',data)
    def test_generic_armor_template_supported_without_weapon(self):
        r=m.gear_summary('fy_ShieldProp',{m.DRIVER:{'Handle':'fy_ShieldProp'},m.TOOL:{'archetype':64}})
        self.assertEqual(r['serialized_tool_archetype'],64)
        self.assertNotIn('serialized_melee',r)
    def test_missing_equipment_component_rejected(self):
        with self.assertRaises(ValueError):m.gear_summary('fy_ShieldProp',{m.DRIVER:{'Handle':'fy_ShieldProp'}})

    def test_extended_caster_is_explicit_and_retains_unknown_effect_damage(self):
        data=self.projectile();data[m.DRIVER]['Handle']='fy_ArtificerWeapon'
        data[m.PROJECTILE]['ammoAssetKey']['Name']='ArtificerShot'
        with self.assertRaises(ValueError):m.gear_summary('fy_ArtificerWeapon',data)
        result=m.gear_summary('fy_ArtificerWeapon',data,('fy_ArtificerWeapon',))
        self.assertEqual(result['serialized_projectile']['ammo_asset_key']['Name'],'ArtificerShot')
        self.assertIsNone(result['effective_damage'])
    def test_extended_nonweapon_equipment_keeps_raw_archetype(self):
        data={m.DRIVER:{'Handle':'fy_AlchemistHat'},m.TOOL:{'archetype':32}}
        result=m.gear_summary('fy_AlchemistHat',data,('fy_AlchemistHat',))
        self.assertEqual(result['serialized_tool_archetype'],32)
        self.assertNotIn('serialized_projectile',result)

if __name__=='__main__':unittest.main()
