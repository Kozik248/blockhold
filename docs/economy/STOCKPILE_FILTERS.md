# M3 — filtry i limity magazynów

Przycisk Magazyny w bocznym panelu wybiera narzędzie ustawień. Kliknij ukończoną
paletę, wybierz Wszystkie surowce lub jeden z pięciu rodzajów, ustaw limit
nowych dostaw 1–4 i Zastosuj. Jedna paleta nadal mieści tylko jeden zgodny typ.
Domyślne Wszystkie/4 usuwa jawny filtr i przywraca wcześniejsze zachowanie.

Zmiana rodzaju lub obniżenie limitu nie wyrzuca ani nie zużywa obecnego towaru.
Nawet przy czterech starych sztukach i nowym limicie 1 wszystkie pozostają
zamrożone. Reguła ogranicza kolejne przyjęcia; nowy rodzaj może wejść dopiero
po odebraniu starego stosu. Odbiór składników do produkcji nadal jest dozwolony.

Kurier uwzględnia filtr/limit przy wyborze celu i ponownie podczas transportu.
Jeśli magazyn zmieni regułę, wybiera inny zgodny cel albo bezpiecznie odkłada
ładunek. Przedmiot zachowuje pierwotne ID. Podpowiedzi blokad wykorzystują
ten sam warunek przyjęcia, więc paleta odmawiająca rodzaju nie jest wolnym
miejscem na jego transport.

`SET_STOCKPILE_FILTER` GameCommand wersji 7 zawiera klucz rodzaju i limit.
Sprawdza zaufanego nadawcę, kontekst, ID i rewizję konstrukcji. Odtworzona
paleta nie otrzyma starego polecenia. UI kieruje zmianę do kroku fizyki,
respektuje menu pauzy i nie przepuszcza klików do świata pod ustawieniami.

Opcjonalny `stockpile_filters` wersji 1 w snapshotcie wiąże regułę z komórką
i trwałym ID konkretnej palety. Walidacja rodzaju, limitu, budowli i duplikatów
odbywa się przed skasowaniem świata. Odczyt nie stosuje limitu jako kasowania
nadmiarowych istniejących sztuk. Starszy zapis bez tego pola ma reguły domyślne;
restart i reset demonstratora usuwają poprzednie filtry.

Testy obejmują przyjęcie dwóch sztuk, odmowę trzeciej, zmianę na inny rodzaj
i niższy limit bez utraty ID, odczyt zajętego stosu, jego rzeczywiste opróżnienie,
nowe dostawy, błędne dane i stary rozkaz. Native Jolt potwierdza czekanie na
zgodny cel oraz zmianę filtru podczas niesienia rudy: ta sama sztuka trafia
do drugiej dozwolonej palety i razem z regułami przechodzi odczyt.
GPU sprawdza rzeczywisty wybór palety/Zastosuj i menu pauzy.
Panel pokazuje aktualne przedmioty oraz osobno obowiązujący rodzaj i limit.
Przykład: dwie stare sztuki rudy pozostają widoczne przy nowym filtrze desek
i limicie jednej sztuki. Stan odświeża się bez resetowania niezatwierdzonych
ustawień; zastąpienie/usunięcie wybranej palety zamyka jej poprzedni panel.
Próba GPU zmienia filtr zajętego stosu prawdziwym przyciskiem, sprawdza oba ID
i układ przy wysokości 720 pikseli. Wspólna próba pliku zachowuje nadmiarowe
sztuki wraz z polityką produkcji i wstrzymanym zleceniem ręcznym.
[Podgląd ustawień](../../output/stockpile-filter.png).
