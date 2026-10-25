# Opcjonalny profil Trening

Trening jest już wdrożony w bieżącej strukturze scripts/system, combat, ui i world. Wybór w menu, HUD, szczegóły zapisu i wynik rozróżniają profil. Start przekazuje ustawienia do sesji i fal, a Restart zachowuje profil, mapę i ziarno. Wydzielone WorldSaveSerializer i WorldCommandExecutor pozostają zachowane.

| Profil | Przygotowanie | Przerwa | Liczebność fal |
|---|---:|---:|---|
| Standard |300s|60s|2,4,6|
| Trening |900s|90s|1,2,3|

Są to autorskie parametry Blockhold, nie pomiary Castle Story. Wybór profilu nie dodaje materiałów, uzbrojenia ani zdrowia. Instrukcja gospodarki i obrony: PIERWSZA_PARTIA_TRENING.md.

## Zapis i zgodność

Standard zachowuje Sessionv2 sześć pól i Directorv1 dziewięć pól. LegacySessionv1 nadal działa bez faz fal. Nowy profil używa Sessionv3 siedem pól i Directorv2 dziesięć pól. Czasów i liczebności nie odczytujemy jako dowolnych parametrów z zapisu: oba ID muszą wskazywać tę samą zarejestrowaną konfigurację. Nieznane ID, niezgodne składniki i przekroczenie limitu są odrzucane przed odtwarzaniem świata. Odczyt starego Standard lub świata bez sesji czyści poprzedni wybór Trening. Sandbox normalizuje Standard.

## Aktualna weryfikacja CPU

Najnowsze polecenie użytkownika zezwala wyłącznie na CPU. Nie uruchamiamy testów GPU, renderowania ani eksportowego smoke GPU.

Po zgłoszonych dwóch błędach Hold odtworzono brakującą metodę WorkerAI.command_hold_position. Oba zestawy przeszły na bieżącym kodzie:25 kontroli wręcz i19 łucznika, raport output/cpu-hold-repair-20261024.json. Zachowano publiczny rozkaz oraz wydzielony WorkerOrdersExecution.

Audyt refaktoryzacji wykazał również brak odliczania czasu ponownego strzału. Przywrócono zegar w rzeczywistych krokach fizyki żywej, niewstrzymanej jednostki. Trwa powiązany zestaw8CPU: output/cpu-training-and-combat-20261024.json. Nie należy traktować częściowego raportu jako zamkniętego odbioru.

Pełna naturalna partia na zamrożonej kopii aktualnego kodu działa oddzielnie w headless: output/reset26-training-current-cpu-prepared.json. Wymaga zwykłego wydobycia, produkcji i pobrania wyposażenia przez4 obrońców, trzech fal oraz rzeczywistego Save/Load. Wynik pozostaje otwarty do ukończenia i sprawdzenia logów. Nie jest benchmarkiem FPS ani akceptacją wyglądu UI.

## Zachowane wcześniejsze dowody

Prywatny prototyp z globalnym nadpisaniem parametrów wygrał179 kontroli na siege.v1/12345: output/reset25-training-prototype-result.json. Nie stanowi odbioru finalnego schematu profilu.

Następnie zarejestrowany profil na prywatnym wcześniejszym kodzie wygrał obie naturalne partie CPU i GPU, po6 rzeczywistych przeciwników i3 fale, z normalnym zapisem i odczytem: output/reset25-training-registered-natural-result.json. To historyczne dowody wykonalności, nie odbiór bieżącej refaktoryzacji.

Wcześniejsze prywatne odbiory menu i4 skal interfejsu mają własne manifesty: output/reset25-training-ready-functional-acceptance.json i output/reset25-training-ready-visual-review.json. Obecne sprawdzenia CPU nie zastępują nowego odbioru obrazu. M1, wydanie aktualnego kodu i cały plan pozostają otwarte.


## Zakończone wyniki CPU po refaktoryzacji

CI15 przeszło15/15 na600 V1. Osobna pełna regresja tego samego kodu wykryła brak termiki po wydzieleniu craftingu; naprawiono go w module WorkerCraftingExecution. Kandydat i główny kod mają identyczne źródła600 V2. Trzy rzeczywiste testy CPU poprawki przeszły: kowadło131 kontroli, cykl życia pieca92 oraz zależności paliwowe107. Raport output/reset26-heat-refactor-cpu-acceptance.json. Stary czerwony przebieg pozostaje zachowany; poprawiona pełna regresja CPU czeka w kolejce.

Naturalna partia zarejestrowanego Treningu CPU zakończyła się zwycięstwem:180 kontroli bez błędów,6 rzeczywiście wydanych i pokonanych wrogów,3 fale, Kryształ100HP,1347.45s czasu gry, maksymalnie4 obrońców z oryginalnym dostarczonym wyposażeniem. Wykonano rzeczywisty odczyt w połowie przygotowań i po wyniku. Dowody: output/reset26-training-natural-cpu-result.json. Ten zamrożony przebieg599 poprzedza zmianę poradnika i późniejszą poprawkę termiki; nie jest odbiorem całego aktualnego600 V2 ani GPU.


Okno27, tylko CPU: przywrócono zabezpieczenie escrow przy zamykaniu sceny (3/3), CI20 zaliczył20 zestawów, a rozszerzony zwykły menu Load/Restart32 kontrole. Sześć dalszych łańcuchów produkcji i trzy cykle menu/Load/Restart104 kontrole także PASS. Nowa pełna naturalna partia na aktualnych601 źródłach z UID jest w toku w .godot/training-current-cpu-reset27; historycznego zwycięstwa599 nie należy przypisywać temu przebiegowi przed jego zakończeniem.


Okno27 — aktualizacja końcowego zakresu CPU: stara zamrożona295 zakończyła się283 PASS/12 FAIL na wcześniejszym kodzie; jej wyniki są historyczne. Nowa pełna296 na601 źródłach i550 metadanych UID działa pod kontrolerem84084 i weryfikatorem63500, ostatnio106/296, wynik końcowy nieznany. Nie zatrzymano wcześniejszych procesów. Bieżący świeży Trening na601 zakończył się DEFEAT:180 kontroli,1 błąd zwycięstwa,5/6 pokonanych, Kryształ0. Nie zastępuje go historyczne zwycięstwo599. Poprawny replay zwykłego Defend również przegrał; pierwszy replay był nieważny przez rozkaz podczas pauzy. Nowa świeża próba Defend przed warsztatami trwa, bez zmiany parametrów. Osobny kontrolowany przypadek wykazał planowanie marszu przez ciało celu pomimo wolnego obejścia; poprawka pozostaje prywatnym kandydatem do czasu pełnych ukierunkowanych kontroli CPU. Nie jest dowodem przyczyny przegranej. M0 ma162 statyczne powiązania/23 wyniki receptur,514 testów czytników PASS,26 raportów/70 plików. Automatyzacja sprawdza reset co godzinę; nadal tylko CPU. Cały plan, M1 i odbiór GPU pozostają otwarte.


Okno27 — wdrożono omijanie aktualnej i rozpoczętej komórki wroga w wyborze podejścia wojownika, rzeczywistym ruchu i objazdach ruchu przyjaznych. Ucieczka z zajętego magazynu również pomija zablokowanego pierwszego sąsiada. Nowy test melee_hostile_transit_physics_test.gd:30 kontroli PASS; cztery testy CPU kandydata PASS, wcześniejszy kandydat dodatkowo6/6 PASS. Pierwotny kontrolowany test28 miał1 błąd planowania drogi przez ciało celu. Odbiór output/reset27-melee-hostile-route-integrated-acceptance.json, kopia poprzednich plików i dowody zachowane. Aktualnie602 źródła/551 metadanych; trwająca pełna296 na wcześniejszych601 nie potwierdzi całego602. Nie zmieniono obrażeń, zasięgu ani formatu zapisów i nie wykazano przyczyny przegranej Treningu.


Zakończona świeża partia Trening601 z Broń punktu na otwartym przedpolu: VICTORY,175 kontroli/0 błędów,6/6 wrogów,3 fale, Kryształ100HP,1325.6833 sekund gry; cztery opłacone miecze246/254/255/265 i rzeczywisty Save/Load. Dowody output/reset27-training-front-defend-result.json/evidence.zip. Poprzednie przegrane i błędny replay zachowano. Nie jest to izolowany dowód przyczyny przegranej ani pełna partia aktualnego602 z późniejszą poprawką drogi. Pierwotny weryfikator zachowano wraz z błędem nazwy pliku; poprawiony osobny weryfikator odczytał rzeczywisty raport producenta i sprawdził źródła/metadane. Poradnik PIERWSZA_PARTIA_TRENING.md zaktualizowany wyłącznie w zmierzonym zakresie CPU.
