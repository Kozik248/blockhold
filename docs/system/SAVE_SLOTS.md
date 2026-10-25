# Sloty zapisu i autozapis

W menu głównym oraz w pauzie wybierz Slot 1, Slot 2, Slot 3 albo Autozapis.
Zapisz i Wczytaj dotyczą wybranego slotu. Pusty slot ma wyłączony odczyt.
Autozapis można wczytać; przycisk ręcznego zapisu pozostaje wyłączony.

Przełącznik „Autozapis 5 min” jest domyślnie włączony. Odliczanie obejmuje
tylko aktywną normalną partię. Menu, generowanie świata, pauza, demonstratory,
trwająca transakcja i zakończona sesja nie doliczają czasu. Nowa scena lub
cofnięcie zegara sesji zerują odliczanie; timer nie jest częścią checkpointu.
Nie ma zaległych wielokrotnych zapisów po długiej klatce. Komunikat wyniku
pojawia się w istniejącym pasku statusu. Wybrany slot ręczny nie zmienia się
podczas automatycznego zapisu. Slot i przełącznik są pamiętane po restarcie.

Pliki w katalogu danych użytkownika Godot:

| Wybór | Plik |
| --- | --- |
| Autozapis | `autosave.sav` |
| Slot 1 | `savegame.sav` — dotychczasowy plik |
| Slot 2 | `savegame-2.sav` |
| Slot 3 | `savegame-3.sav` |

Każdy slot korzysta z dotychczasowego kontenera ZSTD, sumy SHA-256,
walidacji świata przed wymianą encji oraz własnych `.tmp` i `.bak`.
Brak pliku głównego umożliwia odczyt jego kopii; uszkodzony istniejący plik
zgłasza błąd zamiast cicho wczytywać inny slot. Autozapis nie zmienia wersji
formatu świata i nie nadpisuje żadnego slotu ręcznego.

Testy `save_slots_test.gd` i `save_slots_input_test.gd` sprawdzają niezależne
pliki, stary slot pierwszy, interwał, pauzę, zakończenie, restart preferencji,
ochronę autozapisu, błąd tymczasowego pliku i uszkodzony checkpoint. Test GPU
wykonuje rzeczywiste kliknięcia Zapisz/Wczytaj oraz przełącznika przy 720p.
Wybór OptionButton sprawdzany jest przez jego sygnał wyboru. Istniejące
`save_load_test.gd` i `game_flow_test.gd` pozostają częścią dobranej regresji.

To część M11. Eksport gry, CI, pełna matryca przerwania procesu i końcowy
odbiór wszystkich migracji pozostają otwarte.
Pomyślny odczyt uruchamia pełny nowy interwał autozapisu, również gdy zapis
ma późniejszy zegar niż bieżąca gra. Nieudany odczyt nie zmienia odliczania.
