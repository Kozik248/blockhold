# M7: mniej pustych podpór w kolejce nawigacji

Stan: wdrożony przyrost, 15.10.2026. Nie jest to odbiór całego M7.

Długi benchmark bieżącego świata 128 × 64 × 128 wykazał 417 klatek
aktualizacji po usunięciu 4096 podpór. Kolejka zwykłego grafu rozwijała każdą
zmianę także do trzech niższych, pustych pól. Te pola nie miały punktów A*
i nie mogły stać się powierzchnią do chodzenia.

W raw batches zwykły graf pomija teraz AIR bez istniejącego punktu. Usunięta
podpora zachowuje istniejący punkt w kolejce, żeby usunąć jego krawędzie.
Pełna maska zmian grafu oblężenia pozostaje zachowana. Nowe bryły, stropy,
schody, zmiany w trakcie kolejnych faz oraz stare punkty nadal podlegają
aktualizacji. Nie zmieniono limitów operacji ani czasu, bariery publikacji,
kosztów A* i obsługi małych synchronicznych edycji.

W izolowanym CPU benchmarku liczba klatek spadła z 417 do 129 (około 69%).
Zmierzony czas ścienny przebudowy zmienił się z 2864 do 876 ms; maksymalny
slice po zmianie wyniósł 1,513 ms przy miękkim budżecie 1,5 ms.
Oba grafy zwykłe mają dokładnie te same 12288 punktów i krawędzie. Klatki są
klatkami renderowania headless, nie obietnicą FPS pełnej partii. Porównanie
czasu dotyczy tego sprzętu i syntetycznej fali zmian.

Uruchomienie dwóch wcześniej otwartych długich testów ujawniło nieaktualny
fixture benchmarku: pusty Node3D nie oferował reserve_resource_id, a asercja
2048 punktów pochodziła ze starszych wymiarów świata. Pierwotne błędy
zachowano. Izolowany host używa teraz produkcyjnego EntityRegistry; 120
oryginalnych próśb ma odrębne dodatnie ID. Liczba pozostałych podpór wynika
z aktualnych wymiarów. Poprawiony benchmark ma 138 sprawdzeń poprawności.
Large world przeszedł już przed zmianą nawigacji.

Raport CPU: [m7-empty-support-after.json](../../output/m7-empty-support-after.json),
7/7 PASS, source_changed=false. Obejmuje benchmark, porównanie z zimnym
odtworzeniem i grafem oblężenia, schody, magazyny, niskie pomosty oraz
wymagane podpory. Odbiór native: 3/3 PASS (grupy, flagi i powrót z mijanki). GPU: 3/3 PASS (niski pomost, kaskada podpór, powrót ruchu). Wszystkie trzy przebiegi source_changed=false. Skonsolidowany odbiór: [13 profili PASS, 0 FAIL](../../output/m7-empty-support-acceptance.json).
Oryginalny pomiar: [baseline](../../output/resume-2026-10-15-scale-baseline.json),
[metryki](../../output/resume-2026-10-15-scale-baseline-metrics.json).