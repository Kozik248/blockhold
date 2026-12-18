# Menu, pauza i wynik partii

Uruchom projekt klawiszem **F5**. W [menu](../../scenes/main_menu.tscn) wybierz tryb, mapę i opcjonalnie ziarno. Dla Invasion wybierz również profil. **Nowa Gra** rozpoczyna partię, a **Wczytaj** otwiera wybrany [zapis](SAVE_SLOTS.md).

## Pauza i powrót do gry

- **Esc** otwiera pauzę. Kolejne **Esc** lub **Wznów** przywraca grę. Podczas pauzy zatrzymują się fizyka, zadania i odliczanie fal. Wcześniej przyjęte zlecenia i niesione materiały zostają zachowane.
- W Invasion odparcie wszystkich fal daje zwycięstwo. Utrata kryształu kończy grę porażką. Klawisz Esc nie wznawia zakończonej partii.
- Na ekranie wyniku możesz wczytać istniejący zapis. Trwająca partia otworzy się w pauzie, a zakończona przywróci swój wynik. Przy błędzie odczytu bieżący stan zostaje zachowany.
- **Restart** zaczyna od początku z tym samym trybem, profilem, mapą i ziarnem. Aby zmienić ustawienia nowej gry, wróć do menu głównego.

## Kod i weryfikacja

[Menu główne](../../scripts/ui/main_menu.gd) przygotowuje scenę z ustawieniami partii. [GameFlowManager](../../scripts/system/game_flow_manager.gd) zarządza pauzą, odczytem i ekranem wyniku. Przy restarcie tworzy nową instancję [sceny gry](../../scenes/main.tscn) i przekazuje jej konfigurację przed zmianą sceny.

[Test przepływu](../../tests/game_flow_test.gd) · [Test sesji](../../tests/game_session_test.gd) · [Odczyt z ekranu wyniku](../../output/reset50-result-load-fit-acceptance.json) · [Dopasowanie menu pauzy](../../output/reset51-pause-fit-acceptance.json)
