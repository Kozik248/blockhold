# Blockhold — opis zmian

- Potwierdzenia importu/eksportu map są złote, błędy czerwone; komunikaty wyjaśniają niezgodny format, wersję, generator i problem zapisu.
- Cywil w drodze po opłacone wyposażenie może ustąpić w mijance bez utraty rezerwacji stojaka.

- Zapisany projekt można przemianować w osobnym oknie; zmiany pliku poza grą, błąd zapisu i anulowanie zachowują pozostałe układy.
- Biblioteka zachowuje istniejący plik odzyskiwania .tmp zamiast nadpisywać go podczas kolejnego zapisu; nieudany zapis pozostawia przechwycony układ do ponowienia.
- Zapis i usuwanie projektu zachowują zmiany biblioteki wykonane poza grą; zmieniony lub uszkodzony plik nie jest zastępowany nieaktualną kolekcją.
## 0.1.0-dev

- Dodano postawę Trzymaj pozycję: zakończenie rozpoczętego kroku i zwykła walka w obecnym zasięgu bez pościgu, trwały zapis oraz przycisk dla wybranych wojskowych.

- Usprawniono rezerwacje materiałów przy zamykaniu sceny i zmianie dojścia do palety, rozdzielono miejsca grupowego ataku oraz doprecyzowano automatyczną produkcję pierwszego miecza.

Wersja rozwojowa. To nie jest deklaracja ukończenia całej gry.

- Trzy wybierane autorskie mapy: Jedna wyspa, Archipelag pięciu wysp i Przesmyk z zachodnią osadą.
- Zwijany panel informacji zachowujący liczniki materiałów, kryształu i przeciwników.
- Wybór ziarna mapy, ręczne sloty z nazwami i miniaturami, autozapis oraz zachowanie profilu przy wczytaniu i restarcie.
- Cywil sprawdza wolną trasę odbioru składnika i preferuje wolne miejsce dostawy przed zabraniem ładunku.
- Odczytowa walidacja planu pierwszego wydobycia kamienia zachowuje dojście z wykopu do osady.
- Numer wersji widoczny w menu i zapisany w manifeście lokalnego wydania; opis zmian dołączony do pakietu obok informacji o silniku i dźwięku.

- Poradnik opisuje oszczędną kolejność dwóch magazynów i pierwszego miecza; długie instrukcje zachowują responsywny układ po zmianie skali interfejsu.

- Budowa zachowuje luźne surowce przy stanowisku; odczyt starszego zapisu przenosi zagłębione małe przedmioty na pobliską wolną podporę z zachowaniem ich tożsamości.

- Rycerze z rozkazem obrony reagują na wroga w swojej strefie także przed dotarciem do chwilowo zajętego punktu.

- Poradnik wyjaśnia automatyczne zamawianie miecza przez stojak; naturalna minimalna gospodarka, opłacone przezbrojenie i Save/Load mają powtarzalny test CPU/GPU. Obrona zachowuje zwykły odstęp skanowania po dotarciu do punktu.

Pełne partie i balans, biomy, kilka osad, kooperacja/PvP, edytor wymiany zawartości i test na drugim komputerze pozostają otwarte. Metadane aplikacji są oddzielne od wersji silnika Godot. Projekt nie zawiera przejętej muzyki ani grafiki Castle Story.

- Opcjonalny fundament kusznika: osobna klasa, model kuszy, fizyczne bełty i zapis amunicji, bez nowych produktów w domyślnym katalogu. Opis zaznaczenia aktualizuje się od razu po zmianie klasy lub jednostek.

- Planowanie Ataku uwzględnia koniec już rozpoczętego kroku wroga; rzeczywiste zasady kontaktu i obrażeń pozostają bez zmian.

- Projekty: dodano lokalny eksport i import pojedynczego układu JSON, numerowanie kopii przy kolizji nazw oraz ochronę bibliotek zmienionych lub uszkodzonych na dysku. Okno plików dopasowuje się do skali interfejsu; zatwierdzone plany nadal wymagają normalnej budowy i materiałów.

## Przyrost map i bibliotek642

- Zmiana nazwy i niezależne kopie projektów; zachowanie zmian zewnętrznych i plików odzyskiwania.
- Wczytywanie i eksport jawnego ziarna i układu mapy, z zachowaniem wybranego trybu, profilu i zapisów.

- Przycisk Edytor otwiera osobny warstwowy szkic terenu: malowanie, usuwanie, wybór obszaru oraz cofanie i ponawianie pociągnięć. Szkic nie ma jeszcze trwałego zapisu na dysk ani uruchomienia jako partii.
