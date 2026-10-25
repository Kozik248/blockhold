# M5: physical equipment loadouts

Design before implementation, reset window 6. The existing one-sword knight and catalog version 1 remain compatible. Catalog version 2 may add named multi-item knight loadouts with unique slots and resource keys; the original `knight.sword` remains locked. Extra items have no automatic HP, resistance or damage bonus. Reference kits are not enabled until their physical definitions and balance are verified.

A rack selects a loadout only while empty and unreserved. Ordinary civilian supply tasks deliver one real item at a time, retaining each original resource ID. A partial kit cannot equip a worker. Reservation covers the whole completed kit. Native arrival atomically transfers all items before publishing callbacks. Interruption leaves the kit in its rack. Return and death release every original item exactly once, including deferred pool activation.

Save migration is additive: default single-sword records keep their old fields. Nondefault rack/worker records add `equipment_loadout` with version 1, key, and slot/item/resource_id entries. Legacy equipment_resource_id aliases the weapon ID and is counted only once. Validation checks catalog membership, exact slots, resource ownership, completeness for a living knight, partial rack charges, and global identity collisions before scene teardown. A missing catalog rejects a custom kit rather than silently deleting its items.

Acceptance: malformed catalog and save rejection, atomic failed reload, legacy migration, native multi-delivery, partial checkpoint, competing reservations, interrupted arrival, complete paid equip, exact return/death IDs under an exhausted pool, CPU and actual GPU regression. Test-only kit resources and quantities do not claim Castle Story balance.

Implemented: catalog v2, pure manifest, native rack deliveries and whole-kit reservation/arrival, multi-item return/death, additive pre-teardown save validation, command v26 kind 41 with ownership/replay checks, and a read-only inspector listing actually owned items. Version 2 currently extends knight equipment; other classes/combat roles and per-item stat effects remain open. The normal catalog still supplies its original single sword; fixture shield and helmet exist only in tests.

Initial checks caught and fixed a death-time HP guard dropping the owned item and a fixture incorrectly indexing group order after a peer was added. The fixture now resolves the stable knight entity ID. Both failed reports are retained. CPU 35 and GPU 36 native checks then passed, including partial/full checkpoint, three real deliveries, reservation competition/interruption, exact queued return/death IDs and unchanged HP/resistances.

Current combined acceptance: `output/m5-loadout-regen-final.json`, eight profiles PASS, zero FAIL, source_changed=false. Native kit assertions: 35 CPU and 36 GPU; screenshots inspected after correcting fixture framing and using a typed selected-worker array.

The full pre-promotion CPU baseline caught one precise default-rack message regression: the old single-sword message must remain `Brak mieczy w zbrojowni!`; custom kits may use the new complete-kit wording. The isolated combined candidate restores this distinction and must pass ForgeWorker before promotion. The original full report is retained; no failed result is edited away.

Window closed: main full baseline found only the default-rack precise-message regression; its one-line conditional repair passes ForgeWorker75 assertions. Main staged acceptance283PASS. Protection/visibility candidate remains unapplied for the next confirmed reset.
