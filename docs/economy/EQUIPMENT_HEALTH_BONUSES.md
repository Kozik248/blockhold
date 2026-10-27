# Physical equipment protection and maximum HP

Implemented in main on17.10.2026. Optional equipment catalog v3 adds bounded
per-item maximum-HP bonuses. Only a complete, actually owned physical kit contributes;
a partial rack, reservation or cosmetic item adds no protection. The default sword
bonus stays zero and the existing game balance is unchanged.

Paid arrival transfers item identity before deriving health. A maximum change preserves
missing HP, clamps removal for a living unit to at least1 HP, and never resurrects a
dead actor. Repeated refresh/load cannot compound protection; an unchanged maximum
preserves sub-one fractional HP. Return/death retains every original item identity.
This is an additive maximum-HP statistic, not a resistance percentage.

Optional equipment_health records store the base maximum and derived bonus. Validation
checks them against the owned manifest/catalog before teardown; legacy saves remain
valid without that record when no positive bonus is owned. Values are bounded and
malformed, boolean, unknown-role and inconsistent derived states are rejected.

A fixture-only shield100+helmet250 preserves4.75 missing HP:95.25/100 becomes445.25/450.
After400 damage, removal clamps to1/100. Those fixtures add no default products/classes.

Verification:32 main game CPU/GPU profiles PASS on422 identical source hashes;
then3 real profiles PASS after the runner-only change to423 sources. Both runs have
source_changed=false. [Acceptance](../../output/reset7-promotion-acceptance.json) and
[evidence archive](../../output/reset7-promotion-evidence.zip). Full current217CPU/72GPU
regression is tracked separately. Slot art/rack UI/music candidates are not included
in this promotion and are documented separately. Earlier design text is preserved
in .godot/reset7-docs-before.
