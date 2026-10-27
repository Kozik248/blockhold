# Kandydat fizycznych pocisków — jeszcze poza główną grą

Kopia `.godot/projectile-verification-reset9` powstała z451 sprawdzonych źródeł głównej gry. Główne źródła są zamrożone przez pełną regresję224CPU; pełne77GPU zakończyło się PASS na451 niezmienionych hashach. Żaden patch łucznika nie został jeszcze zastosowany do głównej gry. [Manifest](../../output/reset9-projectile-prepared.json), [źródła464 plików](../../output/reset9-projectile-candidate-sources.zip), [7CPU PASS](../../output/reset9-projectile-candidate-cpu-evidence.zip).

Kandydat wykonuje cały pierwszy cykl opcjonalnej klasy2: trzy normalne dostawy oryginalnych zasobów (łuk, hełm, pojedyncza strzała), rezerwacja i dojście, normalny Attack, osobny lot w autorytatywnej fizyce, pierwszy kontakt, obrażenie typowane i odzysk oryginalnego ID strzały. Po wystrzeleniu pozostaje wyłącznie trwały sprzęt; kolejny strzał wymaga fizycznego ponownego uzbrojenia. Śmierć lub powrót strzelca do pracy nie cofa wystrzelonego zasobu. Zapis zawiera aktywny pocisk i cooldown, a walidator sprawdza rozłączność wszystkich ID przed teardown. Nie ma domyślnych receptur ani domyślnego łucznika.

Nowy katalogv5 przechowuje jawny profil; wcześniejsze wersje i zwykły rycerz/halabardnik działają dalej. Parametry speed8, damage7.5, gravity0 w fixture są autorskie, poza domyślną zawartością i bez deklaracji zgodności runtime Castle Story. Jednorundowy zestaw jest pierwszym przyrostem, nie pełnym modelem kołczana, automatycznego przeładowania, wszystkich klas ani ukończeniem M5.

Kontakt porównuje logiczne AABB, przetransformowane kapsuły warstwy0 i granicę siatki. Remis terenu wygrywa z aktorem; remisy aktorów rozstrzyga istniejące ID bez alokacji. Jawny profil decyduje o przenikaniu sojuszników; sojusznik blokujący nie otrzymuje wrogich obrażeń. Zwykłe ciała gruntu/ładunku korzystają z raycastu Jolt. Pnie i części kryształu korzystają z rzeczywistych trójkątów autorskich wypukłych meshy, z pominięciem powiększonych obszarów kliknięć i koron liści. Nie dodano zniszczeń drzewa/kryształu od strzały. Krzywa jest dzielona na odcinki nie większe niż1/120s; nie jest to deklaracja dokładnego analitycznego CCD każdej paraboli.

Odbiór CPU:7 profili PASS na wspólnych464 źródłach, bez SCRIPT ERROR ani ERROR. W tym140 asercji natywnego cyklu,41 profilu/balistyki/walidacji,23 mieszanego kontaktu i5 kontaktu mesha. Sprawdzono również stary zestaw i halabardnika. Natywny cykl obejmuje12 uszkodzonych checkpointów, zamknięcie bramy po strzale, szybkość500 przeciw cienkiej bramie, sojusznika, chybienie, śmierć, powrót do pracy, pulę oczekujących dropów i rzeczywiste drzewo. Wczesne nieudane raporty zachowano; poprawiono typowaną listę aktorów, moment wejścia fixture do drzewa oraz brak kontaktu z pniem.

Trwa osobny8-profilowy przebieg GPU (sesja92631). Pierwszy natywny render PASS i obraz zostały obejrzane; model łuku/cięciwy, lecąca oryginalna strzała i selektor klasy działają. Przed odbiorem trzeba jeszcze pokazać licznik amunicji w stale widocznym tekście inspektora (obecnie tooltip), poprawić ogólny napis Rycerze przy innych klasach i przetestować rzeczywisty klik selektora przy czterech skalach. Nie zmieniać464 monitorowanych źródeł, dopóki aktualny przebieg GPU nie zakończy się. Potem wykonać spójne przekrojowe CPU/GPU i strażnik promocji na ukończonej bazie głównej gry.

Runner kandydata obejmuje również `.gdshader`/`.gdshaderinc`; pojedynczy istniejący shader ma dodatkowo hash w manifeście. Kopia zawiera zależności UID i ikonę. Główne451 fingerprintów nie zmieniło się. Nie odtwarzać zastosowanych patchy, nie uruchamiać drugiego celu ani nowych czatów.


## Odbiór końcowy kandydata, 19.10.2026

Wszystkie38CPU+15GPU PASS na identycznym kodzie produkcyjnym. Następnie rozszerzono wyłącznie test natywnego cyklu, bez zmiany produkcji:1CPU+1GPU PASS potwierdza pobranie odzyskanej strzały i trwałego sprzętu przez rzeczywistą logistykę, drugie dojście po zestaw i drugi realny strzał tym samym oryginalnym ID. Aktualny test ma161 asercji CPU i172 GPU. Najnowszy zestaw53 profili zastępuje dwie wcześniejsze wersje testu;55 to liczba surowych wykonań, nie unikalnych profili. Różnica snapshotów obejmuje tylko tests/archer_projectile_physics_test.gd; wszystkie pozostałe463 hashe są identyczne. To jawne mieszanie wersji jednego rozszerzonego testu, nie pełny aktualny przebieg308 zestawów. [Akceptacja](../../output/reset9-projectile-ready-acceptance.json), [aktualne źródła](../../output/reset9-projectile-recovery-sources.zip), [dowody](../../output/reset9-projectile-recovery-evidence.zip).

Licznik amunicji jest już widoczny bez tooltipa, globalny licznik mówi Wojsko, a prawdziwe kliknięcia selektora łucznika przechodzą skale0.75/1/1.25/1.5. [Aktualny obraz](../../output/reset9-archer-projectile-candidate.png) został obejrzany. Wcześniejsze uwagi o brakującym widocznym liczniku i trwających testach kandydata są historyczne.

Główna gra nadal ma451 źródeł i nie otrzymała kandydata.77GPU PASS jest ukończone;224CPU sesja57246 nadal trwa. Strażnik .godot/apply_reset9_projectiles.py sprawdza pełną bazę301 profili, aktualne464 hashe, wszystkie53 profile kandydata oraz dokładną różnicę wyłącznie testową i dwa świeże natywne przebiegi. Bez --apply tylko sprawdza gotowość. Po zakończeniu bazy i bez zmian użytkownika zastosować strażnik raz, zaimportować główny projekt i wykonać właściwe testy CPU/GPU integracji. Nie odtwarzać zastosowanych skryptów.

Najnowsza referencja:422 testy/49 źródeł Python,22 raporty/68 plików/260 nazwanych wpisów. REFERENCE_PROJECTILE_AMMO.md potwierdza licznik stanu postaci, a nie fizyczną pojemność kołczana. Jednorundowy model Blockhold nadal ma jawnie własne reguły; domyślna zawartość i pełny plan pozostają otwarte.


## Zastosowano do głównej gry

Strażnik został zastosowany raz, a główna integracja7CPU+3GPU PASS na464 źródłach. Wcześniejsze uwagi o niezaaplikowanym kandydacie są historyczne. Bieżący zakres i ograniczenia: [PROJECTILE_LIFECYCLE.md](PROJECTILE_LIFECYCLE.md).
