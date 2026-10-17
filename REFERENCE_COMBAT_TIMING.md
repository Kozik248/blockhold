# Jednostka cooldownu ataku w zainstalowanej referencji

Czytnik `tools/read_reference_combat_timing.py` potwierdził sześć przepływów
z metadanych Assembly-CSharp-firstpass.dll, SHA-256
6f11399f7350ccbca05efca7f47ccb3f041b7dac36ae5b1bb2f1ab5b457a9f31.
Nie wykonywano metod gry ani nie wyeksportowano jej kodu lub zasobów.

| Zależność | Potwierdzony fakt | RVA |
| --- | --- | --- |
| RandomizedAttackCooldown | AttackCooldown + Random.Range(-randomness, randomness), przeciążenie Int32 | 821336 |
| AttackLoop | getter trafia do Motus.Behavior.Node.WaitForTicks | 762144 |
| AttackInfo.NextFrame | CurrentFrame += 1 | 767732 |
| AttackInfo.Strike | NextAttackFrame = CurrentFrame + RandomizedAttackCooldown | 767748 |
| Mnożnik szybkości poziomu | 1 + max(level - 1, 0) × 0.3 | 824512 |
| Zmiana poziomu | RoundToInt(factory_template.AttackCooldown / multiplier) | 821372 |

To rozstrzyga jednostkę odczytanych wcześniej AttackCooldown75/200 jako
licznik ticków zachowania w tych miejscach konsumpcji. Częstotliwość
runtime pozostaje niezmierzona: nie utożsamiono jej z FPS renderera,
Godotem ani 60 Hz. Sekundy i efektywne interwały pozostają null.

Strike wywołuje DoStrike, odrzuca wynik i ustala kolejny termin; sam ten
przepływ nie dowodzi udanego trafienia. Setter poziomu bierze podstawę
z fabryki, dzięki czemu nie dzieli ponownie wcześniej zmodyfikowanego
cooldownu przy kolejnych wywołaniach. Nie odczytano bieżącego poziomu lub
losowania konkretnego aktora. Dane prototypu nie zostały przestrojone.

Czytnik wymaga dokładnych instrukcji i symboli dla interpretowanych
prostych metod. Końcowy przepływ settera odrzuca skoki do jego wnętrza;
pozostałe gałęzie wyglądu/ruchu nie są interpretowane. Sprawdzana jest
sygnatura przeciążenia Random.Range(Int32,Int32), nie sama nazwa.

Wyniki: `output/m0-installed-combat-timing.json`. Nowych 16 testów bada
odmienne pola, zegary, przeciążenie float, mnożenie zamiast dzielenia,
źródło fabryki, dodatkowe skutki i skoki do wnętrza przepływu. Wspólna
regresja wszystkich ośmiu czytników: 89 testów PASS; źródła i hashe
zapisano w `output/m0-combat-timing-tests.json`.
