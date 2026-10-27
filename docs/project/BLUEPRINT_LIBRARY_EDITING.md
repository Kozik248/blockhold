# Edycja zapisanych projektów

W bibliotece Projekty wybierz układ i użyj „Zmień nazwę projektu…”. Okno wypełnia obecną nazwę; Zapisz nazwę lub Enter zatwierdza, Anuluj i Escape zamykają bez zapisu. Obowiązuje dotychczasowy limit1–64znaków i unikalność nazwy. Duplikat albo nieprawidłowy tekst pozostawia edytowalny szkic. Nieudany zapis zachowuje bibliotekę oraz wpisaną nazwę do ponowienia.

Potwierdzenie odczytuje aktualny plik. Zmiana kolejności i dodanie innych projektów nie giną. Wybrany projekt jest porównywany z pełnym zapamiętanym układem; zmienionego lub usuniętego poza grą projektu nie nadpisuje stara kopia. Uszkodzony plik blokuje dalsze zapisy i zachowuje bajty. Identyczna nazwa jest operacją bez zapisu, także gdy istnieje plik odzyskiwania.

Zmiana nazwy nie zmienia prefabów, kosztu, formatu biblioteki1 ani świata i ID. Osobno przechwycony układ pozostaje dostępny. Pauza, reset Save/Load, koniec sesji i zwykłe przejście do menu anulują otwarte okno. Osobny moduł `scripts/ui/blueprint_rename_tool.gd` obsługuje okno i szkic; czysta `Library.renamed` odpowiada za wartości kolekcji.

Odbiór635:7CPU/3GPU,40nowych kontroliCPU i64GPU,9obejrzanych obrazów. Sprawdzono cztery skale0.75/1/1.25/1.5, Unicode, zatwierdzenie myszą i Enter, anulowanie, konflikt zewnętrznego pliku, błąd zapisu i ponowienie, pauzę, Save/Load i normalne menu. Tryb budowania, obrót, dokładny świat i licznik ID pozostają niezmienione podczas pisania.

Sterownik testów używa [Input.parse_input_event](https://docs.godotengine.org/en/stable/classes/class_input.html#class-input-method-parse-input-event), z przeliczeniem współrzędnych do natywnego WindowID. Minimalny eksperyment na obecnym silniku w4skalach potwierdził, że bezpośrednie Viewport.push_input(Escape) nie uruchamia zamknięcia okna, a wejście przez Input je uruchamia. Nie wywołuje się callbacków przycisków. API [Window](https://docs.godotengine.org/en/stable/classes/class_window.html), [Viewport](https://docs.godotengine.org/en/stable/classes/class_viewport.html) i [AcceptDialog](https://docs.godotengine.org/en/stable/classes/class_acceptdialog.html) opisują użyte mechanizmy. Początkowego braku hover myszy nie uznano za w pełni wyjaśniony; nieudane próby zachowano, wszystkie92 wcześniejsze asercje wymiany pozostają.

[Odbiór](../../output/reset33-blueprint-rename-acceptance.json).446 to inwentarz635, nie ukończona macierz. Pełna628/441 działa oddzielnie. Pakiet Windows630 jest wcześniejszym wydaniem. Edytor map, pełny M10 i cały plan pozostają otwarte.


Duplikuj tworzy niezależną kopię wybranego projektu i wybiera ją na liście. Powtarzane nazwy otrzymują wolny przyrostek (2), (3) itd.; obowiązuje limit64 projektów i64znaków nazwy. Najnowszy odczyt pliku zachowuje zewnętrzne dodatki i odmawia kopiowania zmienionego/usuniętego źródła. Błąd zapisu zachowuje bibliotekę oraz plik odzyskiwania, pozwalając ponowić operację. Kopia nie ustawia konstrukcji w świecie ani nie przydziela ID. Odbiór637:8CPU/4GPU,57nowych kontroliGPU i8 obejrzanych obrazów. [Odbiór](../../output/reset33-blueprint-duplicate-acceptance.json). Windows630 nadal jest wcześniejszym pakietem.
