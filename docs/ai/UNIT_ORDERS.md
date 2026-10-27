# Rozkazy wybranych jednostek — BH-005

Wybierz jednostkę albo grupę LPM/prostokątem. Nad dolnymi kartami pojawia się
panel rozkazów z liczebnością cywilów i rycerzy. Żaden przycisk nie klika terenu
pod interfejsem. Pauza i utrata fokusu anulują niedokończone wskazanie punktu.

| Działanie | Zachowanie |
|---|---|
| Stop | Kończy rozpoczęty bezpieczny krok i czeka na nowy rozkaz; nie teleportuje |
| Broń punktu → LPM na teren | Rycerze idą do kotwicy i bronią jej w promieniu 6 m; wracają po utracie celu |
| PPM na wroga | Wybrani rycerze atakują konkretny trwały ID wroga; obcy/przyjazny cel jest odrzucany |
| Idź i atakuj → LPM na teren | Rycerze przechwytują dostępnych wrogów po drodze, po walce wracają do celu i bronią punktu |
| Uzbrój / F / PPM na stojak | Wybrani cywile rezerwują rzeczywiste miecze w dostępnych własnych stojakach |
| Do pracy | Cywil wznawia kolejkę; rycerz odkłada jeden fizyczny miecz i wraca do roli cywila bez leczenia |

Rozkazy bojowe panelu obejmują tylko rycerzy z zaznaczonej grupy. Stop i Do pracy
obejmują obie role. Każdy rycerz potrzebuje osobnego miecza; jeden zajęty stojak
nie może wyposażyć drugiego cywila. W normalnej partii F bez zaznaczenia nie
wybiera pierwszego pracownika za gracza. Dawny fallback pozostaje w demonstratorach
i trybie deweloperskim. Odłożony miecz jest umieszczany na wolnym sąsiednim polu;
brak miejsca odmawia zmiany klasy. Miecz można znowu dostarczyć do stojaka.
Ponowione Do pracy nie tworzy kolejnego miecza. To zachowanie zachowuje ilość
wyposażenia; trwałe ID wyposażenia w stojaku/na jednostce pozostają tematem M3.

Wszystkie działania przechodzą przez `GameCommand` wersji 3. Wersje 1 i 2
nadal są odczytywane z właściwym zakresem dawnych typów. Nowe typy 16–20 to
STOP, DEFEND, ATTACK, ATTACK_MOVE, RETURN_WORK. Walidacja grupy sprawdza całą
własność i wymagane role przed porzuceniem jakiegokolwiek zadania; dostępność
drogi może nadal dać częściowy wynik dla legalnych jednostek.

`unit_order` w rekordzie pracownika jest opcjonalnym DTO wersji 1, bez Node i
WeakRef: kind, cell, target_id. Odczyt zachowuje cały cel ruchu, obronę i atak,
nie tylko rozpoczęty krok. Stary snapshot domyślnie włącza AUTO. Zapis ataku
sprawdza powiązanie z żywym wrogim ID; ukończony cel przechodzi do AUTO.
Zwykły ruch nadal anuluje się przy utracie trasy — zapis nie wskrzesza takiego
rozkazu. Reset/spawn usuwa poprzednią intencję. Upadek i przerwania fizycznego
kroku mają pierwszeństwo przed AI; polecenia nie pozwalają uderzać w powietrzu.

Parametry promieni i zachowanie są autorskie dla obecnych dwóch ról Blockhold.
Nie wprowadzono formacji, lokalnego omijania ani pełnego katalogu postaw/klas.
Przeciwnicy nadal używają dotychczasowego EnemyAI, a render postaci pozostaje
zastępczy. To rozszerzenie istniejącej selekcji i ruchu, bez ponownej implementacji.

Testy akceptacji: `unit_order_test.gd` — format, cel/własność/role, zapis i budżet
mieczy; `unit_order_physics_test.gd` — prawdziwe dostarczenie miecza, promocja,
Stop w połowie kroku, obrona, atak, attack-move, odczyt trasy i ponowne wykorzystanie
odłożonego wyposażenia; `unit_order_input_test.gd` — rzeczywiste przyciski i PPM,
ochrona terenu pod UI, wybrany cywil i rezerwacja jednego miecza, pauza i obraz.
Szczegółowe wyniki są dopisywane do sekcji 12 planu po finalnej regresji.

Walidacja z 12.10.2026: **11 unikalnych zestawów PASS, 15 przebiegów,
553 asercje**. [Finalna granica poleceń](../../output/m2-orders-final-core.json),
[regresja zapisu/gospodarki/walki](../../output/m2-orders-regression.json),
[fizyka CPU](../../output/m2-orders-physics-final.json),
[fizyka i przyciski GPU](../../output/m2-orders-gpu-final.json),
[zaznaczanie GPU](../../output/m2-orders-input-second.json),
[raporty i logi](../../output/m2-orders-logs.zip), [panel](../../output/unit-orders.png).

Testy wykryły i poprawiły wznowienie zwykłego ruchu po utracie trasy oraz
pozostawienie starego celu po resecie. Panel przeniesiono nad dolne karty, aby
nie zasłaniał zaznaczanych jednostek. Miecz odkładany jest na wolnym polu,
zamiast wewnątrz kapsuły. Próbę ponownego zaopatrzenia wydłużono do 60 s:
pracownik legalnie wykonuje także HAUL łupu z wcześniejszych walk, zamiast
pomijać gospodarkę. Warunek końca attack-move czeka również na zmianę postawy
w następnym kroku fizyki. Pierwsze FAIL i błędy testowej diagnostyki/typów są
zachowane. Finalne zestawy nie mają błędów skryptu. Pełnej regresji ani
benchmarków nie powtarzano.
