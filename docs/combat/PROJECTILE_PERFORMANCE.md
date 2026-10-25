# Kontakty pocisków: koszt i ochrona zmiany kontekstu

Wdrożono przyrost M5/M7 w468 monitorowanych źródłach. Nie zmienia on balansu, domyślnej zawartości, siatki fizyki ani własności zasobów. Zwykłe zapytanie Contact.trace zachowuje dotychczasową ścieżkę; wykonawca lotu korzysta z przygotowanej geometrii kapsuł i konserwatywnego odrzucania oddzielonych obrysów.

W obrębie pojedynczego wywołania advance odczyty aktorów, istniejących ID, fakcji, kapsuł i odwrotnych transformacji powstają raz. Migawka jest przypisana do konkretnego świata; nie jest zapisywana do Save ani utrzymywana między krokami. Po każdym zakończeniu pocisku, które może opublikować sygnały, kolejny pocisk dostaje świeży zestaw aktorów i osłon. Obejmuje to aktora utworzonego synchronicznie przez obserwatora poprzedniego trafienia. Terrain/Jolt nadal ustalają rzeczywiste osłony; zakres, kolejność remisów, przenikanie sojuszników i źródłowe ID pozostają dotychczasowe.

Numer rewizji wykonawcy zmienia się przy clear/restore. Po publikacji zasobu, przed obrażeniami i przed dalszym wykorzystaniem starego rekordu sprawdzane są rewizja oraz epoka świata. Odtworzenie pocisku pod tym samym ID nie pozwala starej iteracji ponownie go zakończyć, usunąć ani przestawić jego modelu. Nowy test11 kontraktów uzyskał9 błędów na zachowanym oryginalnym wykonawcy i0 po poprawce. Zachowane orakle są dokładnymi kopiami poprzednich plików, a nie zmodyfikowaną implementacją oczekiwanego wyniku.

Porównanie geometrii:2254 sprawdzenia, w tym2240 deterministycznych zapytań losowych/celowanych, kapsuły obracane, odbite, skalowane niejednorodnie i ścinane jako czysta geometria, odcinki zamknięte, styczności, remisy z terenem, granice świata, duplikaty, czysta tożsamość i niezgodny świat. Osobne istniejące testy sprawdzają natywne kapsuły oraz osłony fizyczne.

## Odbiór i pomiar

Kandydat:17 CPU i4 GPU PASS, wszystkie na tej samej migawce468 źródeł. Końcowy benchmark CPU/GPU uruchomiono kolejno po tych testach, bez konkurencyjnego obciążenia testami, z identycznym bajtowo fixture jak przed zmianą.50 opłaconych nieruchomych łuczników,100 nieruchomych wrogów,50 lotów,150 oryginalnych ID dokładnie raz, poprawna walidacja zapisu i zdrowie każdego wroga. Główna integracja:3 CPU i1 GPU PASS na dokładnie tych samych468 źródłach; natywny cykl łucznika161 CPU/172 GPU, nowy kontekst11, geometria2254. Import bez błędów skryptów. Nie wykonano pełnego aktualnego przebiegu310 zestawów ani dwóch długich testów.

| Tryb | p50 przed µs | p50 po µs | p95 po µs | maksimum po µs |
|---|---:|---:|---:|---:|
| CPU | 103727 | 12202 | 15377 | 74075 |
| GPU | 101090 | 11863 | 15721 | 76650 |

To czasy samego wykonawcy advance, bez AI, marszu, rozkazów i pełnej klatki. Nie są dowodem FPS bitwy. Mediana spadła około8.5 raza, ale pojedynczy krok masowego kończenia lotów nadal jest kosztowny (około74–77ms w tej próbie). Pełna ruchoma bitwa i dalsze budżetowanie/szeroki indeks przestrzenny pozostają otwarte. Historia niezaliczonego gęstego fixture reset9 pozostaje niezmieniona; jego założenia wymagają osobnej diagnostyki, nie usunięcia poprawnych kolizji.

Dowody: output/reset10-projectile-performance-prepared.json, output/reset10-performance-candidate-evidence.zip, output/reset10-performance-candidate-sources.zip, output/reset10-before-performance-sources.zip, output/resume-2026-10-19-reset10-acceptance.json. Strażnik .godot/apply_reset10_projectile_performance.py już zastosowany: nigdy go nie odtwarzać. Cały PLAN_CASTLE_STORY.md pozostaje otwarty.
