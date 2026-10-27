# Wspólna reguła walki frakcji

Wdrożono 15.10.2026. Frakcja i klasa jednostki są niezależne. Player i Hostile
mogą walczyć ze sobą w obu kierunkach. Własna frakcja, Neutral oraz brak
prawidłowej własności nie stanowią celu walki. To reguła obecnego modelu trzech
frakcji; nie dodano sojuszy, zdobywania jednostek ani pełnego Conquest.

Wcześniej WorkerAI sprawdzał różne aktywne frakcje, natomiast EnemyAI wybierał
każdego żywego rycerza w tym samym świecie. Neutralny albo sojuszniczy rycerz
mógł otrzymać cios, także z zapamiętanego celu, podczas zwykłego skanowania
lub w odwecie. CombatRules sprawdzał geometrię, ale pomijał przynależność.
Test przed naprawą potwierdził 16 błędnych zachowań.

Faction.are_hostile jest teraz wspólną regułą. Wykorzystują ją walidacja celu
rycerza, cel przeciwnika i rzeczywisty kontakt CombatRules.can_melee. Kontrola
własności rozkazów nadal obowiązuje osobno. Utrata wrogiej przynależności
unieważnia także już zapamiętany cel, bez kolejnego ciosu. Przyjmowanie obrażeń
pozostaje dostępne dla zagrożeń środowiskowych; sojuszniczy sprawca nie
wywołuje automatycznie walki.

Test używa prawdziwego oryginalnego miecza, rezerwacji stojaka, fizycznej
kapsuły na podłodze Jolt oraz zarejestrowanych ID jednostek. Sześć par frakcji
pokrywa dwa kierunki wrogości, obie własne frakcje i neutralność. Każda para
sprawdza kontakt w obu kierunkach, rozkaz Atak, zapamiętany cel, zwykłe
skanowanie, odwet i Save/Load z zachowaniem dokładnej frakcji i wyposażenia.
53 asercje wykonywane w CPU i GPU. Dawny fixture z tymczasowym rycerzem
otrzymał jawną własność Player, zamiast polegać na nieobecnej właściwości.

Oryginalny czerwony test oraz błędy składni pierwszej integracji zachowano
w raportach i izolowanych logach. Aktualny odbiór obejmuje także dotychczasowy
pojedynek, kontakt przez cztery obroty otwartej bramy, rozkazy i własność.
Szczegóły: [odbiór](../../output/m5-hostility-acceptance.json).

Odbiór: 7/7 profili PASS, source_changed=false (pięć CPU, dwa GPU).
