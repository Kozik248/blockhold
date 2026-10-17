"""Read installed recipe defaults without loading/executing game assemblies.

Install tools/reference_requirements.txt into .godot/reference-tools, then run
this script with --installation and --output. Output contains facts, hashes
and locators, never copied assets or method bodies. Work units are not seconds.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / ".godot" / "reference-tools"))


def decode_recipe(instructions: list[dict], name: str, allowed_output_owners: tuple[str, ...] = ("BuildResources",)) -> dict:
    """Strict symbolic decoder for one straight-line RecipeMaker block."""
    stack, locals_ = [], {}
    result = {"inputs": []}
    for instruction_index, instruction in enumerate(instructions):
        op, value = instruction["op"], instruction.get("value")
        if op == "newobj" and value.endswith("RecipeMaker::.ctor"):
            stack.append(result)
        elif op.startswith("ldc.i4."):
            suffix = op.removeprefix("ldc.i4.")
            stack.append(int(value) if suffix == "s" else (-1 if suffix == "m1" else int(suffix)))
        elif op == "ldc.i4":
            stack.append(int(value))
        elif op == "stloc.0":
            locals_[0] = stack.pop()
        elif op == "ldloc.0":
            stack.append(locals_[0])
        elif (op == "ldstr" and instruction_index + 1 < len(instructions)
              and instructions[instruction_index+1]["op"] == "stfld"
              and str(instructions[instruction_index+1].get("value", "")).endswith("RecipeMaker::Sound")):
            stack.append(value)
        elif op == "ldsfld":
            stack.append(value)
        elif op == "stfld" and "RecipeMaker::" in value:
            field_value, receiver = stack.pop(), stack.pop()
            if receiver is not result:
                raise ValueError("Unexpected recipe field receiver")
            result[value.split("::")[-1]] = field_value
        elif op in ("call", "callvirt") and value.endswith("RecipeMaker::With"):
            quantity, adjective, receiver = stack.pop(), stack.pop(), stack.pop()
            if (receiver is not result or type(quantity) is not int or quantity <= 0
                    or not isinstance(adjective, str) or "Adjectif::" not in adjective):
                raise ValueError("Unsupported ingredient builder")
            result["inputs"].append({"adjective": adjective.split("::")[-1], "quantity": quantity})
            stack.append(result)
        elif op in ("call", "callvirt") and value.endswith("RecipeMaker::Make"):
            if stack.pop() is not result:
                raise ValueError("Unexpected recipe factory receiver")
            stack.append(result)
        elif op == "stsfld" and value.endswith("CookBook::" + name):
            if stack.pop() is not result or stack:
                raise ValueError("Unexpected recipe publication stack")
            required = ("Work", "Heat", "Creates", "QteCreated", "DropOnCompletion")
            if any(field not in result for field in required) or not result["inputs"]:
                raise ValueError("Incomplete recipe definition; defaults cannot be guessed")
            if any(type(result[field]) is not int for field in ("Work", "Heat", "QteCreated")):
                raise ValueError("Unsupported numeric recipe fields")
            if result["Work"] < 0 or result["Heat"] < 0 or result["QteCreated"] <= 0:
                raise ValueError("Invalid recipe quantities")
            if (result["DropOnCompletion"] not in (0, 1) or not isinstance(result["Creates"], str)
                    or not any(("." + owner + "::") in result["Creates"] for owner in allowed_output_owners)):
                raise ValueError("Unsupported output semantics")
            return {
                "name": name, "inputs": result["inputs"],
                "outputs": [{"factory_resource": result["Creates"].split("::")[-1], "quantity": result["QteCreated"]}],
                "output_factory_symbol": result["Creates"],
                "work_units": result["Work"], "heat_units": result["Heat"],
                "work_seconds": None, "drop_on_completion": bool(result["DropOnCompletion"]),
                "il_start": instructions[0]["offset"], "il_end": instruction["offset"],
            }
        else:
            raise ValueError(f"Unsupported recipe instruction {op}: {value}")
    raise ValueError("Recipe was not published")


def read_defaults(installation: Path, include_all: bool = False) -> dict:
    import dnfile
    from dncil.cil.body.reader import read_method_body_from_bytes
    from dncil.clr.token import Token

    assembly = installation / "Castle Story_Data" / "Managed" / "Assembly-CSharp-firstpass.dll"
    pe = dnfile.dnPE(str(assembly))
    owners = {}
    cookbook = None
    for typ in pe.net.mdtables.TypeDef.rows:
        owner = str(typ.TypeNamespace) + "." + str(typ.TypeName)
        for index in [*typ.FieldList, *typ.MethodList]:
            owners[id(index.row)] = owner
        if owner == "Brix.Game.Components.CookBook":
            cookbook = typ
    if cookbook is None:
        raise ValueError("Installed assembly has no known CookBook type")

    def resolve(value):
        if not isinstance(value, Token):
            return value
        if value.table == 0x70:
            return pe.net.user_strings.get(value.rid).value
        tables = {4: "Field", 6: "MethodDef", 10: "MemberRef"}
        table = tables.get(value.table)
        if table is None:
            return str(value)
        row = getattr(pe.net.mdtables, table).rows[value.rid-1]
        return owners.get(id(row), table) + "::" + str(row.Name)

    initializers = [index.row for index in cookbook.MethodList if str(index.row.Name) == ".cctor"]
    if len(initializers) != 1:
        raise ValueError("Expected one recipe initializer")
    method = initializers[0]
    body = read_method_body_from_bytes(pe.get_data(method.Rva))
    rows = [{"op": ins.opcode.name, "value": resolve(ins.operand), "offset": ins.offset} for ins in body.instructions]
    resource_enums = {}
    for constant in pe.net.mdtables.Constant.rows:
        field = constant.Parent.row
        if "LuaResource" not in owners.get(id(field), "") or constant.Type != 8:
            continue
        blob = getattr(constant.Value, "value", constant.Value)
        resource_enums[int.from_bytes(blob, "little", signed=True)] = str(field.Name)
    adjectives = {}
    for typ in pe.net.mdtables.TypeDef.rows:
        if str(typ.TypeName) != "LuaCrafting":
            continue
        for index in typ.MethodList:
            if str(index.row.Name) != "MapResources":
                continue
            mapping_body = read_method_body_from_bytes(pe.get_data(index.row.Rva))
            previous = None
            for ins in mapping_body.instructions:
                symbol = resolve(ins.operand)
                if ins.opcode.name == "ldsfld" and isinstance(symbol, str) and "Adjectif::" in symbol:
                    if previous is not None and previous.opcode.name.startswith("ldc.i4"):
                        suffix = previous.opcode.name.removeprefix("ldc.i4")
                        number = int(previous.operand) if suffix in ("", ".s") else int(suffix[1:])
                        if number in resource_enums:
                            adjectives[symbol.split("::")[-1]] = resource_enums[number]
                previous = ins
    recipes = []
    names = ("RopeBallot", "FabricPile")
    if include_all:
        names = tuple(row["value"].split("::")[-1] for i,row in enumerate(rows)
                      if row["op"] == "stsfld" and isinstance(row["value"],str)
                      and "CookBook::" in row["value"] and i > 0
                      and rows[i-1]["op"] in ("call","callvirt")
                      and str(rows[i-1]["value"]).endswith("RecipeMaker::Make"))
        if not names or len(set(names)) != len(names): raise ValueError("Missing or duplicate direct recipe definitions")
    for name in names:
        ends = [i for i, row in enumerate(rows) if row["op"] == "stsfld" and row["value"].endswith("CookBook::" + name)]
        if len(ends) != 1:
            raise ValueError(f"Expected one installed definition for {name}")
        end = ends[0]
        starts = [i for i, row in enumerate(rows[:end]) if row["op"] == "newobj" and row["value"].endswith("RecipeMaker::.ctor")]
        if not starts:
            raise ValueError("Missing recipe builder")
        recipe = decode_recipe(rows[starts[-1]:end+1], name,
                               ("Accessories","Blocks","BuildResources","Environment","ObjetsDynamiques") if include_all else ("BuildResources",))
        for ingredient in recipe["inputs"]:
            if ingredient["adjective"] in adjectives:
                ingredient["lua_resource"] = adjectives[ingredient["adjective"]]
        recipes.append(recipe)
    return {
        "schema_version": 1, "origin": "installed_build_static_default",
        "target_version": "1.1.10a", "runtime_recipe_observed": False,
        "source": {"assembly": str(assembly), "sha256": hashlib.sha256(assembly.read_bytes()).hexdigest(),
                   "method": "Brix.Game.Components.CookBook::.cctor", "rva": method.Rva},
        "recipes": recipes,
        "catalog_scope": "direct_recipe_maker_definitions" if include_all else "loom",
        "recipe_count": len(recipes),
        "notes": ["No game assembly was loaded into a runtime by this reader.",
                  "Input adjectives retain their exact installed semantic identifiers.",
                  "Work units have not been converted to elapsed seconds.",
                  "Runtime overrides and mod changes require separate observation."],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--installation", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--all-recipes", action="store_true", help="Read every direct RecipeMaker definition; does not infer composed kits")
    args = parser.parse_args()
    result = read_defaults(args.installation, args.all_recipes)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"source_sha256": result["source"]["sha256"], "recipe_count": len(result["recipes"]), "names": [recipe["name"] for recipe in result["recipes"]]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
