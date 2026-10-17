# M5/M8 — Rack loadout inspector

Design before implementation, 2026-10-17. The physical-kit command exists but a player cannot yet choose a catalog-defined kit through the normal interface. Add an inspector opened by LPM on an owned available rack in selection mode; PPM keeps its existing selected-unit rearm behavior.

Show the configured kit, required item names and actual delivered count. A bounded catalog dropdown may change only an empty, unreserved rack. Submit SET_RACK_LOADOUT through the existing command boundary during physics; do not grant or discard items, allocate resource IDs for inspection, change catalog defaults or invent reference costs. Occupied/partial/reserved racks explain the lock. Recheck ownership, identity, world epoch, block revision and availability at execution.

Close and discard pending requests on reset/load, pause, focus loss, tool changes and panel close. Do not allow a stale request to apply to a replacement rack. Keep the panel within supported UI scales and block clicks through it.

Acceptance before promotion: read-only inspection, genuine dropdown/apply input, catalog names/requirements, empty-rack selection, partial/occupied/reserved locks, pause/focus/tool cancellation, destruction and same-cell replacement, actual Save/Load, unchanged PPM rearm, and real CPU/GPU output with source hashes. The multi-item catalog remains a fixture-only extension; the default game still offers its existing sword kit.

## Combined candidate verified — NOT main applied

Native GPU41 checks PASS, including genuine rack click, popup keyboard navigation, queued Apply, actor occlusion, cancellation and four UI scales. CPU24 checks PASS. Partial/reserved/occupied kits keep their original IDs.

The combined437-source candidate has25 CPU+19 GPU profiles PASS, no source changes. Main remains423 sources while full CPU regression runs; its full72 GPU profiles already PASS. See output/reset7-combined-candidate-acceptance.json, prepared-sources.zip and candidate-evidence.zip. Guard .godot/apply_reset7_combined.py is prepared but NOT executed.

## Main applied and verified — 17.10.2026

All three combined stages are now applied after a coherent289-profile baseline. The same437-source candidate passed44 profiles, then main passed14 CPU/GPU profiles with source_changed=false and matching source hashes. Audio import was followed by a clean second compilation pass. Current catalog296 =220CPU+74GPU+2long; there was no full296-profile rerun after promotion. Source archive:output/reset7-applied-sources.zip; post-promotion evidence:output/reset7-main-post-promotion-evidence.zip. The earlier candidate-only and planned notes above describe preserved preparation history.
