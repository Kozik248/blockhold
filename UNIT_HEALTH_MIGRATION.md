# Fractional unit health migration — implemented after the recorded design

M0 read-only evidence confirms floating point health/regeneration and multiplicative resistance calculations. Applying integer rounding would invent a damage rule. The next M5 stage therefore introduces fractional unit HP while retaining authored Blockhold defaults, attack clocks and damage values. Reference balance is not enabled by this migration.

A world snapshot adds `unit_health_version: 1`. Version one permits finite integer/float HP for workers/enemies, with strictly positive living HP up to their finite maximum, maximum between 1 and 10000. Missing version retains the existing integer-only validation contract. Reject unknown, boolean and malformed version values before scene teardown. Whole HP serializes as an integer so existing integral legacy migration fixtures remain compatible; fractional HP requires version one. Crystal health stays in its existing integer schema.

Worker/enemy health, max health, damage and healing use floats internally. A shared pure value helper performs finite checks and clamps; no rounding or epsilon death threshold. Healing applies only to living actors, caps at maximum, never grants equipment, and emits no impact/equip audio. Default regeneration remains disabled. No new reference cooldown, HP, armor or class behavior is inferred.

Visual HP fractions and numeric selection details must preserve sub-one positive life. Save/Load keeps exact Variant double values; repeated loads do not heal. Invalid damage/heal amounts (NaN, infinities, zero, negative) do nothing. Existing death/loot/ownership logic still executes once at zero.

Acceptance must cover fractional damage, sub-one life, bounded healing, invalid amounts, exact repeated Save/Load, malformed/new/legacy schema validation before teardown, equipment HP preservation, bars/inspector and native combat on CPU/GPU.

Implementation: `unit_health_values.gd` supplies finite arithmetic and encoding, workers/enemies expose bounded `heal`, and HP bars/selection details accept floats. `output/m5-fractional-health-verified.json` passed 11 CPU/GPU profiles on the fractional-only snapshot. The subsequent typed-damage stage strengthens the acceptance with an actual compressed SaveManager roundtrip and fractional maximum HP. No default regeneration or reference rebalance is enabled.
