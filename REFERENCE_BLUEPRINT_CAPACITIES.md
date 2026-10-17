# Installed blueprint capacity facts

`read_reference_blueprints.py` reads 35 named level6 component containers from the user-provided Castle Story installation. It records BlueprintResult asset keys, strict inert receiver-capacity semantic tags/quantities, independent component locators and source fingerprints. All inputs are hashed before/after reading. Unity 5.6.5f1 identifies the serialization schema; the game patch remains unverified.

Examples of **serialized receiver capacity**, not observed construction consumption:

| Blueprint | Semantic tags and quantities |
|---|---|
| Loom | PlankBlock 6 |
| ChoppingBlock | WoodBlock 1 |
| Furnace | StoneBlock 4 |
| Forge | Iron 5 + PlankBlock 3 + StoneBlock 1 |
| Lab | Iron 2 + Glass 4 + PlankBlock 6 + OrangeCrystal 40 (52 total) |

The 16 semantic tag names remain distinct, including RawIron/Iron. No tag is guessed to map to an interchangeable physical item. Actual consumed materials, build duration and footprint remain null. Capacity can describe semantic/prebuilt categories as well as raw materials. No new building cost or prototype balance is assigned from these fields alone.

Aliases are explicit: Pallet targets Palette, Door targets Porte, Catapult targets Catapulte and Barrel targets Baril. Many blueprints share fy_WorkbenchBlueprint, DoubleWindow uses fy_DoubleWindow, and PylonWard has no driver on the recorded container. The target asset key and object locator identify the source; a driver alone is insufficient.

Capacity JSON is parsed as inert text, verifies its cached MD5 and both quantity aliases, rejects duplicate keys/types, nonfinite/boolean/fractional quantities, unknown tags and unsupported shapes. Nested delegate descriptors are never executed or exported. No assets or game method bodies are copied.

Result: `output/m0-installed-blueprint-capacities.json`. Twenty focused cases plus existing readers/index pass: `output/m0-blueprint-reader-tests.json` records 170 tests and 26 current source hashes. `output/reference-evidence-index.json` now links 12 reports and verifies 64 distinct installed source files. This is static evidence, not runtime conformance.
