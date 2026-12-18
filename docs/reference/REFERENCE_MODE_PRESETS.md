# Referencja: konfiguracje trybów i presety

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

Odczytano bazowe sv_Settings i Characters dla Invasion i Conquest oraz 18 plików presetów (8 i 10). To dosłowne fakty z instalacji, bez wykonywania Lua i bez obserwacji aktualnie wybranego presetu. Raport zachowuje osobno bazę, nadpisania oraz konfigurację, która wynikałaby z wybrania danego presetu.

Pliki presetów używają końcowych przecinków. Czytnik usuwa je jedynie poza napisami i odrzuca duplikaty kluczy, niepoprawny tryb/schema, wartości niefinitywne i dynamiczne wyrażenia Lua. Brak flagi wyboru domyślnego pozostaje null, zamiast domyślania się jej znaczenia.

| Tryb / preset | Początkowi cywile | Początkowi rycerze | Początkowi łucznicy | Wartości interwałów z pliku |
|---|---:|---:|---:|---|
| invasion / ##mode_invasion_preset_coop_easy | 4 | 1 | 1 | waveDuration=720, firstWaveDurationBonus=480 |
| invasion / ##mode_invasion_preset_coop_hard | 5 | 0 | 0 | waveDuration=480, firstWaveDurationBonus=240 |
| invasion / ##mode_invasion_preset_coop_normallightsout | 5 | 0 | 0 | waveDuration=600, firstWaveDurationBonus=300 |
| invasion / ##mode_invasion_preset_coop_normal | 5 | 0 | 0 | waveDuration=600, firstWaveDurationBonus=300 |
| invasion / ##mode_invasion_preset_easy | 4 | 1 | 1 | waveDuration=720, firstWaveDurationBonus=480 |
| invasion / ##mode_invasion_preset_hard | 5 | 0 | 0 | waveDuration=480, firstWaveDurationBonus=240 |
| invasion / ##mode_invasion_preset_normallightsout | 5 | 0 | 0 | waveDuration=600, firstWaveDurationBonus=300 |
| invasion / ##mode_invasion_preset_normal | 5 | 0 | 0 | waveDuration=600, firstWaveDurationBonus=300 |
| conquest / ##mode_conquest_preset_coopeasy | 5 | 1 | 1 | playerAttackInterval=900, firstWaveDurationBonus=300, neutralAttackInterval=480 |
| conquest / ##mode_conquest_preset_coophard | 5 | 0 | 0 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=180 |
| conquest / ##mode_conquest_preset_coopnormallightsout | 5 | 0 | 0 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=300 |
| conquest / ##mode_conquest_preset_coopnormal | 5 | 0 | 0 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=300 |
| conquest / ##mode_conquest_preset_easy | 5 | 1 | 1 | playerAttackInterval=900, firstWaveDurationBonus=300, neutralAttackInterval=480 |
| conquest / ##mode_conquest_preset_hard | 5 | 0 | 0 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=180 |
| conquest / ##mode_conquest_preset_normallightsout | 5 | 0 | 0 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=300 |
| conquest / ##mode_conquest_preset_normal | 5 | 0 | 0 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=300 |
| conquest / ##mode_conquest_preset_pve | 5 | 1 | 1 | playerAttackInterval=900, firstWaveDurationBonus=0, neutralAttackInterval=60 |
| conquest / ##mode_conquest_preset_versus | 6 | 0 | 0 | playerAttackInterval=600, firstWaveDurationBonus=300, neutralAttackInterval=60 |

| Postać | Koszt budżetu Invasion | Koszt budżetu Conquest |
|---|---:|---:|
| Bricktron | 1.0 | 1.0 |
| Corruptron | 5.0 | 3.0 |
| Biftron | 20.0 | 12.0 |
| Minitron | 3.0 | 1.5 |
| Magitron | 30.0 | 18.0 |

Koszt budżetu najazdu nie jest HP, obrażeniami ani ceną wyposażenia. Przykładowo Minitron ma koszt 3 w Invasion i 1.5 w Conquest; nie należy kopiować tych liczb do statystyk walki.

Wartości bazowe mogą różnić się od domyślnego presetu. Przykład: Invasion/config.lua deklaruje waveDuration=480, podczas gdy preset Normal nadpisuje go na 600 i bonus pierwszej fali na 300. Conquest Normal nadpisuje playerAttackInterval na 900, bonus na 0 i neutralAttackInterval na 300. Raport nie twierdzi, że aktualna rozgrywka używa tych presetów.

Aktualne mode_rules.gd jawnie zawiera autorskie parametry demonstratora. Odczyt nie zmienia reguł ani zapisów; pełna integracja profili, klas przeciwników i Conquest pozostaje otwarta w M1/M5/M6. Nie odtworzono tutaj losowego doboru najazdów lub właściwości postaci.

Czytniki referencji: 35 testów PASS (wcześniejsze 27 oraz 8 nowych presetów). Rzeczywisty odczyt wykrył 18 presetów i dwie tabele kosztów.

    python tools/read_reference_modes.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-mode-presets.json

[Dane i hashe źródeł](../../output/m0-installed-mode-presets.json), [testy](../../output/m0-reference-mode-tests.json).
