# Worker equipment commands

`worker_equipment.gd` executes paid rearming, approach completion, reservation release, return to work and role presentation. WorkerAI retains its existing public methods as wrappers, role/physical resource ID, life cycle, motor and save fields. This extends the M5 separation already used for targeting and melee.

The transfer still reserves one actual sword, consumes it only on physical arrival, and publishes the original resource ID when returning or dying. Role changes retain current HP. The existing animation and spatial sound run only after successful payment. No reference class statistics, equipment costs, command version or save schema change in this stage. Multiple-piece equipment and additional classes remain open.

Acceptance: `output/m5-equipment-module-verified.json` covers existing command, native physics ownership, equipment animation CPU/GPU, legacy world migration, combat, audio, death and unit orders. The first attempt (`output/m5-equipment-module-core.json`) caught an inferred bool type after extraction; it remains as diagnostic evidence.
