# Referencja: szablony broni i wyposażenia

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

Zweryfikowano osiem szablonów z właściwymi uchwytami Lua i komponentami. Raport zapisuje lokalizatory, hashe i wybrane pola, bez eksportu modeli czy dźwięków. Używa tego samego pełnego sprawdzania długości i niezależnego nagłówka co [czytnik postaci](REFERENCE_CHARACTER_PREFABS.md).

| Uchwyt fabryki | Melee Range (pole) | Projectile Power (pole) | MinRange | MaxRange | AmmoCount |
|---|---:|---:|---:|---:|---:|
| fy_SwordProp | 2 | — | — | — | — |
| fy_MinitronHandletProp | 2 | 25.0 | 0.5 | 80.0 | 0 |
| fy_BowProp | — | 120.0 | 0.5 | 30.0 | 9999999 |
| fy_KnightHelmetProp | — | — | — | — | — |
| fy_ShieldProp | — | — | — | — | — |
| fy_ArbalistWeapon | — | 120.0 | 0.5 | 40.0 | 9999999 |
| fy_BiftronFistProp | 2 | 25.0 | 0.5 | 40.0 | 0 |
| fy_CorruptronClawProp | 2 | 25.0 | 0.5 | 20.0 | 5 |

Power pozostaje nazwanym polem szablonu, nie przypisano mu znaczenia obrażeń. Sama obecność ProjectileWeapon przy dłoni Minitrona lub pięści Biftrona nie oznacza aktywnego ataku dystansowego; istotne są profesja, amunicja i konfiguracja fabryki. effective_damage i runtime_projectile_enabled pozostają null. Statystyki semantyczne fabryk oraz modyfikatory poziomu i wyposażenia są nadal do pomiaru.

Zweryfikowano także rozróżnienie nazwy produktu i modelu: np. miecz używa uchwytu fy_SwordProp, a hełm rycerza fy_KnightHelmetProp. Nie dopasowywano nazw na oko ani nie utożsamiano siły pocisku z DPS.

Czytniki referencji mają obecnie 50 testów PASS (42 wcześniejsze i osiem nowych). Rzeczywisty odczyt ośmiu szablonów oraz powtórny odczyt pięciu postaci zakończyły się poprawnie.

    python tools/read_reference_gear.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-gear-prefabs.json

[Dane i lokalizatory](../../output/m0-installed-gear-prefabs.json), [testy i hashe narzędzi](../../output/m0-reference-gear-tests.json).

Uzupełnienie: [REFERENCE_SEMANTIC_STATISTICS.md](REFERENCE_SEMANTIC_STATISTICS.md) odczytuje 23 opisy semantyczne, rzeczywiste pola obrażeń sprzętu oraz ścieżkę Protection do bonusu HP. Efektywne parametry runtime nadal wymagają weryfikacji.

Rozszerzenie odczytu sprzętu: opcjonalne `--all-equipment` potwierdziło
komponenty tych samych 23 kluczy, również ArtificerShot/ThrowableBomb/
WarlockBlast i narzędzi cywila. Domyślny zakres 8 zachowano. Power,
zasięgi i AmmoCount pozostają polami prefabów; nie zastępują efektywnych
obrażeń ani stanu po wyposażeniu. Końcowa regresja czytników: 70 testów
PASS. [Fakty](../../output/m0-installed-expanded-gear-prefabs.json),
[testy](../../output/m0-expanded-gear-tests.json),
[opis](REFERENCE_SEMANTIC_STATISTICS.md).
