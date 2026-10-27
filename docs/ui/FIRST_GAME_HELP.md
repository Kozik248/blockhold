# BH-006 — poradnik, cele i wyjaśnienia pracy

Normalna partia otwiera panel „Poradnik pierwszej partii” obok katalogu budowli.
Kliknięcie tytułu zwija lub otwiera panel; Wstecz/Dalej przełącza pięć kroków:
surowce, magazyn, produkcja, uzbrojenie i obrona. Demonstratory nie wyświetlają
panelu. Odświeżanie respektuje zamknięcie przez gracza; pauza zatrzymuje timer HUD.

Podpowiedzi używają nazw przycisków i prefabów obecnych w grze. Informacja
„Obecnie gotowe na wyspie” wynika z ukończonych budowli, stojaka z mieczem,
żywego rycerza lub jego rozkazu obrony. To bieżąca obserwacja, nie zapisany medal.
Cele ćwiczeń są niezależne od tych obserwacji i zaliczają się dopiero po
zatwierdzonej pracy gracza. Samo oglądanie kroków ani planowanie nie przyznaje
celu. Zaliczenie zbierania następuje po ścięciu drzewa lub aktywacji urobku
kopalni. Magazyn wymaga budowy Pnia Cieśli, magazynu i prawdziwej dostawy;
produkcja wymaga Kuźni, wykonanej deski i miecza; wyposażenie wymaga budowy
stojaka i płatnej promocji. Obrona wymaga przyjętego, osiągalnego rozkazu rycerza.

Kolejność uruchomienia gospodarki wynika z kosztów: Pień Cieśli (1 kamień)
produkuje z kłody 2 deski; deska służy do budowy magazynu. Trzy magazyny pozwalają
oddzielić typy surowców. Kuźnia kosztuje 2 kamienie, miecz rudę i deskę, stojak
jedną deskę. Kontrolny start wystarcza z jednego drzewa, 3 kamieni i 1 rudy.
Kopnięcie bloku tworzy flagę, do której trzeba przypisać zaznaczonego cywila.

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
