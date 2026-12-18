# Blockhold

Buduj osadę na latających wyspach. W **Sandbox** możesz bez presji rozwijać gospodarkę i budować. W **Invasion** przygotowujesz osadę do obrony kryształu przed trzema falami.

## Uruchomienie

- **Ze źródeł** — otwórz [project.godot](project.godot) w Godot 4.7.2 i naciśnij **F5**. Gra startuje z [menu głównego](scenes/main_menu.tscn). Wystarczy standardowy edytor bez .NET.
- **Z lokalnego pakietu Windows** — rozpakuj cały [ZIP](output/builds/windows/windows-solo-wave-guide/windows-solo-wave-guide.zip) i uruchom `Blockhold.exe` obok pliku `Blockhold.pck`. Jeżeli masz już [rozpakowaną wersję](output/builds/windows/windows-solo-wave-guide/game/Blockhold.exe), uruchom ją bezpośrednio. Pliki eksportu są lokalne i mogą być niedostępne po pobraniu repozytorium.

## Pierwsza partia

**Sandbox** — wybierz **Kop / Ścinaj**, zbierz kamień i zetnij drzewo. Postaw **Pień Cieśli** i zleć produkcję desek. Z jednej deski zbuduj magazyn. Gdy zaczniesz rozbudowę, ustaw na Pniu produkcję **Do zapasu**. Jeśli dostawy staną, sprawdź dojście, filtry i wolne miejsce na stosach.

**Invasion** — na początek wybierz [Trening na Przesmyku](docs/project/PIERWSZA_PARTIA_TRENING.md). Standard daje mniej czasu i wysyła większe fale. [Porównaj profile](docs/combat/WAVE_DIRECTOR.md).

- [Budowanie](docs/world/BUILD_TOOLS.md) · [Mosty i linie](docs/world/LINE_BUILDING.md) · [Rozbiórka](docs/economy/DECONSTRUCTION.md)
- [Strefy pracy](docs/ai/TASK_MARKERS.md) · [Magazyny](docs/economy/STOCKPILE_FILTERS.md) · [Produkcja](docs/economy/PRODUCTION_QUEUE.md)
- [Sterowanie kamerą](docs/ui/RTS_CAMERA.md) · [Zaznaczanie grup](docs/ui/SELECTION_GROUPS.md) · [Rozkazy](docs/ai/UNIT_ORDERS.md)
- [Poradnik w grze](docs/ui/FIRST_GAME_HELP.md) · [Zapis i autozapis](docs/system/SAVE_SLOTS.md) · [Przebieg partii](docs/system/GAME_SESSION.md)

## Rozwój gry

[Plan i stan prac solo](docs/project/PLAN_CASTLE_STORY.md) · [Zmiany w grze](docs/project/CHANGELOG.md) · [Testy](docs/testing/REGRESSION.md) · [Eksport Windows](docs/project/WINDOWS_RELEASE_EXPORT.md)

Kod i dokumentacja mają wspólny podział na obszary. Sceny znajdziesz w [scenes](scenes), definicje w [data](data), a testy w [tests](tests).

| Obszar | Kod | Dokumentacja |
|---|---|---|
| Świat i budowa | [world](scripts/world) | [Świat](docs/world) |
| Gospodarka | [economy](scripts/economy) | [Gospodarka](docs/economy) |
| Jednostki i praca | [ai](scripts/ai) | [Zadania](docs/ai) |
| Walka i fale | [combat](scripts/combat) | [Obrona](docs/combat) |
| Interfejs | [ui](scripts/ui) | [Interfejs](docs/ui) |
| Sesja i zapis | [system](scripts/system) | [Systemy gry](docs/system) |

Katalog `output/` zawiera lokalne wyniki, kopie diagnostyczne i stan wznowienia. Bieżące polecenia uruchamiania testów znajdziesz w [instrukcji regresji](docs/testing/REGRESSION.md).
