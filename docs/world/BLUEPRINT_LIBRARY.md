# Biblioteka projektów — M4

Kliknij **Projekty**, potem **Zaznacz konstrukcje** i przeciągnij LPM wokół
środków prefabów na ekranie. Zaznaczenie obejmuje całe ukończone konstrukcje
gracza oraz istniejące blueprinty; nie kopiuje terenu, towarów ani pracowników.
Podaj nazwę i kliknij **Zapisz zaznaczony układ**. Limit wynosi 64 projekty,
512 prefabów i 4096 zajętych komórek na projekt. Prostokąt wybiera także
prefaby zasłonięte innymi elementami, jeśli ich środek znajduje się wewnątrz.

Wybierz zapisany układ i **Ustaw projekt**. Pełny duch konstrukcji podąża za
myszą; **R / rolka** obraca układ i kierunki każdego prefabu o 90 stopni.
Niebieski podgląd oznacza dostępne miejsce, czerwony odrzucenie całej grupy.
LPM ustawia komplet planów, PPM kończy narzędzie. Ponowne kliknięcie nie
powiela istniejących planów. Pauza, zmiana narzędzia, katalog i odczyt świata
anulują oczekujący gest oraz duchy.

Walidacja grupy rozwiązuje podpory między całymi prefabami niezależnie od
kolejności zapisu. Łańcuch zaczyna się na rzeczywistym świecie albo już
zakorzenionych planach; wiszący cykl nie jest podporą. Stacje wymagają
podparcia od dołu. Kolizja, granica mapy, brak podpory lub miejsca na ID
odrzuca wszystko przed zmianą właścicieli, zadań i materiałów. Fizyczna budowa
korzysta z dotychczasowych cywilów, rezerwacji i kosztów: górny element czeka
na ukończony dolny, a kopiowanie gotowego muru nie zapewnia darmowych materiałów.

Koszt jest sumą bieżących receptur katalogu, nie zapisaną ceną. Każde
wklejenie dostaje świeże ID konstrukcji. Biblioteka przechowuje nazwy, stabilne
ID definicji, względne kotwice i obroty; nie zapisuje ID świata, ekipy, postępu,
zapłaconych składników ani filtrów warsztatów. Usunięcie wpisu z biblioteki
nie usuwa ustawionych konstrukcji.

Biblioteka jest lokalna dla profilu: `user://blueprint-library.json`, JSON v1.
Można przenieść ten plik do innego profilu przed uruchomieniem gry. Import
przy starcie sprawdza wersję, nazwy, całe obrysy, nakładanie, liczby całkowite,
definicje i limity; niepoprawny istniejący plik pozostaje nietknięty, a zapis
biblioteki jest zablokowany do naprawy pliku. Zapis poprawnej biblioteki używa
pliku tymczasowego i zastąpienia. Brakujące definicje odrzucają bibliotekę.
GameCommand v17 dodaje BUILD_DESIGN z wartościową listą wpisów; starsza koperta
nie może wykonać tej operacji. Sam zapis biblioteki jest lokalną czynnością UI.

Próby: `blueprint_library_test.gd` (format, obrót całych obrysów, podpory,
kolizje, ID, inna mapa i uszkodzony plik), `blueprint_library_physics_test.gd`
(rzeczywista budowa dwupoziomowa, koszt i kopiowanie gotowych prefabów),
`blueprint_library_input_test.gd` (prawdziwe zaznaczenie, nazwa, R, hover, LPM,
PPM, anulowanie, zapis i układ 720p).

[Odbiór](../../output/m4-library-acceptance.json), [logi](../../output/m4-library-logs.zip),
[biblioteka](../../output/blueprint-library.png),
[podgląd grupy](../../output/blueprint-library-preview.png).

Dodano [cofanie, ponawianie i anulowanie planów](BLUEPRINT_HISTORY.md).

Dodano także [przenoszenie i obrót istniejących grup](BLUEPRINT_MOVE.md).

M4 pozostaje otwarty: dalsza edycja istniejących grup,
warstwy/ściany, bramy i mosty oraz dojście do dużych zamków wymagają kolejnych
wdrożeń i prób.
