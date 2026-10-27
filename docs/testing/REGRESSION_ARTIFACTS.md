# Preserving mutable PNG regression evidence

Implemented in main on17.10.2026. Before a run, the runner copies existing output PNGs
into its artifacts-before directory and records SHA256. After each suite it records
new/changed PNGs inside that profile, removed names and capture errors. Stable root
outputs remain the latest outputs. Existing stage archives include these run directories.

Copied bytes are checked against the observed source hash. A capture/copy inconsistency
fails the profile, including when the game itself printed PASS. This preserves the
existing timeout, early SCRIPT ERROR detection, source fingerprinting and private
APPDATA behavior. Test timing excludes artifact copying. Concurrent writers are
reported as changes observed during the interval; sole authorship is not asserted.

Seven fault scenarios and four real PNG-preservation scenarios passed before promotion,
including evidence after a script error and rejecting a deliberate copy failure.
Post-promotion CPU equipment_loadout plus GPU regeneration/LOS all PASS; two changed
PNGs and151 pre-run PNG copies were checked byte-for-byte against their recorded hashes.
[Acceptance](../../output/reset7-promotion-acceptance.json), [archive](../../output/reset7-promotion-evidence.zip).

The runner promotion changes only two PowerShell sources:423 fingerprints; game/test
GDScript matches the earlier32-profile422-source acceptance. Full217CPU/72GPU runs
are tracked separately. The prepared original-music candidate extends fingerprinting
to audio WAV files, but that later change is not yet applied. Earlier design notes
are preserved in .godot/reset7-docs-before.


## Równoległe CPU i GPU muszą mieć osobne katalogi projektu

Prywatne APPDATA/LOCALAPPDATA izolują zapis użytkownika, ale nie pliki pod res://output. Dwa procesy korzystające z tego samego --path nadal zapisują do tego samego katalogu zasobów. Obserwator plików może wtedy przypisać obraz równoległego GPU do raportu CPU. Hash potwierdza zawartość kopii; nie potwierdza jej producenta.

Uruchamiaj równoległe grupy z odrębnych, zgodnych hashami kopii projektu, jak pełne macierze headless/gpu. Przy wspólnym katalogu wykonuj grupy kolejno. Renderer headless i przypadkowo zaobserwowany PNG nie stanowią dowodu renderowania CPU.

W skupionej próbie reset31-attack-transition wykryto7takich dodatkowych kopii w raportach CPU. Oryginalne raporty i kopie zachowano. Odbiór wizualny używa wyłącznie7obrazów z rzeczywistych raportów GPU; szczegóły zawiera output/reset31-attack-transition-visual-review.json. Testy15CPU/5GPU wykonały własne asercje poprawnie; zduplikowanych kopii nie przedstawia się jako dodatkowych testów obrazu. Nie modyfikuj działających kontrolerów ani historycznych raportów, żeby usunąć tę obserwację.
