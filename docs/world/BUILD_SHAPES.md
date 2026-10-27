# Warstwy, ściany i obwody — M4

Wybierz prefab w katalogu budowania, potem **Linia**, **Warstwa**, **Ściana**
lub **Obwód** w dolnym pasku. Dla nowych kształtów ustaw **Warstwy** (1–16).
LPM wybiera początek, przeciągnięcie określa drugi koniec, puszczenie LPM
zatwierdza grupę. R / rolka obraca cały wybrany prefab i zmienia jego odstęp.
PPM, pauza, utrata fokusu i puszczenie nad HUD anulują gest.

- Warstwa wypełnia prostokąt X/Z na początkowej wysokości. Kolejne warstwy
  leżą nad nim co wysokość całego prefabu.
- Ściana powtarza poziomą linię DDA w kolejnych warstwach. Linia ukośna jest
  połączona ścianami komórek, zgodnie z dotychczasowym modelem podpór.
- Obwód wypełnia brzegi prostokąta, pozostawia środek i nie powiela narożników.
  Prostokąt o jednej szerokości działa jako linia, a pojedyncze pole jako kolumna.
- Linia zachowuje dotychczasowe planowanie kolejnych dozwolonych prefabów.

Podgląd nowych kształtów pokazuje wszystkie całe prefaby i koszt z katalogu.
Wymiary po obrocie wyznaczają siatkę kotwic; przeciągnięcie nie rozcina cegieł.
Kształt pozostaje na wysokości początku, także przy wskazaniu innej wysokości
końca. Limit 512 prefabów / 4096 komórek jest sprawdzany przed tworzeniem
podglądów. Wysokość lub obrys poza mapą odrzuca całą grupę.

Niebieski podgląd oznacza pełny poprawny układ; kolizja, brak podpory lub limit
odrzucają wszystko. Po puszczeniu LPM walidacja jest powtarzana przez
BUILD_DESIGN. Cały kształt jest jednym krokiem Ctrl+Z / Ctrl+Y i zwykłym
zestawem indywidualnych blueprintów w checkpointcie.

Próba fizyki wykryła pracownika pozostającego na dwumetrowej ścianie bez
zejścia. Stanowisko BUILD uwzględnia teraz fizyczny zasięg pracy z poziomu
podłoża do drugiej warstwy oraz drogę powrotną po zajęciu przyszłego obrysu.
Zapytanie nie zmienia świata: tymczasowo wyklucza punkty A* zajęte przez
przyszły blok i jego prześwit, a potem przywraca graf. Wynik jest buforowany
według zadania, ID konstrukcji, stanowiska i rewizji grafu/zajętości.
Zmiana warunków podczas pracy ponawia kontrolę przed wydaniem materiałów.

Rzeczywista dwuwarstwowa ściana z sześciu bloków zużywa sześć pierwotnych
kamieni, zachowuje ID prefabów i podłoże, a cywil fizycznie wraca na wskazane
pole po jej ukończeniu. Wysokie konstrukcje i zamknięte dziedzińce nadal
wymagają zaplanowanego dojścia; nie zaliczono budowy dowolnego dużego zamku.

Próby: `build_shapes_test.gd` (siatki, limity, podpory i przyszła droga wyjścia),
`build_shapes_physics_test.gd` (pełna budowa, koszt i zejście),
`build_shapes_input_test.gd` (katalog, przyciski, warstwy, gest, pełny czerwony
podgląd, undo i Load). Regresja linii nadal sprawdza obrót, szybką mysz oraz
anulowanie nad HUD; jej kamera utrzymuje gest nad nowym responsywnym paskiem.

[Odbiór](../../output/m4-shapes-acceptance.json), [logi](../../output/m4-shapes-logs.zip),
[pełny podgląd](../../output/build-shapes-preview.png),
[sterowanie 720p](../../output/build-shapes.png).
