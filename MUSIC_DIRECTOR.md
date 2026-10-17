# M8 — authored soundtrack and session music

Design before implementation, 17.10.2026. Add original instrumental loops generated offline from an authored score and repository synthesizer, with no third-party audio or Castle Story samples. Music should distinguish menu, settlement, active invasion and victory/defeat. This is original Blockhold presentation, not measured reference music.

Use a fixed two-player crossfade director and shared preloaded streams; do not generate PCM or create players while gameplay runs. Stop obsolete voices after fades, avoid repeated restart when a state remains unchanged, duck during pause and stop in loading/unsupported scenes. Read the current active game session without modifying simulation, IDs, RNG or saves. Cosmetic playback position is not part of the world save.

Add an independent Music bus and persisted music-volume setting with a reachable settings slider. Respect Master mute, preserve WorldSFX levels and old configurations, and apply preferences only after successful config persistence. Music stays separate from the spatial SFX pool.

Acceptance: deterministic asset generation, bounded PCM peaks/DC and loop seams, source provenance/hash manifest, all states and interrupted fades with at most two players, pause/scene/load behavior, no resource-ID or save mutation, settings migration/failure/mute, real GPU slider input and DSP output routed through Music. Keep failures and artifacts; promote only after the frozen main baseline and isolated tests finish.

## Combined candidate verified — NOT main applied

Native GPU76 checks PASS plus CPU69 checks, real DSP and SceneTree pause; six deterministic PCM-generation tests PASS. Five tracks total7,409,020 bytes. The fixed two-player director waits for silence before reusing an audible voice during interrupted fades. Music has its own saved volume and bus; legacy configurations migrate.

The combined437-source candidate has25 CPU+19 GPU profiles PASS, no source changes. Main remains423 sources while full CPU regression runs; its full72 GPU profiles already PASS. See output/reset7-combined-candidate-acceptance.json, prepared-sources.zip and candidate-evidence.zip. Guard .godot/apply_reset7_combined.py is prepared but NOT executed.

## Main applied and verified — 17.10.2026

All three combined stages are now applied after a coherent289-profile baseline. The same437-source candidate passed44 profiles, then main passed14 CPU/GPU profiles with source_changed=false and matching source hashes. Audio import was followed by a clean second compilation pass. Current catalog296 =220CPU+74GPU+2long; there was no full296-profile rerun after promotion. Source archive:output/reset7-applied-sources.zip; post-promotion evidence:output/reset7-main-post-promotion-evidence.zip. The earlier candidate-only and planned notes above describe preserved preparation history.
