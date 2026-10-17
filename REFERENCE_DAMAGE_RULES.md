# Zweryfikowane odporności i regeneracja — etap obliczeń

Czytnik `tools/read_reference_damage_rules.py` sprawdza10 metod oraz7
stałych DamageType w tej samej bibliotece referencji. Raport zachowuje hash
źródła i RVA, bez kopii kodu/zasobów oraz bez uruchamiania metod gry.

| DamageType | ID | Pole odporności w ApplyResistances |
| --- | ---: | --- |
| Melee | 0 | _meleeResistance |
| Piercing | 1 | _piercingResistance |
| Explosive | 2 | _explosiveResistance |
| Suicide | 3 | bez skalowania |
| Magical | 4 | _magicResistance |
| Siege | 5 | _siegeResistance |
| Absolute | 6 | bez skalowania |

Dla pięciu pól ten etap zwraca incoming_damage × (1 - resistance).
Suicide, Absolute i nieobsłużony typ przechodzą bez skalowania.
Nie jest to cały pipeline obrażeń: blokowanie, reakcje, pozostałe
mnożniki, inicjalizacja i faktyczne statystyki runtime są osobnymi sprawami.
Nie utożsamiono Protection z tymi polami; wcześniej potwierdzono jego
powiązanie z bonusowym maksimum HP.

Timestamp.Delta bierze Unity Time.time minus zapisany timestamp; Reset
ustawia początek na Time.time i zeruje wiek. API5.6 określa Time.time
jako sekundy czasu gry, a timeScale reguluje upływ czasu. To identyfikacja
zegara, bez pomiaru częstotliwości BrixFixedUpdate lub pauzy Castle Story.
Źródła: [Unity5.6 Time.time](https://docs.unity3d.com/560/Documentation/ScriptReference/Time-time.html),
[Time.timeScale](https://docs.unity3d.com/560/Documentation/ScriptReference/Time-timeScale.html).

BrixFixedUpdate wymaga własnego regen !=0 i upływu co najmniej1 względem
ostatniego sprawdzenia. Dodatnia wartość leczy o własne _regenPerSecond
po ścisłym last_damage_delta > _delayBeforeRegenPops. Sprawdzenie resetuje
znacznik regeneracji; nie ma pętli nadrabiającej wiele utraconych sekund.
Ujemna wartość zamiast tego przekazuje -regen do ApplyDamage. Getter
EffectiveRegen osobno daje max(aura, własny regen), ale ten odczytany
BrixFixedUpdate korzysta z własnego pola; nie przypisano mu działania aury.

Heal obu receiverów resetuje znacznik leczenia i żąda CurrentHP+amount.
Setter HP ogranicza żądanie do [0,MaxHP] oraz zapisuje sieciowe HP tylko
po zmianie. Nie oznacza to obserwacji leczenia konkretnego żywego aktora:
harmonogram, serwer, stan życia i runtime prefabów pozostają niezmierzone.
Nie zmieniono prototypowych int HP, balansu ani zasad płatnego uzbrojenia.

Wyniki: `output/m0-installed-damage-rules.json`. Nowych16 testów bada
mapowanie magic/explosive, gałęzie domyślne, znak wzoru, ścisłość opóźnienia,
skoki omijające delay, brak nadrabiania, clamp HP i czas gry. Wszystkie11
czytników:133 testy PASS; `output/m0-damage-rules-tests.json` zawiera hashe22
plików czytników/testów.
