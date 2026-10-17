from pathlib import Path
import sys,unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_characters as m

class CharacterReaderTests(unittest.TestCase):
    def components(self):
        return {m.DRIVER:{"Handle":"fy_Bricktron"},m.DAMAGE:{"_maxHP":350.0,"_hp":3.0,"_regenPerSecond":4.0,"_delayBeforeRegenPops":12.0,"_maxStamina":100.0,"StaminaRegenPerSecond":10.0},m.MOVEMENT:{"States":{"Movement":{"Walking":{"WalkSpeedMperS":4.0},"Running":{"RunSpeedMperS":6.0}}},"NoRun":0},m.PROFESSIONS['Bricktron']:{"BaseAggroRange":15.0,"AttackCooldown":75,"AttackCooldownRandomness":0}}
    def test_serialized_values_do_not_become_runtime_claims(self):
        r=m.character_summary('Bricktron',self.components())
        self.assertEqual(r['serialized_damage_receiver']['_maxHP'],350)
        self.assertEqual(r['serialized_damage_receiver']['_hp'],3)
        self.assertIsNone(r['effective_runtime_max_hp'])
        self.assertIsNone(r['attack_cooldown_seconds'])
    def test_wrong_factory_rejected(self):
        data=self.components();data[m.DRIVER]['Handle']='fy_Other'
        with self.assertRaises(ValueError):m.character_summary('Bricktron',data)
    def test_missing_component_rejected(self):
        data=self.components();del data[m.DAMAGE]
        with self.assertRaises(ValueError):m.character_summary('Bricktron',data)
    def test_invalid_stats_rejected(self):
        for bad in [True,'350',-1,float('nan'),float('inf')]:
            data=self.components();data[m.DAMAGE]['_maxHP']=bad
            with self.assertRaises(ValueError):m.character_summary('Bricktron',data)
    def test_no_run_flag_is_validated(self):
        data=self.components();data[m.MOVEMENT]['NoRun']=2
        with self.assertRaises(ValueError):m.character_summary('Bricktron',data)
    def test_header_mismatch_catches_alignment_error(self):
        h={"m_GameObject":{"m_FileID":0,"m_PathID":62},"m_Enabled":1,"m_Script":{"m_FileID":1,"m_PathID":2102},"m_Name":""}
        m.validate_header(h,h.copy())
        corrupt={**h,"m_Script":{"m_FileID":16777216,"m_PathID":35265708032}}
        with self.assertRaises(ValueError):m.validate_header(h,corrupt)
    def test_missing_header_field_rejected(self):
        with self.assertRaises(ValueError):m.validate_header({}, {})

if __name__=='__main__':unittest.main()
