# Wymiana map z ziarna

W menu głównym obok ziarna są przyciski Mapa ↓ (wczytaj) i Mapa ↑ (eksportuj). Tooltipy wyjaśniają kierunek. Eksport wymaga jawnego ziarna1–2147483647; puste pole nadal losuje dopiero przy Nowej Grze. Plik JSON zachowuje ziarno i jeden z trzech obecnych układów. Import zachowuje wybrany Sandbox/Invasion, profil Trening oraz slot zapisu; Nowa Gra uruchamia nową partię.

Format `blockhold.map-preset`, version1 i generator `blockhold.terrain.v1` przenosi tylko seed/layout. Nie zawiera jednostek, zapasów, ręcznie zmienionego terenu ani skryptów. Odtwarza teren przy tej samej obsługiwanej wersji generatora; nie jest zapisem partii ani edytorem map. Zmiana algorytmu generatora wymaga nowego identyfikatora lub jawnej migracji. Zgodność innych wersji silnika nie jest tu potwierdzona.

Walidacja odrzuca nieznany format, wersję i generator, dodatkowe pola, niewłaściwy seed/layout i pliki powyżej4096bajtów. Błąd importu zachowuje konfigurację. Eksport chroni aktywny profil użytkownika i istniejący plik.tmp; odmowa nadpisania oraz Escape niczego nie zapisują. Można wybrać nową nazwę pliku po nieudanym eksporcie. Uszkodzony.tmp nie jest automatycznie usuwany.

Odbiór642:4CPU/4GPU,60kontroli formatu,4anulowania i67wejścia natywnego;11obrazów obejrzanych. Cztery skale, wpisywanie nazw, import/export, odmowa nadpisania, błąd i ponowienie oraz zwykły start zaimportowanego Przesmyku z Treningiem. Wcześniejsze porażki późnego callbacku po anulowaniu i obcięcia Wyjdź zachowano. Kompaktowy wiersz ziarna usuwa obcięcie bez zmiany asercji.

[Odbiór](../../output/reset33-map-preset-acceptance.json).451 to inwentarz, nie pełny wynik. Edytor terenu i pełny M10 pozostają otwarte. Windows637 jest wcześniejszym pakietem do czasu osobnego odbioru642.

## Konkretne przyczyny odrzucenia

645 rozróżnia strukturę pliku, brakujące i obce pola, format, wersję, generator, ziarno, układ, składnię JSON oraz limit4096bajtów. Komunikaty wyjaśniają niezgodność i zachowanie poprzedniej konfiguracji. Eksport wskazuje osobno plik odzyskiwania.tmp albo ochronę aktywnych zapisów/ustawień i proponuje inną nazwę lub folder. Pole reason jest stabilnym kodem dla narzędzi; format udanych plików pozostajev1. Odbiór4CPU/4GPU,25nowychCPU i96GPU(zachowane67),15obejrzanych obrazów; [raport](../../output/reset34-map-preset-reasons-acceptance.json). Pełna644/453 trwa osobno,454 to nowy inwentarz.

Potwierdzenia operacji mapy są złote; błędy pozostają czerwone, także po wcześniejszym sukcesie. Zweryfikowano 6 zestawów CPU i 5 GPU, w tym 113 kontroli rzeczywistego wejścia mapy oraz 119 preferencji. Raport: output/reset34-menu-feedback-acceptance.json. To zakres menu, nie potwierdzenie całego planu.
