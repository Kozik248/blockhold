# Reset 50

Previous guide: output/reset49-resume-guide.md.

Windows v6 build reports 603 CPU and 643 GPU checks. Independent acceptance and visual review pending. Native CPU remainder finished 363/364: new_ui_test.gd still expected the two former fixed recipes in the toolbar and status. Only the test is updated to check the new generic station/recipe guidance and exit controls. Previous full report and source snapshot preserved. Focused CPU run reset50-ui-instructions. GPU and long native remainder from the previous snapshot are pending.

Focused main new_ui_test.gd passed 88/88, runtime unchanged. GPU/long on frozen original actor-lifetime sources now running under session 34749 PID 21424. Preserve historical CPU 363/364 and separate test-only correction. Next heartbeat scheduled at 2026-11-05T21:31:58.000Z, one second after observed reset.

Invasion shows upcoming wave number, total size and mm:ss during preparation and intermission. CPU 4 suites, repeated director CPU, GPU live HUD/save-load PASS. Two 1280x800 frames reviewed. Acceptance output/reset50-invasion-forecast-acceptance.json. Current manifest updated; the previous source archive and Windows exports cover earlier revisions.

Invasion menu now reads preparation, intermission and per-wave counts from selected ModeRules. Sandbox keeps its own description. 2 CPU suites and 1 GPU suite passed, Standard and Training frames visually reviewed at 1024x768. GPU reported 2 ObjectDB instances at exit; origin unverified. Exact current manifest and acceptance recorded. Latest Windows package predates this menu change.

Sandbox HUD now retains crystal health and shows no raids instead of enemy telemetry. Invasion keeps its count and forecast. Both game session runs passed (CPU/GPU), two frames reviewed at 1280x800. Separate verbose Training CPU/GPU diagnostic did not reproduce ObjectDB warning, root cause unverified. Acceptance output/reset50-sandbox-status-acceptance.json.

Invasion verified slot details use the saved wave phase and current profile title. Two CPU and two GPU suites passed; reviewed saved Training at 1024x768. Acceptance output/reset50-invasion-save-details-acceptance.json. No current Windows export.

Result screen loads selected checkpoint with pause or finished result; load errors preserve the session. Fit reacts to wrapped result text. Two CPU and two GPU suites PASS and victory/defeat reviewed at 1280x800. Acceptance output/reset50-result-load-fit-acceptance.json. Windows package predates this change.

A fresh natural Training CPU run is started from the exact accepted sources in .godot/natural-training/reset50-singleplayer-fit-cpu. Session 33417. Check controller-started.json, native-started.json and result.json before any retry.
