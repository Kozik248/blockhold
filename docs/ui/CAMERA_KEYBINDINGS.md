# Zmiana klawiszy kamery

W Opcjach → Sterowanie sześć przycisków zmienia przesuwanie kamery oraz
wysokość. Kliknij przycisk, naciśnij literę i wybierz Zastosuj. Esc anuluje
sam wybór klawisza; Powrót porzuca cały szkic. Przywróć klawisze kamery
również wymaga Zastosuj. Strzałki pozostają dodatkowym sterowaniem w XZ.

Konfiguracja dotyczy fizycznych liter A–Z. R jest zarezerwowane dla obrotu
budowy, cyfry dla grup zaznaczenia, a klawisze z modyfikatorami oraz duplikaty
kierunków są odrzucane z komunikatem. Zmiana innych skrótów, myszy czy
strzałek pozostaje otwarta; ten etap nie zamyka całego sterowania M8.

SettingsManager zapisuje camera_keys w sekcji controls formatu cfg v1,
poza światem gry. Brakujące stare ustawienia otrzymują WASD/QE. Typy i zakres
są walidowane; kolizja po odczycie uszkodzonego pliku przywraca cały domyślny
zestaw. Kopie słowników chronią aktywne ustawienia przed zmianą szkicu.
Dopiero udany zapis aktualizuje sześć własnych akcji InputMap camera_*.
Zmiana mapy zwalnia wcześniejszy stan akcji, aby stary klawisz nie pozostał
wciśnięty. Błąd zapisu zachowuje aktywną mapę. Nowe i istniejące kamery
korzystają z tego samego mapowania; pola tekstowe oraz pauza zachowują
pierwszeństwo nad ruchem kamery.

Testy wprowadzają rzeczywiste InputEventKey, opróżniając bufor wejścia przed
odczytem. Początkowe próby odczytywały stan przed opróżnieniem tego bufora;
ich niepowodzenia zachowano. Układ sprawdzany jest we współrzędnych logicznych
viewportu, zgodnie z canvas_items/expand projektu, a nie w fizycznych pikselach
okna. CPU: 44 kontrole; GPU: 46, w tym ruch kamery przez remapowany klawisz,
klikanie podczas pauzy, anulowanie, konflikty, reset i dwa rozmiary okna.

[Wyniki etapu](../../output/m8-camera-keys-acceptance.json),
[rzeczywisty render](../../output/camera-keybindings.png).

Akceptacja: 8 profili PASS, 0 FAIL. Menu prawdziwej partii: po 56 kontroli CPU/GPU, w tym Esc anuluje przechwytywanie klawisza bez zamykania opcji.
