# Trzy skończone fale i wynik Invasion — BH-003

Nowa gra Invasion uruchamia autorski scenariusz Blockhold, wersja reguł 2.
Nie są to pomierzone parametry Castle Story ani końcowy balans ekonomii.

| Faza | Reguła |
|---|---|
| Przygotowanie | 300 s aktywnej symulacji po gotowości świata |
| Fala 1 / 2 / 3 | 2 / 4 / 6 przeciwników obecnego typu EnemyAI |
| Tworzenie grupy | Jeden wróg co 5 s; maksymalnie jeden na krok, bez nadrabiania długiej klatki |
| Oczekiwanie na rozstrzygnięcie | Ostatni żywy członek grupy blokuje zakończenie fali |
| Przerwa | 60 s po odparciu pierwszej i drugiej grupy |
| Finał | Odparcie trzeciej grupy daje zwycięstwo; utrata kryształu daje porażkę |

Spawner udostępnia tworzenie encji w punkcie wejścia wyspy i limit 8 żywych.
W nowej Invasion nie prowadzi już niezależnego timera. Nieudany spawn nie
zużywa składu: kierownik próbuje ponownie po 1 s. Zabudowane wejście nie daje
teleportu przez mur. Tworzenie wroga poza kierownikiem jest w tej sesji blokowane.

Kierownik śledzi żywych przeciwników przez trwałe ID. Śmierć w walce i utrata
przeciwnika w pustce rozstrzygają jego udział. Powtórzony sygnał nie nalicza wyniku
dwa razy. Deweloperskie usunięcie przez `despawn` powoduje zastąpienie członka
grupy i nie daje zwycięstwa ani punktu za pokonanie. Demonstratory oraz zapisy
BH-002 zachowują dawny timer. Narzędzie P nie przejmuje sterowania nowymi falami.

HUD pokazuje przygotowanie, numer fali, liczbę wysłanych/pozostałych przeciwników
i przerwę. Ekran zwycięstwa/porażki zamraża symulację. Wynik obejmuje aktywny czas,
liczbę odpartych fal, przybyłych i pokonanych wrogów oraz końcową populację i HP
kryształu. Restart działa również po zwycięstwie. Spóźniony cios nie zmienia
rozstrzygniętego zwycięstwa w porażkę.

`game_session` wersji 2 zapisuje wynik i wersję reguł. `wave_director` wersji 1
przechowuje fazę, numer fali, ukończone fale, odliczanie, liczbę wydanych członków,
liczniki przybyłych/pokonanych i `active_ids`. Nie zapisuje Node ani rezerwacji.
Walidacja przed teardown sprawdza spójny skład, powiązanie ID z żywymi wrogami,
zgodne zegary i zgodny wynik sesji/kierownika. Ukończona partia po odczycie
otwiera zamrożony wynik. BH-002 wersji 1 nadal odtwarza swój timer, także po
ponownym zapisie; restart przechodzi na reguły nowej partii.

Walidacja: **9 unikalnych zestawów PASS, 11 przebiegów, 484 asercje**.
Test kierownika ma 33 sprawdzenia. Integracja CPU 28 i GPU 30 obejmuje realne
EnemyAI, kroki fizyki, śmierci, zapis przy przygotowaniu/ataku/przerwie i odczyt
obu wyników, a także plik zapisu oraz wersję BH-002. Podglądy GPU sprawdzono.
Próba integracyjna przyspiesza zegary i zadaje kontrolowane obrażenia; nie jest
ręcznym przejściem całej gospodarki ani pomiarem czasu uzbrojenia obrony.

[Regresja CPU](../../output/m1-waves-regression.json),
[kierownik](../../output/m1-waves-director.json),
[integracja CPU](../../output/m1-waves-integration-second.json),
[start/restart GPU](../../output/m1-waves-session-gpu.json),
[wyniki GPU](../../output/m1-waves-gpu.json), [raporty i logi](../../output/m1-waves-logs.zip).

Pierwsze limity 180 s oraz diagnostyczne 120 s były za krótkie dla wielokrotnej
odbudowy świata 128×64×128. Finalne próby integracji trwały 234 s CPU i 217 s GPU;
raporty przerwań są zachowane. Pierwszy test opisu menu wystartował przed
aktualizacją podpisu i zakończył się FAIL; finalny wariant na GPU przeszedł 53
sprawdzenia. Pełnej regresji ani benchmarków nie powtarzano.
