# Pomiar wykonawcy50 pocisków przy150 nieruchomych aktorach

Reset10: dwie natywne próby CPU/GPU PASS, przy niezmienionych464 źródłach integracji reset9. Każda próba:50 łuczników,100 wrogów,150 oryginalnych fizycznych zasobów przeprowadzonych przez API dostawy stojaka i uzbrojenia,50 strzałów. Pozycjonowanie fixture omija marsz kurierów.50 niezależnych torów, dwie linie wrogów. Pierwszych50 wrogów kończy z72.5 HP każdy, pozostałych50 z80 HP; suma7625. Wszystkie150 oryginalnych ID ma dokładnie jednego właściciela po zakończeniu lotów; walidacja zapisu PASS. Profil jest autorski z tests/archer_fixture.gd i jawnie włączonym przenikaniem sojuszników.

To pomiar czasu wyłącznie world.projectiles.advance(1/60), bez ruchu AI, dispatchu rozkazów i kosztu pełnej klatki. Nie dowodzi FPS ruchomej bitwy. Osobny hash prywatnej sceny, pełne464 hashe produkcji i logi są w raportach weryfikacyjnych; APPDATA/LOCALAPPDATA izolowane. CPU/GPU uruchamiane kolejno. Obraz GPU przejrzano:50 niebieskich jednostek i100 czerwonych w dwóch rzędach, teren i HUD widoczne.

| Tryb | Kroki wykonawcy | p50 µs | p95 µs | maksimum µs |
|---|---:|---:|---:|---:|
| CPU | 51 | 103727 | 112270 | 115511 |
| GPU | 51 | 101090 | 118255 | 135877 |

Wynik ujawnia wysoki koszt wykonawcy dla50 jednoczesnych pocisków. Następny rzeczywisty przyrost M7: ograniczyć wielokrotne odczyty/transformacje wszystkich150 kapsuł w każdym podkroku, zachowując identyczny najbliższy kontakt, domknięte granice, transformacje, sojuszników i reakcję na synchroniczne zmiany świata/aktorów. Najpierw zaakceptować kontrakty geometrii i przypadki unieważnienia danych; dopiero potem wdrożyć oraz porównać ten sam benchmark CPU/GPU. Nie ustalać celu wydajności z niezmierzonej referencji.

Poprzedni gęsty benchmark reset9 pozostaje historycznie NIEZALICZONY względem założenia50 trafień. Diagnostyka reset10 potwierdziła50 zakończonych lotów, ally_pass=true i kolejne miejsca odzysku przed linią wrogów; układ jest zgodny z zasłanianiem przez wcześniej fizykalizowane strzały. Dokładny udział colliderów nadal wymaga osobnego odczytu. Nie zmieniono produkcyjnych kolizji, aby wymusić rezultat, ani nie przepisano wcześniejszego raportu na PASS.
