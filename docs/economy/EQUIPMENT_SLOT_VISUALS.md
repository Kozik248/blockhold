# M5/M8 — visible custom equipment slots

Design before implementation, 17.10.2026. Custom physically owned kits should show
head/body/back/accessory/ammunition attachments from their validated slot manifest.
Use original simple shared meshes and palettes; these are authored visual markers,
not measured Castle Story shapes. Add no colliders, IDs, statistics or default items.
Preserve the existing legacy sword-knight silhouette, including its historical
cosmetic shield. For a custom kit the shield follows actual off_hand ownership.

Use only complete validated owned manifests, never rack stock or a reservation.
Refresh after paid commit, Save/Load and return. Reuse nodes/shared meshes, attach
head and off-hand visuals to existing rig bones and preserve visible attachments
in the detached death copy without retaining actor ownership.

Acceptance: actual three-delivery/native rearm produces a helmet only after arrival;
return hides it and Load rebuilds it; death keeps a cosmetic copy while dropping
original IDs exactly once. Test eight-slot bounds, shared resources, repeated
refresh, head/hit pose, unchanged colliders/snapshots/IDs, legacy appearance and
real CPU/GPU frames. The full physical catalog and reference art remain open.

## Combined candidate verified — NOT main applied

Native kit CPU43/GPU44 checks PASS after adding slot assertions, and the separate eight-slot/shared-mesh test PASS. Actual paid arrival, head-bone posing, Load, return and detached death copy preserve every original resource ID. Existing legacy silhouette/rig/save tests also PASS.

The combined437-source candidate has25 CPU+19 GPU profiles PASS, no source changes. Main remains423 sources while full CPU regression runs; its full72 GPU profiles already PASS. See output/reset7-combined-candidate-acceptance.json, prepared-sources.zip and candidate-evidence.zip. Guard .godot/apply_reset7_combined.py is prepared but NOT executed.

## Main applied and verified — 17.10.2026

All three combined stages are now applied after a coherent289-profile baseline. The same437-source candidate passed44 profiles, then main passed14 CPU/GPU profiles with source_changed=false and matching source hashes. Audio import was followed by a clean second compilation pass. Current catalog296 =220CPU+74GPU+2long; there was no full296-profile rerun after promotion. Source archive:output/reset7-applied-sources.zip; post-promotion evidence:output/reset7-main-post-promotion-evidence.zip. The earlier candidate-only and planned notes above describe preserved preparation history.
