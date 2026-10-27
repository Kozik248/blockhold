# Automatic target acquisition visibility

Implemented in main on17.10.2026. New automatic knight targets require a clear segment
through actual logical prefab collision boxes. Existing sensing range, faction and
defense rules, reachable approaches and the automatic-targeting preference remain in
force. Existing fights and explicit ATTACK retain their command behavior. Attack-move
filters its newly acquired targets. This does not implement fog, exploration, projectile
flight or complete reference visibility rules.

The shared query uses bounded voxel supercover traversal and exact AABB intersection,
visits each anchor once, covers grid-plane/corner/endpoint contacts and validates
finite endpoints before integer conversion. Scalar double-precision traversal avoids
Vector3 boundary precision loss. Torso/contact height0.85 is the existing authored
prototype value, not a measured Castle Story eye height.

The oracle suite has3010 checks, including randomized exhaustive-box comparisons,
reverse rays, degeneracy and bounded long diagonals. Native tests exercise paid
rearm, rotated prefabs, open/closed gates, alternate visible targets, unchanged range,
explicit commands and Save/Load. Diagnostic endpoint errors and unrelated fixture
assumptions were corrected without deleting combat or GUI assertions.

An isolated1200-query ABBA probe records timings at8m and32m with zero answer mismatch.
Removing repeated cell visits eliminated an initial regression. These figures describe
query cost under concurrent test load; they do not establish total AI/FPS improvement.
Named metric copies are output/reset6-unit-sight-query-metrics.json and the -32 variant.

Verification:32 main CPU/GPU game profiles PASS on422 source hashes, followed by3
profiles after the runner-only change to423. [Acceptance](../../output/reset7-promotion-acceptance.json),
[archive](../../output/reset7-promotion-evidence.zip). Both source_changed=false. The full
current217CPU/72GPU run is separate. Historical design notes were preserved in
.godot/reset7-docs-before.
