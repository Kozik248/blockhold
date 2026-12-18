# Semantyczne statystyki wyposażenia referencji M0

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

Czytnik odnalazł 23 definicje wyposażenia/narzędzi w `level5` dostępnej
instalacji Castle Story. Liczby pochodzą z `Brix.Game.Semantique.Apparence`,
z tekstu JSON `_dicoAdjectifs.adjectives`. To inne dane niż wcześniejsze
pola komponentów broni: `ProjectileWeapon.Power=120` nie oznacza obrażeń.

`$type` jest traktowane wyłącznie jako tekst. Czytnik nie tworzy obiektów
CLR, nie wykonuje delegatów i nie eksportuje profili ani zasobów gry.
Weryfikuje pełną długość komponentu, niezależny nagłówek Unity, oba pola
ilości `_valeur`/`valeur`, unikatowość oraz listę dozwolonych typów.

| Klucz fabryki | Zapisane statystyki liczbowe |
|---|---|
| `fy_SwordProp` | MeleeDamage=24, MeleeWeight=2, BlockBreaking=25 |
| `fy_AlchemistHat` | RangePrecision=60 |
| `fy_HalberdierHelmet` | Protection=150 |
| `fy_HammerProp` | ToolSmithing=60, BlockRepair=60, BlockBreaking=55 |
| `fy_WarlockBlast` | RangeDamage=180, RangePrecision=60 |
| `fy_HalberdierWeapon` | MeleeDamage=32, MeleeWeight=2, BlockBreaking=25, StaminaBonus=100 |
| `fy_PickaxeProp` | BlockBreaking=60, MineralHarvesting=60 |
| `fy_MinitronHandletProp` | MeleeDamage=10, RangePrecision=60, RangeDamage=10, MeleeWeight=2, VisionDistance=10, BlockBreaking=8 |
| `fy_ArtificerHat` | RangePrecision=60 |
| `fy_AlchemistBackpack` | VisionDistance=25, RangeDamage=1, RangePrecision=180, RangeAmmunition=10 |
| `fy_ArtificerPouch` | VisionDistance=25 |
| `fy_ArcherCapProp` | VisionDistance=25, Encombrement=6 |
| `fy_ArtificerWeapon` | RangePrecision=180, RangeAmmunition=10, RangeDamage=1 |
| `fy_ArbalistPouch` | VisionDistance=35 |
| `fy_BowProp` | RangeDamage=36, RangePrecision=60 |
| `fy_KnightHelmetProp` | Protection=250 |
| `fy_QuiverProp` | RangePrecision=10, RangeAmmunition=10 |
| `fy_ShieldProp` | BlockAngle=180, Protection=100, StaminaBonus=200 |
| `fy_ArbalistHat` | RangePrecision=60, Protection=150 |
| `fy_ArbalistWeapon` | RangePrecision=180, RangeAmmunition=10, RangeDamage=70 |
| `fy_AxeProp` | WoodCutting=60 |
| `fy_BiftronFistProp` | MeleeDamage=120, RangeDamage=10, RangePrecision=60, MeleeWeight=8, VisionDistance=10, BlockBreaking=1000 |
| `fy_CorruptronClawProp` | MeleeDamage=15, RangePrecision=60, RangeDamage=10, MeleeWeight=2, VisionDistance=10, BlockBreaking=12 |

Nazwy `ToolSmithing`, `WoodCutting`, `MineralHarvesting`, `BlockRepair` i
`Encombrement` pozostają surowymi wielkościami. Czytnik nie przelicza ich
na sekundy pracy, udźwig ani tempo produkcji. `RangeAmmunition` nie dowodzi
obecnego zapasu amunicji po inicjalizacji.

Odczyt instrukcji CIL potwierdza następujące zależności:

- `Profession.get_MeleeDamage` (RVA824408) pobiera `MeleeDamage`, stosuje
  minimum 12, mnożnik reguł obrażeń jednostka–jednostka oraz mnożnik poziomu,
  a potem `Mathf.RoundToInt`.
- Mnożnik poziomu walki wręcz (RVA824448) to
  `1 + max(level - 1, 0) * 0.2`.
- `get_RangeDamage` (RVA824596) mnoży `RangeDamage` przez regułę obrażeń
  jednostka–jednostka i zaokrągla; ta ścieżka nie dodaje mnożnika poziomu.
- `Toolbag.CompileToolStatistics` (RVA907092) przekazuje `Protection` do
  `SetHpBonus`, a `StaminaBonus` do `SetStaminaBonus`; brak statystyki daje 0.
  **Protection nie jest tu procentowym zmniejszeniem obrażeń.**
- Obie metody bonusu (RVA824280/824344) ustawiają maksimum według
  `(maksimum prefabu Factory.Peek + dostarczony bonus) * poziom postaci`.

To odczyt ścisłych ścieżek metadanych, a nie pomiar działającego starcia.
Nie ustalono wartości mnożnika reguł i poziomu dla konkretnej rozgrywki,
pełnego łączenia wszystkich opisów sprzętu, warunków blokowania ani
specjalnych efektów czarów. W raporcie efektywne obrażenia, HP i poziom
runtime pozostają `null`. `RangeDamage=1` artificera/alchemika nie stanowi
pomiaru siły ich efektów specjalnych. Minitron ma zapisane MeleeDamage10,
ale getter zawiera minimum12; nie można bezpośrednio podstawić 10 jako
ostatecznego ciosu.

Użytkowa gospodarka i parametry walki Blockhold nie zostały automatycznie
przeskalowane tymi liczbami. Do wiernego wdrożenia potrzebne są jeszcze
reguły inicjalizacji, wyposażenie, poziomy i pomiary zachowania.

Polecenie odtwarzające raport:

```powershell
python tools/read_reference_semantics.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-semantic-statistics.json
```

Osiem poprzednich szablonów komponentów nadal ma osobny raport; ten etap
uzupełnia lukę danych opisów semantycznych. Czytnik posiada 19 testów,
w tym odrzucanie obcego `$type`, powtórzonych pól JSON, niezgodnych ilości,
zmienionych instrukcji konsumenta i błędnego rozgałęzienia bonusu. Łącznie
wszystkie czytniki referencji: **73 testy PASS**.
[Raport faktów](../../output/m0-installed-semantic-statistics.json),
[testy i hashe narzędzi](../../output/m0-health-initialization-tests.json).

Opcja `--all-equipment` dotychczasowego czytnika komponentów obejmuje te
same 23 klucze; domyślny zakres ośmiu pozostaje zgodny. Rozszerzony raport
pozwala powiązać opisy z fizycznymi komponentami, w tym pociskami casterów.

| Fabryka wyposażenia | Power | MinRange / MaxRange | AmmoCount | Klucz amunicji |
|---|---:|---|---:|---|
| `fy_WarlockBlast` | 35.0 | 0.5 / 30.0 | 9999999 | `Test.WarlockBlast` |
| `fy_MinitronHandletProp` | 25.0 | 0.5 / 80.0 | 0 | `RawResources.RawStone` |
| `fy_AlchemistBackpack` | 20.0 | 5.0 / 20.0 | 3 | `Test.ThrowableBomb` |
| `fy_ArtificerWeapon` | 60.0 | 0.5 / 20.0 | 0 | `Test.ArtificerShot` |
| `fy_BowProp` | 120.0 | 0.5 / 30.0 | 9999999 | `Test.Arrow` |
| `fy_ArbalistWeapon` | 120.0 | 0.5 / 40.0 | 9999999 | `Test.Bolt` |
| `fy_BiftronFistProp` | 25.0 | 0.5 / 40.0 | 0 | `Test.ThrowableRockBig` |
| `fy_CorruptronClawProp` | 25.0 | 0.5 / 20.0 | 5 | `Test.ThrowableRock` |

Wartości `AmmoCount` są zapisane w szablonie, nie odczytane po założeniu
całego zestawu. Np. zero dla ArtificerWeapon nie dowodzi, że artificer
nie strzela: pozostały sprzęt i inicjalizacja mogą zmienić stan. Sam
komponent pocisku u przeciwnika nie dowodzi aktywnego ataku dystansowego.
[23 szablony komponentów](../../output/m0-installed-expanded-gear-prefabs.json).

Dodatkowy odczyt inicjalizacji i setterów wyjaśnia, dlaczego `_hp=3` z
prefabu nie jest dowodem początkowego zdrowia jednostki. `DamageReceiver.Awake`
(RVA1163244) przy pustym `_lastDamageTimestamp` ustawia HP ze `_maxHP`.
Nie potwierdzono tego warunku w działającym, konkretnym zapisie gry.

Zmiana maksimum HP (RVA1162860) i staminy (RVA1159876) jest pomijana,
gdy nowe maksimum jest równe poprzedniemu. W przeciwnym razie aktualny
stan przechodzi przez:

`clamp(current_before + new_maximum - old_maximum, 1, new_maximum)`.

To zachowanie zachowuje brakującą liczbę punktów z dolnym ograniczeniem 1,
a nie procent zapełnienia. Nie jest bezwarunkowym leczeniem do pełna przy
zmianie sprzętu. Ostateczny stan postaci po wszystkich callbackach nadal
wymaga obserwacji runtime. Ścisłe testy pilnują także celu skoku pomijającego
setter i wartości dolnego ograniczenia.
