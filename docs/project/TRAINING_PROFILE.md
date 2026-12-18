# Trening w Invasion

W menu wybierz Invasion i profil **Trening**. Dostajesz więcej czasu na przygotowanie i mniej przeciwników w każdej fali. Materiały, wyposażenie i zdrowie pozostają takie jak w Standardzie. [Porównanie profili](../combat/WAVE_DIRECTOR.md) · [Pierwsza obrona](PIERWSZA_PARTIA_TRENING.md)

## Zapis i restart

Profil widać w HUD, szczegółach zapisu i na ekranie wyniku. Restart zachowuje profil, mapę i ziarno.

| Profil | `game_session` | `wave_director` |
|---|---|---|
| Standard | wersja 2, sześć pól | wersja 1, dziewięć pól |
| Trening | wersja 3, siedem pól | wersja 2, dziesięć pól |

W Treningu oba rekordy przechowują identyfikator tego samego profilu. Gra pobiera parametry z [definicji reguł](../../scripts/system/mode_rules.gd). Odrzuca nieznane identyfikatory i niespójne rekordy przed odtworzeniem świata. Odczyt starszej sesji Standard lub świata bez sesji usuwa poprzedni wybór Treningu.

## Weryfikacja

[Testy profili](../testing/REGRESSION.md) obejmują konfigurację, wybór z menu, zapis, odczyt i restart. [Pełna partia](../testing/NATURAL_TRAINING_RUNNER.md) sprawdza dodatkowo rozwój gospodarki i obronę od początku gry.

[Raport testów profili](../../output/solo-current-invasion-profiles-headless.json) · [Pełna próba CPU na wcześniejszej wersji](../../output/reset51-singleplayer-natural-training-acceptance.json) · [Historia pomiarów](../archive/TRENING_2026.md)
