# Reset 51

Previous guide: output/reset50-resume-guide.md.

New window confirmed at 0% used after 64% in the previous window. Primary reset 2026-11-06T02:31:58Z; existing automation set to 2026-11-06T02:31:59Z.

Prioritize single-player Sandbox and Invasion. The full isolated Training CPU run continues in .godot/natural-training/reset50-singleplayer-fit-cpu, session 33417. Before any retry verify the controller identity and terminal artifacts.

Windows export reset51-windows-singleplayer-fit is prepared from the exact accepted source manifest. Session 71886 waits on the identified Training controller, then runs local Windows export and standalone CPU/GPU smoke with isolated saves and the shared GPU desktop lock. Exported checks also cover result-screen recovery and the saved Training forecast. Verify terminal state, logs and screenshots before accepting the package.

Verified authored Sandbox slot identity from the embedded map definition: two CPU and two GPU suites, with visual review of the real slot details. Acceptance output/reset51-authored-save-title-acceptance.json. The queued Windows export uses the previous accepted sources.

Authored-map identity is visible in the live session HUD and restored after Load, with matching title formatting in save details. Two CPU and two GPU suites PASS, with the native authored map frame reviewed. Acceptance output/reset51-authored-hud-title-acceptance.json.

Full natural Training CPU finished VICTORY with 195/195 checks, three waves, six enemies defeated, 100 HP crystal, four paid swords and mid-army Save/Load. Exact reset50 result-screen source snapshot verified. Acceptance output/reset51-singleplayer-natural-training-acceptance.json. The queued Windows builder has started.

Pause card now shares the result card content-height update. Native Escape/clicks and save slot controls across UI scales passed (one CPU, two GPU); the 1280x800 pause frame was reviewed. Acceptance output/reset51-pause-fit-acceptance.json.

Local Windows package reset51-windows-singleplayer-fit completed: 607 CPU, 647 GPU checks, 396 PCK entries, 12 verified boot frames. ZIP and source identity audited. Four relevant frames reviewed. Acceptance output/reset51-windows-singleplayer-fit-acceptance.json. Authored-map identity and the later pause fitting remain outside this package.

Fresh Standard CPU trial launched on the exact pause-fit sources, using the three preserved paid crystal-guard helpers, siege.v1 seed 12345 and normal time. Session 24525, root .godot/standard-siege-current-reset51. Check live controller and terminal outcome before any retry. A strategy loss remains a loss and is distinct from a harness error.

Standard current CPU finished at 543.17s in wave 2: 146 checks, 1 unmet victory assertion, no script error. First paid knight and guard at 256.30s, three paid knights at 460.47s, first wave cleared, 3 of 6 issued enemies defeated. Frozen checkpoints and hashes in output/reset51-standard-siege-observed-outcome.json. This is one strategy on seed 12345; no tuning was applied.

Controlled Standard CPU tactics replay started as session 36610. Identical earned first-knight save and exact runtime for both arms. Control uses archived crystal guard; focus adds normal group Attack against visible enemies. Runs sequentially in .godot/standard-tactics-reset51. Main runtime sources must stay pinned until both copies are made. Check live controller and comparison.json (completed:true only after both) before retry.

Standard tactics v1 diagnostic replay omitted mine_results; aborted only its confirmed Godot child. Preserve its log and exclude its outcomes. Corrected v2 uses the same earned checkpoint, adds the missing empty diagnostic array and runs under session 93335. Wait until both arms are copied before modifying monitored sources.

Both exact-checkpoint Standard tactics completed on CPU. Guard: loss at 543.10s; visible group Attack: loss at 544.15s, all 7 actor-orders accepted across 4 attempts. Both cleared 1 wave and defeated 3 of 6 issued enemies. Reinforcements ready 419.80s and 395.70s respectively. Verified report output/reset51-standard-tactics-observed-comparison.json.

Standard fortification CPU replay started in session 84519, .godot/standard-fortification-reset51. Same earned checkpoint and rules as the tactics comparison. The diagnostic attempts two ordinary stone blueprints after three paid knights. Count only actually completed construction; use the observed outcome and retain failures.

Standard fortification replay terminated in second-wave defeat. Three knights at 419.78s, one stone blueprint accepted at the same time and no finished blocks. Not a completed-wall trial. Report output/reset51-standard-fortification-observation.json. Next useful evidence is construction task/worker diagnostics around the accepted plan.

Construction diagnostics replay started in session 89843, .godot/standard-fortification-diagnostics-reset51. Same paid checkpoint and build orders; samples observe existing work diagnostics, task state and civilians without issuing extra orders. Check actual process and result.json before any retry.

Fortification diagnostics replay completed. Two available loose stones, normal reservation/fetch, blocks built at 418.32 and 421.97s. Lost wave 2 at 541.80s after 2 of 6 enemies defeated. Earlier stalled build not reproduced. Evidence and accepted-plan save: output/reset51-standard-fortification-diagnostics-observation.json.

Sandbox first-game guide now covers materials, planks, warehouses, supported building and target stock. Invasion keeps the defense track and existing save format. One CPU and two GPU suites passed; the rendered stock-target step was reviewed. Acceptance output/reset51-sandbox-guide-acceptance.json.

Current long Sandbox natural economy/first paid defender started in session 72447, sequential CPU and GPU. Exact sandbox-guide source map. Check terminal and individual reports before retry; keep monitored sources pinned until both runs complete.

Long Sandbox current tests PASS, 128 CPU and 129 GPU checks. Paid first knight at 264.72/264.70s, same sword ID 246. Current raw diagnostics archived by SHA-256, GPU frame reviewed. Acceptance output/reset51-sandbox-natural-current-acceptance.json.

Local Windows export of exact current Sandbox guide sources started as session 84724. CPU/GPU smoke runs sequentially with isolated data. Keep current monitored sources pinned until terminal; verify build manifest, terminal status and focused visual evidence before promoting README download. Existing verified Windows release remains available.

Window 51 stop at 91% five-hour usage (9% remaining), weekly 99% used. The existing wake is set to 2026-11-06T02:31:59Z. Sandbox-guide Windows export is still running; inspect existing controller and terminal reports before any launch or source change.

Windows Sandbox guide GPU failed at 48/50 arrivals in 90s. Original run preserved. Same binary and pack GPU retry uses a new profile; state records controller and reports.

Same Windows pack GPU retry passed 647 checks and reached 50/50 in 84.762s. Original 48/50 in 90s remains recorded. Comparison output/reset51-windows-sandbox-guide-gpu-comparison.json. Release acceptance remains pending.

Windows group arrival diagnostics are running in session 41756 under output/builds/windows/windows-group-arrival-diagnostics. Smoke reports now record unfinished actors at the existing deadline, including position, destination, movement and traffic state. Check this run before launching another.

Windows diagnostics export completed. 607 CPU and 647 GPU checks passed. Both runs reached 50/50; 84.496s CPU, 84.311s GPU. No unfinished actors captured. Original 48/50 remains unexplained. Results in output/windows-group-arrival-diagnostics-result.json.
Invasion profile guide source update passed tutorial_progress_test on CPU and GPU. Reports output/invasion-profile-guide-headless.json and output/invasion-profile-guide-gpu.json. Windows package predates this change.
Windows export of the Invasion profile guide started in session 66547. Source manifest output/windows-invasion-guide-source.json. Build and smoke evidence under output/builds/windows/windows-invasion-guide. The smoke harness checks the visible Training guide after loading a packaged save. Preserve the existing verified package until this run finishes.

Windows solo wave guide export completed, 608 CPU and 649 GPU checks passed. Training guide frame reviewed. Manifest output/builds/windows/windows-solo-wave-guide/build-manifest.json. Current source snapshot output/windows-solo-wave-guide-source.json. Sandbox/Invasion full acceptance and Standard balance remain open.

25 Nov 2026: verified exact current tree still matches all 744 entries in output/windows-solo-wave-guide-source.json. README now points to that verified local Windows package. Current profile regression output/solo-current-invasion-profiles-headless.json passed 33 menu/save/restart, 36 values, 17 world-save checks. No Godot/Blockhold processes were live at resume. Next unresolved solo milestone is Standard balance: historical three-knight replay with two completed stone blocks lost wave two, crystal fell at 541.80s. Preserve historical diagnostics under .godot/standard-fortification-diagnostics-reset51; use current sources for future strategy measurements.

1 Dec: Standard strategy audit found finish_probe calls inherited guard_all after arm_two_more. That guard_all uses each knight's current_cell, overwriting earlier crystal defense anchors. Historical outcome includes this later repositioning. Next measurement should deliberately issue ordinary group Defend near crystal after reinforcements, using distinct reachable cells. No causal claim about defeat yet.

Dec09 measurement attempted on current source copy .godot/standard-crystal-group-dec09 using new diagnostics/crystal-group.gd. Attempt is INVALID: startup wave_director was null at natural_invasion_three_knights_test.gd:25, before checkpoint replay. Native logs output/run.log and run-error.log preserved. Original exec handle55941 lost when runtime was replaced. Dec15 process inspection found no Godot process. Do not count as gameplay defeat or rerun without fixing explicit Invasion initialization and isolated process APPDATA/LOCALAPPDATA. Original import invocation returned without waiting correctly, so ensure a waited editor import as well.

Dec15 crystal group CPU retry finished DEFEAT at548s,3/6 issued enemies defeated,three distinct crystal-near Defend orders accepted at419.8s. 44 checks passed,1 expected-victory assertion failed. End SaveLoad passed. Observation output/standard-crystal-group-observation.json. No live test process. Initialization fix only in diagnostic copy; original invalid log preserved.
