# Artykułowane modele postaci M8

Cywil, rycerz i obecny przeciwnik mają autorskie modele proceduralne,
zamiast widocznych kapsułek. Każda postać ma sześć kości Skeleton3D:
korzeń, głowę, dwa ramiona i dwie nogi. Ruchome części tworzą jedną
skórkowaną siatkę; tułów pozostaje pod dotychczasową ścieżką
`MeshInstance3D`. Siatki i bindy są współdzielone, szkielety niezależne.

Chód naprzemiennie porusza nogami i ramionami. Kierunek wizualny wynika
z faktycznego przemieszczenia, a noszenie istniejącego ładunku ustawia ręce
przed tułowiem. Praca wykorzystuje istniejący cykl Tween i jego sygnał
uderzenia, poruszając teraz także ramionami. Przerwanie zadania zeruje
przejściową pozę, co wykrył i sprawdził dotychczasowy test efektów.
Powtarzanie niezmienionej pozy spoczynkowej nie aktualizuje kości ponownie.

Obroty i przechylenia dotyczą wyłącznie modeli, broni i obrazu ładunku.
Logiczna pozycja, podpora, globalny transform ciała i kapsułka kolizji
o promieniu 0.28 i wysokości 1.7 pozostają w gestii dotychczasowego motoru Jolt. Animacja nie
zużywa zasobów, nie zmienia ID i nie przyspiesza pracy. Zapis nie otrzymuje
nowego payloadu; po odczycie szkielet i poza wynikają ze stanu jednostki.

Palety materiałów klas są współdzielone. Trafienie tworzy tymczasową kopię
materiału tylko dla trafionej postaci, a po zakończeniu błysku przywraca
współdzielony materiał. Jeśli w międzyczasie zmieniła się klasa, stary
callback nie przywraca poprzedniego koloru. Dotychczasowe testy izolacji
trafień i nowa próba sąsiednich cywilów pilnują tego zachowania.

Geometria cywila/rycerza to 168 trójkątów (12 tułowia + 156 części), wobec
3456 poprzedniej kapsułki wizualnej. Przeciwnik otrzymuje dodatkowe rogi.
Nowy model ma dwie powierzchnie siatek i sześć kości, co trzeba uwzględniać
w budżecie CPU i liczbie wywołań renderera. Osobny kontrolowany pomiar
128 modeli, ze wspólnymi materiałami, porównuje render CPU/GPU i czas
skryptu animacji. Jest to scena porównawcza bez AI, nawigacji i Jolt;
jej wyniki nie są obietnicą czasu pełnej klatki rozgrywki.

Czasy viewportu mierzone są w milisekundach przez RenderingServer, po
włączeniu pomiaru. CPU renderera nie obejmuje skryptu animacji; raport
podaje go oddzielnie. [Dokumentacja API Godot](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-gpu).

To pierwszy etap oprawy postaci. Modele są generowane w runtime i nie
korzystają z zasobów Castle Story. Wizualne nakrycie głowy rycerza i tarcza
nie dodają nowych kosztów ani statystyk wyposażenia; dotychczasowa
jednomieczowa gospodarka PoC zachowuje znaczenie. Pełne odrębne sylwetki
sześciu klas, animacje ataków/paniki/śmierci oraz docelowa oprawa narzędzi
pozostają otwarte. Dane statystyczne referencji mają osobny rejestr.

Akceptacja głównego projektu: **12 profili PASS, 0 FAIL**, z niezmiennym
źródłem w obu przebiegach. Nowy test ma 27 kontroli CPU / 28 GPU;
dotychczasowy test efektów zachował wszystkie 45. Sprawdzono także
rzeczywistą grawitację i upadki, ruch po schodach z innymi pracownikami,
produkcję zestawu, wyposażenie, selekcję RTS, rozkazy i Save/Load.
Pierwsza próba izolowana wykryła pozostający obrót po abort; poprawka
zeruje całą przejściową pozę. Testu starej animacji nie osłabiono.

[Akceptacja](../../output/m8-humanoid-acceptance.json),
[obraz z gry](../../output/humanoid-rig.png),
[pierwotne logi izolowane](../../output/m8-humanoid-isolated-logs.zip),
[pomiar CPU/GPU](../../output/humanoid-render-metrics.json).

Pomiar 128 modeli na GTX1650, Forward+/D3D12, 1280×800; kolejność ABBA,
30 klatek rozgrzewki i 120 próbek na przypadek:

| Model | CPU render, mediana ms | Skrypt animacji, mediana ms | GPU, mediana ms | Widoczne trójkąty | Widoczne draw calls |
|---|---:|---:|---:|---:|---:|

| capsule | 0.205 | 0.107 | 1.067 | 442370 | 2 |
| rig | 0.848 | 0.486 | 0.694 | 21506 | 130 |
| rig | 0.659 | 0.382 | 0.694 | 21506 | 130 |
| capsule | 0.151 | 0.062 | 0.814 | 442370 | 2 |

Scena porównawcza używa wspólnego materiału w obu wariantach. Mniejsza
geometria ogranicza koszt GPU, lecz szkielety zwiększają pracę CPU oraz
liczbę draw calls. Nie wyprowadzono z tych próbek wyniku FPS całej gry.
Skrypt odtwarzający pomiar: `tools/humanoid_render_budget.gd`.

Rozszerzenia tego fundamentu: [walka, panika i obrażenia](../combat/COMBAT_ANIMATION.md),
[wyposażanie](../economy/EQUIPPING_ANIMATION.md), [śmierć](UNIT_DEATH_ANIMATION.md)
oraz [HP przy modelu](UNIT_HEALTH_INDICATORS.md). Końcowa akceptacja tych
rozszerzeń:21 profili PASS,0 FAIL. Nie jest to odbiór pełnych sześciu klas.
