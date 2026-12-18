# Poradnik pierwszej partii

Kliknij tytuł poradnika obok katalogu budowli, aby zwinąć lub rozwinąć panel. Wstecz i Dalej przełączają kolejne kroki. Samo przeglądanie poradnika nie zalicza ćwiczeń.

- **Sandbox** prowadzi od zebrania surowców przez produkcję desek i uruchomienie magazynu do budowy bloku oraz ustawienia produkcji **Do zapasu**. Ukończony blok i aktywny cel produkcji są sprawdzane na bieżąco. Panel pokazuje najwyższy cel spośród aktywnych Pni Cieśli i ostrzega, gdy nie ma miejsca na deski. Wspólny zapas uwzględnia deski poza magazynem i partie w toku.
- **Invasion** prowadzi od surowców i magazynu przez produkcję miecza do uzbrojenia cywila i wyznaczenia obrony. Ostatni krok podaje [liczebność fal oraz czasy wybranego profilu](../combat/WAVE_DIRECTOR.md). [Pierwsza obrona krok po kroku](../project/PIERWSZA_PARTIA_TRENING.md).

[Logika kroków](../../scripts/ui/first_game_help.gd) · [Panel](../../scripts/ui/first_game_panel.gd)

## Diagnostyka pracy

W panelu zaznaczonych jednostek opis wyjaśnia spadanie, panikę, Stop,
rolę rycerza, wyposażanie, ruch, pracę, wyłączoną autonomię, przydział do flagi,
ostatnią nieudaną próbę dojścia oraz stan globalnej kolejki. Mieszana grupa ma
krótki opis i pełną listę różnych powodów po najechaniu na tekst. Usunięcie
zaznaczenia usuwa opis i podpowiedź. „Do pracy” jest istniejącym poleceniem,
a poradnik nie zmienia samodzielnie rozkazów.

Odczyt nie wywołuje planowania produkcji, rezerwacji materiałów, przydzielania
zadań ani wyszukiwania tras. Gdy brak potwierdzonej przyczyny, opis proponuje
sprawdzenie składników/stacji/dojścia zamiast ogłaszać nieistniejącą blokadę.

`work_diagnostics.gd` wykonuje jeden wspólny odczyt zapasu i kolejki na cykl HUD.
Wyklucza cudze rezerwacje, materiały odbierane przez HAUL oraz urobek przypisany
do flagi. Uwzględnia ilości i fakt, że cała partia musi pochodzić z jednego źródła:
kompletu magazynowego lub kompletu luźnego; Kuźnia przyjmuje wyłącznie magazyn.
Pokazuje brak konkretnych składników, ukończonego producenta, magazynu, podpory,
miejsce zajęte przez inną partię i brak zgodnego stosu na urobek. Informacja
aktualizuje się po dostawie, zwolnieniu rezerwacji lub dodaniu magazynu. Opis ma
maksymalnie trzy linie, a pełny tekst jest dostępny po najechaniu.

Opcjonalny `tutorial_progress` wersji 1 w zapisie normalnej sesji utrwala maskę
10 osiągnięć, bieżący krok i zwinięcie panelu. Walidacja następuje przed zmianą
sceny. Starsza sesja bez tego pola zaczyna bez zaliczonych ćwiczeń. Restart
resetuje postęp, a odczyt nie nalicza go przez odtwarzanie budowli czy klasy.

## Walidacja i zakres

Testy sprawdzają priorytet powodów, brak mutacji kolejki przy powtórzonych
odczytach, bieżące obserwacje, zamknięcie poradnika i usunięcie starego opisu.
GPU używa prawdziwych kliknięć przycisków, sprawdza blokowanie wejścia do świata
oraz rozdzielenie paneli przy 800 i 720 pikselach wysokości. Podgląd:
[first-game-help.png](../../output/first-game-help.png). Zachowane regresje obejmują
selekcję, rozkazy, karty zadań i katalog referencyjny.

`first_party_physics_test.gd` zaczyna jednym cywilem, bez budowli i przedmiotów.
Wyłącznie polecenia gracza i prawdziwy ruch/Jolt prowadzą od ścinania i kopania
przez automatyczną produkcję, trzy magazyny, checkpoint, Kuźnię i stojak do
wyposażenia oraz dojścia rycerza do obrony. Wszystkie pięć ćwiczeń zalicza się
przez rzeczywistą pracę. Jest to kontrolna płaska arena, nie pomiar referencji
Castle Story, bilans dwudziestu seedów ani badanie z nowym ludzkim graczem.
Takie badanie użyteczności i odbiór całej proceduralnej partii pozostają otwarte.
