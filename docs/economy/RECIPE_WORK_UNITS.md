# Recipe work units — implemented after isolated acceptance

M0 confirms that Recipe.WorkOn subtracts one work unit per callback and that Work is not a duration in seconds. New recipe version 2 will replace work_seconds with bounded integral work_units; existing version 1 and the two locked default recipes remain unchanged. Unknown reference elapsed times remain unknown.

The simulation owns a work cycle clock. It advances only while the actor owns ready ingredients and can work at the station. Its contact events increment completed work units and drive the visual tool pose; cosmetic tweens cannot complete production. The local authored work_cycle_seconds controls prototype pacing and is not a measured Castle Story crafting duration. Completed units persist; partial cycle phase resets on interrupted work and Load.

TaskIntent/ProductionPolicy version 3 add integral work_units while work_seconds remains zero for this mode. Manual orders, continuous/target policies, interruption, recipe switches, ingredient escrow/refund and snapshot validation must preserve the chosen unit without treating strokes as seconds. Older rows stay valid for timed recipes. Mismatched modes, excess/negative/boolean progress reject before teardown.

The station picker and reference export show work units and unknown seconds for unit recipes. Production still consumes exact physical ingredients once and publishes exactly one batch. This first stage enables extension recipes only; it does not activate unknown reference heat/animation timing, rebalance the core economy or add unmeasured reference materials.

Acceptance before main application: native physical production, no early output, contact/pose agreement, pause and interruption, exact progress Save/Load, same/switch policy progress, manual bundles, malicious saved counters, old timed recipes, GPU labels and reference snapshots. Main source is frozen during its independent full regression; all preparation stays in the ignored isolated copy until guarded application.

Isolated acceptance is complete: strict version types, unit counts, native ten-input production across pause/Load, target policy progress, named bundles, four UI scales, actual tool-pose GPU capture and legacy recipes. Earlier polling assumed the observer saw exact phase zero; the fixture now permits elapsed phase before the first new contact while preserving the exact completed counter. A fresh schema/native CPU/GPU run passes five profiles. Sources and original diagnostics are archived in output/m3-work-units-prepared-source.zip and output/m3-work-units-isolated-evidence.zip. That isolated acceptance preceded guarded main application after the full baseline.

The guarded candidate is now applied to main, with prior source retained under .godot. Full pre-change acceptance passed 206 CPU and 65 GPU profiles on the same 398-file snapshot. Current integration is recorded separately in output/m3-m4-main-cpu.json and output/m3-m4-main-gpu.json; it must not be described as another full run of the enlarged test catalog.

Final main integration: `output/m3-m4-main-acceptance.json` passes all 16 selected CPU/GPU profiles, with identical 406 source fingerprints and source_changed=false. Main captures were visually checked. `output/window5-checkpoint.json` preserves the exact final snapshot; the 271-profile full baseline predates these patches.
