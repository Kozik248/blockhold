"""Parser contract, independent of the proprietary reference installation."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from read_reference_recipes import decode_recipe


def sample():
    rows = []
    def emit(op, value=None):
        rows.append({"op": op, "value": value, "offset": len(rows)})
    emit("newobj", "Example.RecipeMaker::.ctor")
    emit("stloc.0")
    for field, value in (("Work", 7), ("Heat", 0), ("QteCreated", 2), ("DropOnCompletion", 0)):
        emit("ldloc.0")
        emit("ldc.i4", value)
        emit("stfld", "Example.RecipeMaker::" + field)
    emit("ldloc.0")
    emit("ldsfld", "Example.BuildResources::SampleProduct")
    emit("stfld", "Example.RecipeMaker::Creates")
    emit("ldloc.0")
    emit("ldsfld", "Example.Adjectif::sample_input")
    emit("ldc.i4.s", 3)
    emit("call", "Example.RecipeMaker::With")
    emit("callvirt", "Example.RecipeMaker::Make")
    emit("stsfld", "Example.CookBook::Sample")
    return rows


class RecipeReaderTests(unittest.TestCase):
    def test_preserves_input_output_and_units_without_seconds_guess(self):
        result = decode_recipe(sample(), "Sample")
        self.assertEqual(result["inputs"], [{"adjective": "sample_input", "quantity": 3}])
        self.assertEqual(result["outputs"], [{"factory_resource": "SampleProduct", "quantity": 2}])
        self.assertEqual(result["work_units"], 7)
        self.assertIsNone(result["work_seconds"])


    def test_other_factory_categories_require_explicit_scope(self):
        rows=sample()
        product=next(row for row in rows if row["value"] == "Example.BuildResources::SampleProduct")
        product["value"]="Example.Accessories::SampleProduct"
        with self.assertRaisesRegex(ValueError,"output semantics"): decode_recipe(rows,"Sample")
        result=decode_recipe(rows,"Sample",("BuildResources","Accessories"))
        self.assertEqual(result["output_factory_symbol"],"Example.Accessories::SampleProduct")
        self.assertEqual(result["outputs"][0]["quantity"],2)
        self.assertIsNone(result["work_seconds"])


    def test_sound_literal_does_not_change_recipe_quantities(self):
        rows=sample()
        rows[2:2]=[{"op":"ldloc.0","value":None,"offset":2},{"op":"ldstr","value":"completion_sound","offset":3},{"op":"stfld","value":"Example.RecipeMaker::Sound","offset":4}]
        self.assertEqual(decode_recipe(rows,"Sample")["work_units"],7)

    def test_string_literal_cannot_impersonate_ingredient(self):
        rows=sample()
        next(row for row in rows if row["value"] == "Example.Adjectif::sample_input")["op"]="ldstr"
        with self.assertRaisesRegex(ValueError,"Unsupported recipe instruction"): decode_recipe(rows,"Sample")

    def test_unknown_factory_still_rejected_in_expanded_scope(self):
        rows=sample()
        next(row for row in rows if row["value"] == "Example.BuildResources::SampleProduct")["value"]="Example.Unknown::SampleProduct"
        with self.assertRaisesRegex(ValueError,"output semantics"): decode_recipe(rows,"Sample",("BuildResources","Accessories"))

    def test_missing_quantity_is_not_guessed_from_constructor_defaults(self):
        rows = sample()
        index = next(i for i, row in enumerate(rows) if row["value"] == "Example.RecipeMaker::QteCreated")
        del rows[index-2:index+1]
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            decode_recipe(rows, "Sample")

    def test_conditional_definition_is_not_interpreted_as_straight_line(self):
        rows = sample()
        rows.insert(2, {"op": "brtrue.s", "value": 20, "offset": 2})
        with self.assertRaisesRegex(ValueError, "Unsupported recipe instruction"):
            decode_recipe(rows, "Sample")

    def test_nonpositive_ingredient_is_rejected(self):
        rows = sample()
        next(row for row in rows if row["op"] == "ldc.i4.s")["value"] = 0
        with self.assertRaisesRegex(ValueError, "ingredient"):
            decode_recipe(rows, "Sample")

    def test_unrelated_symbol_cannot_become_an_ingredient(self):
        rows = sample()
        next(row for row in rows if row["value"] == "Example.Adjectif::sample_input")["value"] = "Example.IconKeys::sample_input"
        with self.assertRaisesRegex(ValueError, "ingredient"):
            decode_recipe(rows, "Sample")

    def test_unpublished_builder_cannot_become_a_recipe(self):
        with self.assertRaisesRegex(ValueError, "not published"):
            decode_recipe(sample()[:-1], "Sample")


if __name__ == "__main__":
    unittest.main()
