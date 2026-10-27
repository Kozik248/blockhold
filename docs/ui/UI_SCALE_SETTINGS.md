# Skala interfejsu

Opcje → Interfejs → Skala interfejsu oferuje 75%, 100%, 125% oraz 150%.
Wybór jest szkicem do Zastosuj. Powrót porzuca szkic, a nieudany zapis nie
zmienia aktywnej skali. Preferencja ui_scale trafia do sekcji interface
starego formatu cfg v1; brakujące lub niepoprawne wartości dają 100%.
Nie należy do zapisu świata.

Window.content_scale_factor skaluje logiczne płótno istniejącego trybu
canvas_items/expand. Test GPU porównuje rozmiar fizycznego obrazu oraz
transformację i FOV kamery: rozdzielczość renderowanego obrazu oraz widok
świata są zachowane. ViewportTexture.get_size opisuje w tym przypadku
współrzędne logiczne; dlatego test mierzy rzeczywisty obraz GPU, po klatce.

Przy wąskim lub niskim logicznym widoku narzędzia przechodzą do trzech
kolumn. Kategorie otrzymały przewijanie, a katalog i minimapa kończą się
nad kartami zadań. Rozwinięty katalog w kompaktowym układzie ukrywa minimapę.
Panel informacji zwija dekoracyjne nagłówki; pełny aktualny tekst skróconego
statusu jest dostępny pod kursorem. Jego obszar chroni wejście świata.
Poradnik ma przewijany tekst przy powiększeniu i stałe przyciski nawigacji. Złożony pozostawia miejsce minimapie, otwarty otrzymuje jej obszar, a katalog tymczasowo go ukrywa, zachowując postęp. Nieaktywna sesja nie otwiera poradnika.
Podpowiedź sterowania aktualizuje się po zmianie klawiszy, także bez resize.

Testy CPU: 35 kontroli. GPU: 54 kontrole, także rzeczywiste menu podczas
pauzy, wszystkie cztery skale w dwóch rozmiarach okna, nowa partia,
widoczność narzędzi/kart/minimapy, kliknięcie minimapy z prawidłowym celem
świata i otwieranie katalogu. Zdarzenia myszy używają Viewport.push_input
z logicznymi współrzędnymi, dzięki czemu nie są ponownie skalowane.
Pierwotne niepowodzenia zachowano: nawigacja popupu wymaga jawnego
początkowego fokusu, a bez adaptacyjnego układu stary pasek wypadał poza ekran.

[Wyniki](../../output/m8-ui-scale-acceptance.json),
[rzeczywisty HUD przy 150%](../../output/ui-scale-settings.png).
Skala i ten odbiór nie zamykają wszystkich otwartych elementów M8.

Akceptacja etapu: 14 profili PASS, 0 FAIL; oryginalne próby i logi są zachowane.
