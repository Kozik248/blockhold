"""Read plant yield and recipe work semantics from metadata, never execute game code."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import sys
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT / ".godot" / "reference-tools"))


def integer(row: dict) -> int:
    op = row["op"]
    if op in ("ldc.i4","ldc.i4.s"):
        if type(row.get("value")) is not int: raise ValueError("Non-integer CIL constant")
        return row["value"]
    suffix = op.removeprefix("ldc.i4.")
    if op.startswith("ldc.i4.") and suffix in ["m1",*map(str,range(9))]:
        return -1 if suffix == "m1" else int(suffix)
    raise ValueError("Expected an integer constant")


def constant_getter(rows: list[dict]) -> int:
    if len(rows) != 2 or rows[1]["op"] != "ret": raise ValueError("Getter is not a constant")
    return integer(rows[0])


def work_decrement(rows: list[dict]) -> int:
    pattern = ["ldarg.0","dup","ldfld","ldc.i4.1","sub","stfld","ret"]
    if [r["op"] for r in rows] != pattern: raise ValueError("Unsupported WorkOn implementation")
    field = rows[2].get("value","")
    if field != "Brix.Game.Components.Recipe::work" or rows[5].get("value") != field:
        raise ValueError("WorkOn modifies a different field")
    return 1


def expected_quantity(rows: list[dict], nature_type: int) -> int:
    prefix = ["ldarg.0","callvirt","stloc.0","ldloc.0","switch"]
    if [r["op"] for r in rows[:5]] != prefix or rows[1].get("value") != "Brix.Engine.Nature.NatureData::get_Type":
        raise ValueError("Unsupported nature quantity dispatch")
    targets = rows[4].get("value")
    if not isinstance(targets,list) or type(nature_type) is not int or not 0 <= nature_type < len(targets):
        raise ValueError("Nature type has no explicit quantity branch")
    targets_at = [i for i,r in enumerate(rows) if r["offset"] == targets[nature_type]]
    if len(targets_at) != 1: raise ValueError("Ambiguous switch destination")
    i = targets_at[0]
    if i + 1 >= len(rows) or rows[i+1]["op"] != "ret": raise ValueError("Quantity branch has side effects")
    result = integer(rows[i])
    if result <= 0: raise ValueError("No positive harvest quantity")
    return result


def plant_spawn(rows: list[dict], parameter_names: list[str]) -> dict:
    if parameter_names != ["position","qte","assetKey","naturelle"]:
        raise ValueError("Unverified resource factory signature")
    prefix = ["ldarg.0","callvirt","stloc.0","ldloca.s","call","ldc.r4","ldc.r4","ldc.r4","newobj","call"]
    if len(rows) != 15 or [r["op"] for r in rows[:10]] != prefix:
        raise ValueError("Unsupported plant spawn path")
    expected_symbols = {1:"Brix.Engine.Nature.NatureData::get_RootPos",4:"MemberRef::ToVector3",8:"MemberRef::.ctor",9:"MemberRef::op_Addition"}
    if any(rows[i].get("value") != value for i,value in expected_symbols.items()):
        raise ValueError("Unsupported plant position calculation")
    if [rows[i].get("value") for i in (5,6,7)] != [0.0,0.5,0.0]:
        raise ValueError("Unsupported plant spawn offset")
    quantity,resource,natural,call,ret = rows[-5:]
    if (resource["op"] != "ldsfld" or resource.get("value") != "Brix.External.Factories.RawResources::RawFiber"
            or call["op"] != "call" or call.get("value") != "Brix.Legacy.Garnotte::Nouvelle" or ret["op"] != "ret"):
        raise ValueError("Unsupported plant resource factory")
    qte = integer(quantity)
    if qte <= 0 or integer(natural) != 1: raise ValueError("Unsupported spawn quantity or natural flag")
    return {"factory_resource":"RawFiber","quantity":qte,"natural":True}


def animation_timing_guard(rows: list[dict]) -> dict:
    if ([row["op"] for row in rows[:3]] != ["ldarg.0","ldfld","ldfld"]
            or rows[1].get("value") != "Brix.Game.AI.Labor::animationEventBoard"
            or rows[2].get("value") != "Brix.Game.AI.Behaviors.AnimationEventBoard::OnEvent"):
        raise ValueError("Unknown animation wait source")
    calls=[str(row.get("value")) for row in rows if row["op"] in ("call","callvirt")]
    if not any(c.endswith("::WaitForCondition") for c in calls) or not any(c.endswith("::Fail") for c in calls):
        raise ValueError("Missing event wait or failure guard")
    waits=[i for i,row in enumerate(rows) if row["op"] in ("call","callvirt") and str(row.get("value")).endswith("::Milliseconds")]
    if len(waits)!=1 or waits[0]==0:raise ValueError("Unknown timeout guard")
    timeout=integer(rows[waits[0]-1])
    if timeout<=0:raise ValueError("Invalid timeout guard")
    return {"wait_source":"animationEventBoard.OnEvent","timeout_guard_milliseconds":timeout,"elapsed_recipe_seconds":None}


def read_reference(installation: Path) -> dict:
    import dnfile
    from dncil.cil.body.reader import read_method_body_from_bytes
    from dncil.clr.token import Token
    assembly = installation / "Castle Story_Data" / "Managed" / "Assembly-CSharp-firstpass.dll"
    pe = dnfile.dnPE(str(assembly))
    owners,methods = {},{}
    for typ in pe.net.mdtables.TypeDef.rows:
        owner = str(typ.TypeNamespace) + "." + str(typ.TypeName)
        for index in [*typ.FieldList,*typ.MethodList]: owners[id(index.row)] = owner
        for index in typ.MethodList:
            key = owner + "::" + str(index.row.Name)
            methods.setdefault(key,[]).append(index.row)
    def resolve(value):
        if not isinstance(value,Token): return value
        if value.table == 43:
            row=pe.net.mdtables.MethodSpec.rows[value.rid-1].Method.row
            return owners.get(id(row),"MemberRef")+"::"+str(row.Name)
        table = {4:"Field",6:"MethodDef",10:"MemberRef"}.get(value.table)
        if table is None: return str(value)
        row = getattr(pe.net.mdtables,table).rows[value.rid-1]
        return owners.get(id(row),table) + "::" + str(row.Name)
    evidence = []
    def method(name: str):
        candidates = methods.get(name,[])
        if len(candidates) != 1 or not candidates[0].Rva: raise ValueError("Expected one installed method: " + name)
        row = candidates[0]
        body = read_method_body_from_bytes(pe.get_data(row.Rva))
        evidence.append({"method":name,"rva":row.Rva})
        return [{"op":ins.opcode.name,"value":resolve(ins.operand),"offset":ins.offset} for ins in body.instructions]
    factory = methods.get("Brix.Legacy.Garnotte::Nouvelle",[])
    if len(factory) != 1 or not factory[0].Flags.mdStatic: raise ValueError("Ambiguous resource factory")
    parameters = [str(p.row.Name) for p in factory[0].ParamList]
    nature_type = constant_getter(method("Brix.Engine.Nature.PlantData::get_Type"))
    expected = expected_quantity(method("Brix.Engine.Nature.NatureData::ExpectedQte"),nature_type)
    spawn = plant_spawn(method("Brix.Engine.Nature.PlantRegistry::SpawnGarnottes"),parameters)
    if expected != spawn["quantity"]: raise ValueError("Plant forecast and physical spawn disagree")
    decrement = work_decrement(method("Brix.Game.Components.Recipe::WorkOn"))
    timing=animation_timing_guard(method("Brix.Game.AI.Nodes.AnimationNodes::WaitForHit"))
    return {"schema_version":1,"origin":"installed_build_static_semantics","runtime_observed":False,
            "source":{"assembly":str(assembly),"sha256":hashlib.sha256(assembly.read_bytes()).hexdigest()},
            "plant_harvest":{"nature_type":nature_type,"expected_quantity":expected,"physical_spawn":spawn,
                             "elapsed_seconds":None,"regrowth_seconds":None},
            "crafting_work":{"work_units_per_WorkOn_invocation":decrement,"elapsed_seconds_per_invocation":None},
            "animation_wait":timing,"evidence":evidence,
            "notes":["No game assemblies were executed.","WorkOn invocations are not elapsed seconds.",
                     "Plant harvest timing, growth rules and runtime overrides remain unmeasured."]}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--installation",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({"plant_harvest":result["plant_harvest"],"crafting_work":result["crafting_work"]}))

if __name__ == "__main__": main()
