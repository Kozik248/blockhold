# Sandbox i Invasion — BH-002 / BH-003

W menu wybierz tryb i naciśnij **Nowa Gra**. Na mapach proceduralnych oba tryby zaczynasz z kryształem, czterema cywilami i bez darmowych surowców.

- **Sandbox**: spokojna budowa. Sesja blokuje automatyczne i ręczne tworzenie
  przeciwników, również po próbie włączenia spawnera narzędziami deweloperskimi.
- **Invasion** — wybierz Standard lub Trening. Przygotowanie, liczebność fal i czas przerw zależą od [profilu](../combat/WAVE_DIRECTOR.md). Odparcie trzeciej fali daje zwycięstwo.

Reguły Blockhold definiuje [mode_rules.gd](../../scripts/system/mode_rules.gd). Spawner tworzy przeciwników, a `WaveDirector` prowadzi fazy i statystyki partii.

HUD pokazuje nazwę trybu, czas partii, numer/fazę fali i jej odliczanie.
Zegar zaczyna się po przygotowaniu terenu, nawigacji i kolizji. Ładowanie,
pauza, ustawienia otwarte podczas pauzy i porażka nie doliczają czasu.
Zniszczenie kryształu kończy sesję i otwiera istniejący ekran porażki.
**Restart** zachowuje tryb, profil, mapę i ziarno. Zeruje zegary i postęp partii.
Powrót do menu pozwala wybrać nowy tryb; domyślnie zaznaczony jest Sandbox.

`GameSession` przechowuje tryb, rzeczywisty seed wygenerowanej wyspy, czas aktywnej
symulacji i stan running/defeat/victory. Jest lokalnym obiektem świata, bez autoloada.
Wybrany tryb jest przekazywany nowej scenie przed jej uruchomieniem; restart
używa tej samej ścieżki konfiguracji. Godot 4.7.2 obsługuje przygotowanie sceny
przez [SceneTree.change_scene_to_node](https://docs.godotengine.org/en/stable/classes/class_scenetree.html#class-scenetree-method-change-scene-to-node).

[GameSession](../../scripts/system/game_session.gd) zapisuje Sandbox i Standard w wersji 2. Trening używa wersji 3 z polem `rule_profile`.
Osobny istniejący rekord spawnera zachowuje jego odliczanie, limit i punkt wejścia;
strumienie RNG nadal zapisuje `session_rng`. Walidacja poprzedza usuwanie encji:
odrzuca błędne typy, ujemny/nieskończony czas, niezgodny seed, porażkę z żywym
kryształem, nieaktywny kryształ i wrogów lub aktywny spawner w Sandbox.
Rekord `wave_director` przechowuje fazę, postęp, statystyki i ID żywych wrogów;
walidacja sprawdza ich zgodność z encjami, zegarem spawnera i wynikiem sesji.
Wynik po odczycie pozostaje zamrożony. BH-002 (wersja 1) odtwarza oryginalny timer
co 60 sekund, bez wymyślania postępu fal; restart zaczyna nową partię wersji 2.
Starszy zapis bez `game_session` nadal odtwarza
dotychczasowy spawner, bez wymyślania historii partii; restart takiego świata
przyjmuje Sandbox. Demonstratory nie prowadzą normalnej sesji i zachowują
dotychczasowe parametry zagrożenia.

Akceptację zawiera `tests/game_session_test.gd`: rzeczywiste przejścia scen,
generacja, kroki fizyki, pauza, zapis do pliku, walidacja przed teardown,
pojawienie się przeciwnika, porażka, restart i starszy zapis. Przebieg GPU
dodatkowo eksportuje menu oraz HUD obu trybów do `output/session-*.png`.

Historyczna walidacja BH-002 z 12.10.2026: 9 unikalnych zestawów PASS, 12 przebiegów i 553 asercje.
[Finalna akceptacja CPU](../../output/m1-session-final.json) ma 50 sprawdzeń;
[GPU](../../output/m1-session-gpu.json) ma 53 wraz z eksportem obrazów.
[Regresja CPU](../../output/m1-session-regression.json) i
[menu/ustawienia/generacja](../../output/m1-session-ui-regression.json) zachowują wyniki
wcześniejszych systemów. [Komplet raportów i logów](../../output/m1-session-logs.zip).

M11 rozszerza zapis o trzy sloty ręczne i osobny autozapis co pięć minut
aktywnej gry. Reguły plików, pauzy, preferencji i błędów: [SAVE_SLOTS.md](SAVE_SLOTS.md).
