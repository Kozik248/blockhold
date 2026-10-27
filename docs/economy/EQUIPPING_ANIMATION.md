# Animacja wyposażania

Po rzeczywistym dojściu do stojaka i zużyciu oryginalnego miecza nowy
rycerz podnosi broń oraz tarczę.0.12+0.18s to autorski transient M8,
bez zmiany czasu zapłaty, roli, HP, ruchu, ekwipunku lub licznika ataku.
Rezerwacja, odmowa i powtórny nieskuteczny rozkaz nie uruchamiają cue.
Walka ma priorytet nad tą pozą; pauza zamraża tween, przerwanie go kończy,
a Load odtwarza klasę/sprzęt bez replay animacji. Postęp nie wchodzi do save.

Weryfikacja obejmuje natywne Jolt dojście i prawdziwy opłacony ID,
bez leczenia, priorytet walki, pauzę, abort i Save/Load oraz obraz GPU.
Akceptacja głównego projektu:21 profili CPU/GPU PASS,0 FAIL; nowe18/19 kontroli wyposażania.
[Wyniki](../../output/m8-health-equipping-main-acceptance.json), [obraz](../../output/equipping-animation.png).
