# Preferencja pionowego obrotu kamery M8

W sekcji Sterowanie menu opcji można odwrócić pionowy ruch obrotu MMB.
Wybór pozostaje szkicem do Zastosuj; Powrót go porzuca. Zmiana działa
również podczas pauzy. Nie zmienia zoomu ani obecnego położenia kamery.

SettingsManager utrwala ścisły bool `camera_invert_y` w sekcji controls.
Dawny cfg wersji 1 bez tej opcji otrzymuje false. Błędny typ nie zmienia
kierunku. Aktywne kamery odbierają dopiero pomyślnie zastosowane ustawienia,
a nowa kamera od razu czyta bieżącą preferencję. Nieudany zapis nie odwraca
sterowania. Ustawienie pozostaje poza snapshotem rozgrywki.

Akceptacja: 6 profili PASS, 0 FAIL. Nowe preferencje mają 12 kontroli CPU
i 13 GPU. Sprawdzono rzeczywisty znak zmiany pitch po ruchu myszy,
aktualizację istniejącej i nowej kamery, cfg, odczyt i błąd zapisu,
kliknięcia opcji podczas pauzy, anulowanie szkicu oraz zachowanie zoomu.
Dotychczasowe 73 kontrole kamery, menedżer opcji i nowe audio również PASS.
Pierwszy fixture headless nie ustawiał rozmiaru viewportu; poprawiono go
na 1280×800, ten sam rozmiar co w teście GPU. Błędny przebieg zachowano.

To część ustawień sterowania. Zmiana klawiszy i skala UI pozostają otwarte.
[Wyniki](../../output/m8-camera-controls-acceptance.json),
[widok opcji](../../output/camera-control-settings.png).
