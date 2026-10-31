# Czytelny start własnej mapy

Po poprawnym sprawdzeniu startu własnej mapy kamera pokazuje kryształ i cztery starty cywilów w wolnej części ekranu. Układ uwzględnia rzeczywiste prostokąty widocznych paneli HUD. Mała wyspa nie pozostaje odległym punktem pod dolnymi kartami przy dużej skali interfejsu.

Kamera czeka dwie klatki na układ paneli, wybiera największy wolny prostokąt i dopasowuje narożniki początkowego obszaru równaniami frustum. Uwzględnia fizyczne proporcje widoku oraz aktualne FOV kamery. Własny początkowy obszar obejmuje otoczenie kryształu i punkty startowe cywilów; nie jest pełnym kadrem całej mapy. Ręczny ruch lub jawne ustawienie celu w czasie oczekiwania ma pierwszeństwo. Zwykły start map proceduralnych zachowuje poprzedni widok.

[Odbiór722](../../output/reset42-authored-view-acceptance.json):6CPU3GPU;34 obrazy o sprawdzonych skrótach,18 obejrzanych bezpośrednio i16 identycznych z odebranym718. Cztery nowe ustalone kadry przy75/100/125/150% pokazują kryształ, drzewo, czterech cywilów i zimową powierzchnię poza panelami. Testy obejmują niezależną geometrię prostokątów/frustum, rzeczywistą kamerę, ochronę ręcznego celu oraz brak zmian terenu i przekazania szkicu do edytora.

Wcześniejsze klatki starego testu palet są robione przed dwuklatkowym dopasowaniem i nadal pokazują początkowy odległy widok. Nie zastępują czterech nowych ustalonych kadrów. Zapis i wczytywanie istniejącej partii, późniejsze ręczne kadrowanie i pełne partie mają osobne scenariusze. To własna poprawka użyteczności Blockhold, nie zmierzony parametr kamery referencji.

Samodzielny Windows722v2 jest niezależnie odebrany: [raport](../../output/reset42-windows722-release-acceptance.json).538CPU576GPU390PCK,12 klatek zwykłego startu i37 obrazów treści (13 obejrzanych bezpośrednio,24 identyczne z718). Sprawdzono źródła, UID, cały zachowany skrypt718, wyłączenia PCK oraz SHA/CRC archiwów i obrazów. Pierwszy nowy test eksportu użył mapy bez kamienia; walidacja prawidłowo ją odrzuciła. Zachowane v1 oraz v2 różnią się tylko tą nową mapą testową: kamienny brzeg z wnętrzem ziemi. Nie zmieniono czasu ani asercji walidacji.

Pełna macierz722 zakończyła509 scenariuszy:353CPU,150/151GPU i5 długich. Jedyny nieudany scenariusz to naturalne uzbrojenie pierwszego obrońcy; ustalone kadrowanie i eksport mają osobne dodatnie wyniki. [Integralność pełnej macierzy](../../output/reset43-frozen722-full-verification.json). Trwa odtwarzanie fizycznego zakleszczenia powracającego cywila. Ten wynik nie zamyka całego planu ani pełnych partii.
