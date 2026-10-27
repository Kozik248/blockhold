# Trwałe zlecenia pracy — BH-004

Save/Load zachowuje ręczne ścinanie, pojedyncze partie produkcji, przyzwanie,
rozbiórkę i bezpośrednie zadania kopania. Każde kliknięcie produkcji lub
przyzwania pozostaje osobnym płatnym zleceniem. Powtórzone ścinanie, kopanie
i rozbiórka tego samego celu nadal odnoszą się do jednego zadania.
Narzędzie Kop tworzy istniejącą trwałą flagę; nie zapisuje jej ponownie jako
osobnego zlecenia MINE. BUILD, HAUL, dostawy stojaka i automatyczne zależności
produkcji odtwarzają się z projektów, zapasów i bieżącego zapotrzebowania.

Opcjonalne `task_intents` to lista DTO wersji 1:

| Pole | Znaczenie |
|---|---|
| id | Trwały ID ze wspólnego alokatora świata |
| kind | Istniejący typ zadania: MINE, CHOP_TREE, CRAFT_PLANKS/SWORD, SUMMON_WORKER, DECONSTRUCT |
| target_id / cell | ID drzewa/kryształu/konstrukcji i kotwica; naturalny teren ma ID 0 |
| material | Oryginalny typ wokselu dla kopania; pozostałe operacje mają 0 |
| quantity | Jedna pozostała operacja/partia, nie liczba produktów receptury |
| active / priority | Aktywność i priorytet od −10 do 10 |
| work_seconds | Częściowy, rzeczywiście wykonany czas pracy |

Nie zapisujemy właściciela zadania, InstanceId, WeakRef, tokenów rezerwacji
ani dawnego uchwytu Dictionary. Cel jest sprawdzany przez trwały ID, więc
zastępcza konstrukcja lub drzewo w tej samej komórce nie przejmują starej pracy.
Przyzwanie wymaga nadal własnego żywego kryształu, ścinanie własnego/neutralnego
drzewa. Nieaktualny cel usuwa intencję. Stan WORKING pracownika aktualizuje postęp
intencji; po odczycie pracownik dociera do miejsca pracy i kontynuuje ten czas.

Dostarczone składniki zachowują dotychczasowe pokwitowania zasobów: snapshot
odtwarza je jako fizyczne zwroty z tymi samymi ID. Niesiony składnik zostaje
ładunkiem tego samego pracownika, z tym samym ID. Pracownik najpierw odzyskuje
logistykę i odkłada ładunek; zlecenie rezerwuje dostępne składniki na nowo.
Żaden stary właściciel ani token nie wraca do kolejki. Dopiero komplet składników
i pozostały czas pracy pozwalają zużyć recepturę oraz wyprodukować wynik.

Nieaktywna intencja nie jest przydzielana i nie zamawia nowych zależności.
Wyższy priorytet wyprzedza bliższe zadanie; remis zachowuje dotychczasowy wybór
według odległości i kolejności. Pola są obecnie dostępne w modelu, bez nowego
edytora priorytetów w UI. Limit 4096 ręcznych zleceń odpowiada walidacji zapisu;
kolejne żądanie jest odrzucane bez wydania ID. Automatyczne zadania są osobne.

Walidacja całego dokumentu poprzedza teardown: typy, wersja, ilość, zakres
postępu/priorytetu, granice mapy, ID globalnie unikalne i zgodność celu z danymi
świata. Dwa ID intencji nie mogą ukryć zdublowanego ścinania/kopania/rozbiórki.
Zapis starszej wersji bez `task_intents` zachowuje dawną rekonstrukcję kolejki;
nie wymyślamy niezapisanych poleceń.

Walidacja z 12.10.2026: **15 unikalnych zestawów PASS, 23 zaliczone przebiegi,
916 asercji**. [Finalna kolejka](../../output/m2-intents-final.json) ma 44 sprawdzenia,
w tym limit, priorytet, aktywność, własność i migrację. [Produkcja CPU](../../output/m2-intents-physics.json)
i [GPU](../../output/m2-intents-physics-gpu.json) mają po 18: odczyt podczas dostawy
i częściowej pracy daje dokładnie jeden miecz z dwóch pierwotnych składników,
a spóźnione ukończenie nie daje kolejnego. [Ścinanie i przyzwanie](../../output/m2-intents-actions.json)
mają 15 sprawdzeń, z realnym dojściem, odczytem częściowej pracy, trzema kłodami
i jedną płatną nową jednostką. [Własność](../../output/m2-intents-ownership.json),
[migracje/zapis](../../output/m2-intents-migration-regression.json),
[pracownicy](../../output/m2-intents-workers-regression.json),
[raporty i logi](../../output/m2-intents-logs.zip).

Wcześniejsza regresja oczekiwała celowego kasowania ręcznych zleceń; ten kontrakt
zmienia BH-004. Nowe asercje sprawdzają zachowanie intencji i brak starych
rezerwacji, zachowując testy bilansu i własności. Historyczne fixture'y usuwają
nowe pole, którego poprzedni format nie miał. Pierwsze błędy fixture'a (koszt
Kuźni, flaga zamiast zadania) i wnioskowania typu testu zachowano w raportach.
Pełnej regresji ani benchmarków nie powtarzano.
