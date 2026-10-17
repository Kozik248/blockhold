import importlib.util
from pathlib import Path
import unittest
spec = importlib.util.spec_from_file_location("work_reader",Path(__file__).resolve().parents[1]/"tools/read_reference_work.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

def row(op,value=None,offset=0): return {"op":op,"value":value,"offset":offset}

class WorkReaderTests(unittest.TestCase):
    def work(self):
        return [row("ldarg.0"),row("dup"),row("ldfld","Brix.Game.Components.Recipe::work"),row("ldc.i4.1"),row("sub"),row("stfld","Brix.Game.Components.Recipe::work"),row("ret")]
    def spawn(self):
        return [row("ldarg.0"),row("callvirt","Brix.Engine.Nature.NatureData::get_RootPos"),row("stloc.0"),row("ldloca.s"),row("call","MemberRef::ToVector3"),row("ldc.r4",0.0),row("ldc.r4",0.5),row("ldc.r4",0.0),row("newobj","MemberRef::.ctor"),row("call","MemberRef::op_Addition"),row("ldc.i4.2"),row("ldsfld","Brix.External.Factories.RawResources::RawFiber"),row("ldc.i4.1"),row("call","Brix.Legacy.Garnotte::Nouvelle"),row("ret")]
    def test_work_is_one_unit_not_seconds(self):
        self.assertEqual(m.work_decrement(self.work()),1)
    def test_different_work_operation_rejected(self):
        for index,value in [(4,row("add")),(5,row("stfld","other::work")),(3,row("ldc.i4.2"))]:
            data=self.work();data[index]=value
            with self.assertRaises(ValueError): m.work_decrement(data)
    def test_plant_factory_arguments_verified(self):
        self.assertEqual(m.plant_spawn(self.spawn(),["position","qte","assetKey","naturelle"]),{"factory_resource":"RawFiber","quantity":2,"natural":True})
        with self.assertRaises(ValueError): m.plant_spawn(self.spawn(),["position","other","assetKey","naturelle"])
    def test_invalid_spawn_rejected(self):
        for index,value in [(0,row("ldc.i4.0")),(1,row("ldsfld","other::RawFiber")),(2,row("ldc.i4.0")),(3,row("call","other::Nouvelle"))]:
            data=self.spawn();data[index+10]=value
            with self.assertRaises(ValueError): m.plant_spawn(data,["position","qte","assetKey","naturelle"])
    def test_spawn_cannot_hide_extra_side_effects(self):
        data=self.spawn();data.insert(0,row("call","other::Spawn"))
        with self.assertRaises(ValueError): m.plant_spawn(data,["position","qte","assetKey","naturelle"])
    def test_getter_must_be_constant(self):
        self.assertEqual(m.constant_getter([row("ldc.i4.1"),row("ret")]),1)
        with self.assertRaises(ValueError): m.constant_getter([row("call","other"),row("ret")])
    def dispatch(self):
        return [row("ldarg.0"),row("callvirt","Brix.Engine.Nature.NatureData::get_Type"),row("stloc.0"),row("ldloc.0"),row("switch",[20,30]),row("ldc.i4.0",offset=20),row("ret",offset=21),row("ldc.i4.2",offset=30),row("ret",offset=31)]
    def test_quantity_uses_explicit_type_branch(self):
        self.assertEqual(m.expected_quantity(self.dispatch(),1),2)
        with self.assertRaises(ValueError): m.expected_quantity(self.dispatch(),2)
    def test_quantity_cannot_guess_unknown_paths(self):
        data=self.dispatch();data[-1]=row("call","other",offset=31)
        with self.assertRaises(ValueError): m.expected_quantity(data,1)
        data=self.dispatch();data[4]["value"][1]=99
        with self.assertRaises(ValueError): m.expected_quantity(data,1)

    def timing(self):
        return [row("ldarg.0"),row("ldfld","Brix.Game.AI.Labor::animationEventBoard"),row("ldfld","Brix.Game.AI.Behaviors.AnimationEventBoard::OnEvent"),row("call","MemberRef::WaitForCondition"),row("ldc.i4",2000),row("call","MemberRef::Milliseconds"),row("call","MemberRef::Fail"),row("ret")]
    def test_animation_timeout_is_not_recipe_duration(self):
        result=m.animation_timing_guard(self.timing())
        self.assertEqual(result["timeout_guard_milliseconds"],2000)
        self.assertIsNone(result["elapsed_recipe_seconds"])
    def test_unknown_animation_wait_is_rejected(self):
        for index,replacement in [(2,row("ldfld","other::OnEvent")),(4,row("ldc.i4",0)),(6,row("call","other::Continue"))]:
            rows=self.timing();rows[index]=replacement
            with self.assertRaises(ValueError):m.animation_timing_guard(rows)

    def test_boolean_cil_integer_rejected(self):
        with self.assertRaises(ValueError): m.integer(row("ldc.i4",True))

if __name__ == "__main__": unittest.main()
