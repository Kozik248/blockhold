# Zmienne właściwości reguł walki referencji

Czytnik `tools/read_reference_combat_rule_bridges.py` sprawdza22 pełne metody:11 par getter/setter klasy Brix.Game.Rules.CombatRules. Każda para odczytuje i zapisuje dokładnie to samo, niezależnie sprawdzone pole statyczne. Sygnatury deklaracji metod i pól są zgodne; pola nie mają flag literal ani init-only. Nie wykonano żadnej metody gry.

| Typ deklaracji | Właściwości |
| --- | --- |
| Float32 | UnitToUnitDamageMultiplier, UnitToObjectDamageMultiplier, UnitToVoxelDamageMultiplier, BiftronToObjectDamageMultiplier |
| Float32 | ArrowDamageMultiplier, ArrowSpeedMultiplier, ArrowInaccuracy, ArrowAimTime |
| Boolean | UseMagicArrows, ArrowShootThroughAllies, StoneKnockback |

Gettery zwracają bieżącą zawartość pola, a settery przypisują argument bez dodatkowej walidacji w tych metodach. Nie ustalono wartości aktywnej konfiguracji, kolejności wywołań, dopuszczalnych dziedzin wejścia ani konsumentów. Brak clamp w setterze nie dowodzi, że dowolne wartości są osiągalne w normalnej grze. Nazwy AimTime/Inaccuracy nie ustanawiają samodzielnie jednostek i wzorów działania.

[Override Builder](REFERENCE_JOB_MODIFIERS.md) dla kategorii Archer deleguje właśnie do get_ArrowSpeedMultiplier. To odczyt zmiennego pola, więc bazowej wartości Profession1.0 nie można uznać za uniwersalną szybkość pocisków łuczników. Efektywne wartości pozostają null. Domyślne parametry i dostępność klas w Blockhold nie zostały zmienione.

Odczyt dotyczy DLL SHA-256 `6f11399f7350ccbca05efca7f47ccb3f041b7dac36ae5b1bb2f1ab5b457a9f31`. Powiązanie konkretnej instalacji z docelową wersją1.1.10a i obserwacje runtime nadal wymagają osobnych dowodów.

[Raport z lokalizatorami](../../output/m0-installed-combat-rule-bridges-reset31.json), [indeks30raportów/70plików](../../output/reference-evidence-index.json), [618 testów Python](../../output/reset31-python-with-rule-bridges-result.json). Nowych9testów odrzuca zamianę siostrzanych reguł, dodatkowe efekty, pola instancji, brakujące/zdublowane deklaracje i niezgodne typy lub mutowalność. M0 oraz cały plan pozostają otwarte.
