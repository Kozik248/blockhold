# Brama drewniana

W katalogu Funkcjonalne → Przejścia znajduje się brama o obrysie 1×2×1.
Koszt wynosi trzy deski, zgodnie z faktem H-RICKETY w istniejącym
[rejestrze referencji](../../data/castle_story_reference.json). Lokalną geometrię
dobrano do kapsuł Blockhold (średnica 0,56 m, wysokość 1,7 m).
Nie potwierdzono rozmiaru ani HP referencyjnych drzwi; odpowiednik
CS-RICKETY pozostaje powiązanym prototypem, bez promowania jego parametrów
do pomiarów Castle Story. Brak systemu HP budowli nadal należy do M5.

Cywil buduje cały prefab za trzy fizyczne deski. LPM na ukończoną bramę
w trybie Zaznacz otwiera panel. Przycisk Otwórz / Zamknij zmienia profil
fizyczny i nawigację. W otwartym przejściu kapsuła chodzi po pierwotnym
podłożu pod belką. Słupki nie pozwalają wejść przez bok; obrót o 90°
zmienia oś przejścia. Zarezerwowane powietrze nie jest fałszywą podłogą,
natomiast belka zachowuje rzeczywiste podparcie na wysokości 3 m.

Zamknięcie odrzuca przecięcie nowych kolizji z cywilem, rycerzem, wrogiem
lub fizycznym luźnym towarem. Panel wyjaśnia zajęte przejście. Jednostka
z już rozpoczętym wejściem/wyjściem zachowuje ten odcinek i rozkaz aż do
dotarcia na podporę poza przejściem; brama nie zamknie się w połowie kroku.
Jednostka stojąca ponad belką nie blokuje zamknięcia. Pauza i Load czyszczą oczekujące
kliknięcia oraz inspektor. Komendy są wykonywane w ticku fizyki.

Stan zamknięty używa ID240, otwarty ID241. Oba zachowują ten sam obrys,
obrót, konstrukcyjne ID i faktycznie opłacone materiały. ID15 CUSTOM nie
zostało przesunięte. Otwarty wariant jest wewnętrzną definicją: nie pojawia
się w zakupach i nie można planować go bezpośrednio, linią ani importem
projektu. Save/Load zachowuje stan. Biblioteka kopiuje układ jako nową,
zamkniętą i nieopłaconą bramę.

GameCommand v21 dodaje SET_GATE_OPEN (39), payload {open: bool}, cel przez
konstrukcyjne ID i rewizję. Powtórzony/stary rozkaz oraz obcy nadawca są
odrzucane. Przełączenie stanu nie jest zastąpieniem konstrukcji: aktualne
zlecenie rozbiórki zachowuje ID i czas pracy. Natywna rozbiórka oddaje
dokładnie trzy opłacone materiały i transportuje je do magazynu.

Test logiki sprawdza cztery obroty, profile podłogi/belki, wejście boczne,
oblężenie, wroga, zapis, bibliotekę, ukryty wariant i walidację komend.
Native CPU/GPU obejmuje rzeczywistą budowę i marsz w korytarzu, checkpoint
podczas przejścia, bezpieczne zamknięcie, fizyczny towar oraz rozbiórkę.
GPU używa prawdziwych raycastów i kontrolek, ZSTD, pauzy oraz okna 720p.

[Inspektor](../../output/gate-inspector.png),
[korytarz](../../output/gate-corridor.png),
[odbiór](../../output/m4-gate-acceptance.json),
[wszystkie próby](../../output/m4-gate-logs.zip).
Mosty linowe, kolejne warianty bram oraz pełne duże zamki pozostają otwarte.
