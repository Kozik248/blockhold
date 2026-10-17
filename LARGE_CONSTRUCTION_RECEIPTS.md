# Large construction receipts — implemented after isolated acceptance

Existing named building costs and saved material receipts stop at 16 items. M0 found a serialized Lab receiver capacity totaling 52 tags; it is not verified actual material consumption. This stage prepares bounded **authored extension** construction with up to 64 physical inputs, matching the existing recipe input ceiling. No Lab cost, reference footprint or default building cost is assigned.

`construction_materials_version: 1` opts snapshots into the 64-item receipt/queued-salvage bound. Missing header retains the prior 16-item validation boundary. Unknown/boolean versions reject before teardown. Material semantic-key arrays and physical ID arrays must keep matching the receipt/pending salvage lists.

Prefab named/legacy construction costs enforce per-entry and aggregate 64. Legacy prefab crafting inputs retain their current limits; recipe catalog input/output rules remain unchanged. Native construction must deliver every original input, preserve escrow through Save/Load, commit exactly one funded block, preserve its receipt and refund the same quantities once under deconstruction/collapse budgets.

Acceptance uses an authored 52-input fixture (40 stone + 12 planks), not a Castle Story Lab reconstruction. Required checks: maximum 64/over-limit rejection, explicit save migration, no premature build, partial escrow restore, original identity consumption, mixed-type receipt restore, budget-delayed deconstruction/refund and GPU presentation.

Isolated native CPU/GPU acceptance and actual compressed-save neighbors pass. Review found that the old linear refund layout would span 22.44 metres for 52 items; receipts above 16 now spawn in compact 2x2 columns over their support cell, for both deconstruction and structural release. Legacy small layouts remain unchanged. The actual structural queue additionally passes nine checks for 52 material/key/ID entries, restore, legacy bounds, corrupt arrays/identities and compact release. Typed empty-cost results and version validation now reject malformed input without a GDScript exception. Original failures are preserved in output/m4-large-build-isolated-evidence.zip. Guarded main application followed verification of the dependency and full baseline.

The guarded candidate is now applied to main, with prior source retained under .godot. Full pre-change acceptance passed 206 CPU and 65 GPU profiles on the same 398-file snapshot. Current integration is recorded separately in output/m3-m4-main-cpu.json and output/m3-m4-main-gpu.json; it must not be described as another full run of the enlarged test catalog.

Final main integration: `output/m3-m4-main-acceptance.json` passes all 16 selected CPU/GPU profiles, with identical 406 source fingerprints and source_changed=false. Main captures were visually checked. `output/window5-checkpoint.json` preserves the exact final snapshot; the 271-profile full baseline predates these patches.
