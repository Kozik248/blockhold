"""Read station menus and explicit equipment bundles without executing CIL or Lua."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT / "tools"))
sys.path.insert(0,str(ROOT / ".godot" / "reference-tools"))
from read_reference_recipes import read_defaults
from read_reference_work import integer


def decode_bundles(rows: list[dict], enum_names: dict[int,str]) -> list[dict]:
    expected = {name for name in enum_names.values() if name.endswith("Kit")}
    found = {}
    prefix = ["ldarg.0","ldind.ref"]
    for i in range(len(rows)-4):
        if [r["op"] for r in rows[i:i+2]] != prefix: continue
        if rows[i+3]["op"] != "newobj" or rows[i+4]["op"] != "stloc.2": continue
        kit_id = integer(rows[i+2])
        name = enum_names.get(kit_id)
        if name not in expected: raise ValueError("Unrecognized equipment bundle")
        if name in found: raise ValueError("Duplicate equipment bundle")
        j,components = i+5,[]
        while j+2 < len(rows) and [r["op"] for r in rows[j:j+3]] == ["ldloc.2","ldsfld","callvirt"]:
            field = rows[j+1].get("value","")
            if not field.startswith("Brix.Game.Components.CookBook::") or rows[j+2].get("value") != "MemberRef::Add":
                raise ValueError("Unrecognized bundle component")
            components.append(field.split("::")[-1]);j+=3
        if (not components or j+1 >= len(rows) or rows[j]["op"] != "ldloc.2"
                or rows[j+1]["op"] != "callvirt" or rows[j+1].get("value") != "MemberRef::Add"):
            raise ValueError("Bundle was not explicitly published")
        found[name] = {"name":name,"enum_value":kit_id,"components":components,"il_start":rows[i]["offset"],"il_end":rows[j+1]["offset"]}
    if set(found) != expected: raise ValueError("Missing explicit equipment bundles")
    return list(found.values())


def station_menus(text: str, known_recipes: set[str]) -> list[dict]:
    blocks = re.findall(r"_t:Add\((fy_\w+),\s*\{(.*?)\n\}\)",text,re.S)
    if not blocks or len(blocks) != len(re.findall(r"_t:Add\(fy_",text)):
        raise ValueError("Unsupported station menu syntax")
    stations=[]
    for key,body in blocks:
        lists=re.findall(r"Recipes\s*=\s*\{([^{}]*)\}",body)
        if len(lists)!=1: raise ValueError("Station has no single literal recipe list")
        names=re.findall(r"Recipe\.(\w+)",lists[0])
        residue=re.sub(r"Recipe\.\w+|[\s,]","",lists[0])
        if residue or not names or any(name not in known_recipes for name in names):
            raise ValueError("Unknown or dynamic station recipe")
        if key in [station["station"] for station in stations]: raise ValueError("Duplicate station")
        stations.append({"station":key,"menu_recipes_in_order":names})
    return stations


def expand_bundle(bundle: dict, recipes: dict[str,dict]) -> dict:
    inputs,outputs,work={},[],0
    for name in bundle["components"]:
        if name not in recipes: raise ValueError("Unknown component recipe")
        recipe=recipes[name]
        for item in recipe["inputs"]:
            resource=item.get("lua_resource")
            quantity=item.get("quantity")
            if not resource or type(quantity) is not int or quantity <= 0: raise ValueError("Unverified bundle input")
            inputs[resource]=inputs.get(resource,0)+quantity
        outputs.extend(recipe["outputs"])
        work+=recipe["work_units"]
    return {**bundle,"inputs_total":[{"lua_resource":key,"quantity":value} for key,value in sorted(inputs.items())],
            "output_components":outputs,"work_units_total":work,"elapsed_seconds":None}


def read_reference(installation: Path) -> dict:
    import dnfile
    from dncil.cil.body.reader import read_method_body_from_bytes
    from dncil.clr.token import Token
    direct=read_defaults(installation,True)
    assembly=Path(direct["source"]["assembly"])
    pe=dnfile.dnPE(str(assembly))
    owners,method={},None
    for typ in pe.net.mdtables.TypeDef.rows:
        owner=str(typ.TypeNamespace)+"."+str(typ.TypeName)
        for index in [*typ.FieldList,*typ.MethodList]: owners[id(index.row)]=owner
        if owner == "Brix.Lua.LuaCrafting":
            candidates=[x.row for x in typ.MethodList if str(x.row.Name)=="MapRecipes"]
            if len(candidates)!=1: raise ValueError("Unknown recipe mapping method")
            method=candidates[0]
    if method is None: raise ValueError("No recipe mapping method")
    enum_names={}
    for constant in pe.net.mdtables.Constant.rows:
        field=constant.Parent.row
        if owners.get(id(field),"").endswith(".LuaRecipe") and constant.Type==8:
            enum_names[int.from_bytes(constant.Value.value,"little",signed=True)]=str(field.Name)
    def resolve(value):
        if not isinstance(value,Token): return value
        table={4:"Field",6:"MethodDef",10:"MemberRef"}.get(value.table)
        if table is None: return str(value)
        row=getattr(pe.net.mdtables,table).rows[value.rid-1]
        return owners.get(id(row),table)+"::"+str(row.Name)
    body=read_method_body_from_bytes(pe.get_data(method.Rva))
    rows=[{"op":i.opcode.name,"value":resolve(i.operand),"offset":i.offset} for i in body.instructions]
    recipes={recipe["name"]:recipe for recipe in direct["recipes"]}
    bundles=[expand_bundle(bundle,recipes) for bundle in decode_bundles(rows,enum_names)]
    menu_path=installation/"Info"/"Lua"/"LUI"/"Meta"/"Meta_Operable.lua"
    menus=station_menus(menu_path.read_text(encoding="utf-8-sig"),set(recipes)|{b["name"] for b in bundles})
    return {"schema_version":1,"origin":"installed_build_static_menus_and_bundles","runtime_observed":False,
            "source":{"assembly":str(assembly),"sha256":direct["source"]["sha256"],"method":"Brix.Lua.LuaCrafting::MapRecipes","rva":method.Rva,
                      "station_menus":str(menu_path),"station_menus_sha256":hashlib.sha256(menu_path.read_bytes()).hexdigest()},
            "direct_recipe_count":len(recipes),"bundles":bundles,"stations":menus,
            "notes":["Bundles queue separate direct recipes; they are not one merged recipe.",
                     "Work totals are units, never elapsed seconds.","No CIL or Lua was executed by this reader."]}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--installation",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({"direct_recipes":result["direct_recipe_count"],"bundles":len(result["bundles"]),"stations":len(result["stations"])}))

if __name__ == "__main__": main()
