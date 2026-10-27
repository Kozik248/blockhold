# Preferencje głośności M8

Menu opcji zawiera głośność główną i efekty świata w zakresie 0–100%.
Suwaki oraz procentowe etykiety działają myszą i klawiaturą, także podczas
pauzy. Zmiana pozostaje szkicem do Zastosuj. Powrót porzuca niezapisany
szkic, a ponowne otwarcie pokazuje dokładnie aktywne preferencje.

SettingsManager zapisuje dwa współczynniki 0–1 w sekcji audio istniejącego
ConfigFile. Dawne pliki wersji 1 bez tej sekcji otrzymują 100% dla obu
ustawień, zachowując grafikę. Błędne typy, wartości ujemne, powyżej 1 oraz
NaN/Inf otrzymują osobny bezpieczny domyślny poziom. Błąd zapisu nie zmienia
aktywnego miksu ani wyciszenia. Preferencje pozostają poza zapisem świata.

Współczynnik przelicza się na dB na magistralach Master i WorldSFX. Przy
100% pozostaje dotychczasowy miks: Master 0 dB, WorldSFX −3 dB. 0% wycisza
odpowiednią magistralę; bezpieczna skończona wartość dB zapobiega logarytmowi
zera. Master obejmuje wszystkie dźwięki, a WorldSFX reguluje kopanie,
budowanie, ścinanie i zawalenia. Nie dodano suwaka nieistniejącej muzyki.
AudioManager ponownie stosuje preferencje po utworzeniu magistrali,
ponieważ uruchamia się po SettingsManager. Limitery i pula głosów pozostają.

Akceptacja: 8 profili PASS, 0 FAIL. Nowe audio: 20 kontroli CPU i 33 GPU.
Sprawdzono migrację starego cfg, niezależne poziomy i wyciszenia, brak
magistrali przy wczesnym stosowaniu opcji, ponowne utworzenie audio,
odczyt pliku, nieudany zapis, zachowanie plików użytkownika, realne klawisze
suwaków i kliknięcia Zastosuj/Powrót podczas pauzy. Stare testy menedżera
opcji i menu przeszły na CPU i GPU, podobnie testy efektów przestrzennych.
Testy potwierdzają stan magistral; nie są subiektywnym pomiarem odsłuchowym.

Zrzut pobrano po ustabilizowaniu klatek po zmianie rozdzielczości D3D12;
test wymaga obrazu zawierającego kontrolki. Oryginalne błędy typowania
fixture i zbyt wczesnego przekazania fokusu pozostają w archiwum etapu.
[Wyniki](../../output/m8-audio-settings-acceptance.json),
[ekran opcji](../../output/audio-settings.png).
