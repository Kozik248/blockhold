# Warunkowe modyfikatory pracy i przesłanianie metod referencji

Odczyt sześciu pełnych przepływów getterów z lokalnej instalacji Castle Story sprawdza sygnatury, flagi virtual/new-slot, rozgałęzienia i niezależne enumy. Żadna metoda gry nie jest wykonywana. Assembly-CSharp-firstpass.dll ma SHA-256 `6f11399f7350ccbca05efca7f47ccb3f041b7dac36ae5b1bb2f1ab5b457a9f31`; zgodność wersji instalacji z docelową 1.1.10a nadal wymaga potwierdzenia.

| Occupation.Job | get_JobSpeedBonus: Int32 | get_JobRangedCooldown: Float32 |
| --- | ---: | ---: |
| Builder (0) | 1 | 0.800000011920929 |
| Halberdier (1) | 1 | 0.800000011920929 |
| Knight (2) | -1 | 0.800000011920929 |
| Archer (3) | 1 | 0.6000000238418579 |
| Arbalist (4) | -1 | 1.0 |
| Alchemist (5) | 0 | 0.800000011920929 |
| Artificer (6) | -1 | 0.800000011920929 |

Tabela obowiązuje w getterach Profession dla instancji Builder. Dla pozostałych typów i nieobsługiwanych wartości pracy zwracane są odpowiednio 0 i Float32 0.800000011920929. Nie ustalono konsumentów tych wartości: kolumna szybkości nie oznacza metrów na sekundę, a kolumna cooldown nie potwierdza odstępu ataków w sekundach.

Bazowa wirtualna metoda Profession.get_ProjectileSpeedMultiplier zwraca 1.0. Builder ją przesłania: Occupation.Type.Archer (2) deleguje do CombatRules.get_ArrowSpeedMultiplier, którego wartości tutaj nie odczytano; inne kategorie wywołują bazowy getter. Occupation.Type.Archer (2) obejmuje także narzędzia nazwanych prac Arbalist, Alchemist i Artificer, zgodnie z osobno zweryfikowaną tabelą. Type.Archer (2) i Job.Archer (3) to różne dziedziny. Wartości bazowej 1.0 nie wolno przypisywać wszystkim żywym łucznikom.

Bazowe Profession.WillPursueWithRangeAttack zwraca false, natomiast override Magitron zwraca true. To ustalenie deklaracji metod, bez potwierdzenia polityki rzeczywistego pościgu i jej konsumentów. Nie aktywowano klas ani nie zmieniono parametrów Blockhold.

Czytnik odrzuca niepełne przepływy, obce symbole i sygnatury, skoki poza pełne pary literal/return, pomieszane domeny, niezgodne deklaracje i niepoprawne Float32. Testy obejmują niesortowaną kolejność celów switch, aby nie zamienić wyników między pracami.

[Raport z lokalizatorami](../../output/m0-installed-job-modifiers-reset31.json), [indeks 29 raportów / 70 źródeł](../../output/reference-evidence-index.json), [wyniki testów](../../output/reset31-python-with-job-modifiers-result.json). M0 i cały plan pozostają otwarte.
