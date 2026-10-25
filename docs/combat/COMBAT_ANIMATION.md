# Animacje walki, paniki i obrażeń

Autorska oprawa M8 używa obecnych sześciu kości. Rycerz i przeciwnik
pokazują zamach na podstawie własnego bieżącego licznika rzeczywistej
walki; maksymalny kontakt wypada w ticku wywołania obrażeń. Animacja nie
ustala czasu ataku, obrażeń, zasięgu ani trafienia. Te parametry nadal
należą do AI i CombatRules; nie są nowymi pomiarami Castle Story.

`UnitVisualFeedback.begin_tick()` czyści pozę ataku. Tylko sprawdzony
kontakt danej klatki ustawia kierunek i postęp. Po utracie celu, dojściu,
STOP lub przerwaniu nie pozostaje poprzedni zamach. Sygnał `attack_contact`
pochodzi z wywołania rzeczywistego ciosu, nigdy z samego ustawienia pozy.
Przeciwnik pokazuje także pracę przy murze i kryształ; oczekiwanie na
kolejkę usunięcia muru nie potwierdza kolejnego trafienia.

Miecz i tarcza zachowują publiczne ścieżki węzłów i fizyczne ID wyposażenia.
Ich kosmetyczne transformacje podążają za odpowiednim ramieniem szkieletu.
Obrót w stronę celu obejmuje model, pozostawiając ciało Jolt, kapsułę,
current_cell i graf bez zmian. Rzeczywisty FLEEING cywila podnosi ramiona;
nie przyspiesza jego fizycznego marszu. Poprawne obrażenia odchylają głowę
przez 0.18 s przy dotychczasowym lokalnym błysku. Tween podlega pauzie i
jest kasowany przy przerwaniu/odczycie.

Wyposażanie i śmierć wdrożono jako osobne etapy: [cue](../economy/EQUIPPING_ANIMATION.md)
i [model śmierci](../ai/UNIT_DEATH_ANIMATION.md). Pełne klasy, ataki dystansowe
i docelowe nagrania SFX/głosów pozostają otwarte. Ruchy i czasy kosmetyczne
są autorskie. Nie kopiowano modeli ani animacji referencji.

Weryfikacja: `combat_animation_test.gd` sprawdza odpłatne wyposażenie,
brak przedwczesnych ciosów, kontakt obu stron, pozycję miecza, izolację
stanu logicznego, pauzę, reset, Save/Load oraz prawdziwy cykl Jolt/AI.
Wariant GPU zapisuje `output/combat-animation.png`.
