# M5: opt-in simulation regeneration

Design before implementation, reset window 6. Add an optional positive healing profile and persisted tick/damage clocks to WorkerAI and EnemyAI, using the already bounded `heal` API. Defaults remain zero and do not change existing balance. Profiles are authored prototype data, not claimed factory/runtime measurements.

The measured reference method uses a minimum one-second game-time timestamp interval, strict last-damage age greater than its configured delay, one healing request per check and no catch-up loop. Implement that scheduling for an opt-in profile, with clocks advanced only by physics delta. A delayed check resets the tick clock even if healing is blocked. Actual damage resets damage age; immunity and malformed damage do not. No healing sound or hit flash is emitted. Dead actors never resurrect. Negative regeneration and aura selection remain separate work.

Version 1 stores rate, delay, tick_age and damage_age. Fields are finite, bounded and validated before teardown with the fractional-health header. Serialization omits default-disabled profiles. Assignment/getters copy data. Save/Load preserves remaining delay; pause freezes clocks; a long physics delta makes one heal, not a catch-up burst. Tests must check strict boundaries, malformed values, pause, full/dead HP, immunity, normal damage, both actor kinds and real compressed saves.

Implemented in shared `unit_regeneration.gd` and both actor physics loops. The game-time tick, fractional heal, explicit opt-in profile, partial clocks, actual damage reset and additive save guard passed CPU acceptance on their first run: 26 data checks and 26 physics/codec checks (see the exact counts in the report). Defaults remain disabled. Native SceneTree pause and a real compressed save are covered. Source of the scheduling comparison is the checked static M0 damage/regen report; no runtime factory healing was measured.

Current combined acceptance: `output/m5-loadout-regen-final.json`, eight profiles PASS, zero FAIL, source_changed=false. Regeneration has 26 data, 26 native CPU and 27 GPU assertions. The inspected GPU image shows the actual selected civilian at 95.5/100 HP.
