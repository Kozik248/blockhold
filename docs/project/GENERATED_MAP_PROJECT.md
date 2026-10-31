# Projekt mapy z istniejącego generatora

W menu wybierz ziarno i jeden z trzech układów: Jedna wyspa, Archipelag albo Przesmyk. Otwórz Edytor i wybierz **Generuj z ziarna**. Potwierdzenie pokazuje konkretny układ oraz ziarno; przy pustym polu wcześniej losuje i pokazuje wybraną wartość. **Zachowaj bieżący** wraca do szkicu bez jego zmiany.

Po potwierdzeniu tworzenie odbywa się w tle. **Anuluj generowanie** zachowuje poprzedni teren, znaczniki, reguły próby i historię. Udany wynik zastępuje projekt i czyści poprzednią historię; otwiera warstwę startu kryształu. Jeżeli szkic został w międzyczasie zmieniony, spóźniony wynik go nie zastąpi.

Gotowy projekt ma pełny teren, drzewa, włókna, kotwy wysp, kryształ, cztery odrębne starty cywilów i wejście wrogów. Można go dalej zmieniać w warstwie oraz3D, zapisać zwykłym Zapisz projekt, wczytać i uruchomić przez Testuj mapę. Domyślne reguły próby po wygenerowaniu pochodzą z menu; jawny profil można wybrać osobno. Powrót z próby zachowuje ten sam szkic oraz nową historię, a próbny świat nie zapisuje zwykłej partii.

To pełne źródło terenu, a nie sam preset ziarna. Nie zależy od ponownego wygenerowania geometrii przy odczycie pliku. Ziarno w nazwie opisuje pochodzenie; nie zmienia bieżącego ziarna sesji w zwykłym menu. Ponowny wybór generatora podczas potwierdzania lub pracy nie zmienia już zamrożonego żądania.

Odbiór714: [7CPU4GPU](../../output/reset42-generated-project-acceptance.json),16 nowych rzeczywistych obrazów w skalach75/100/125/150%. Trzy układy sprawdzone w czystym źródle, identyczność dotychczasowego generatora terenu i surowców oraz deterministyczność archipelagu; rzeczywiste generowanie/anulowanie, zapis/odczyt,3D i start archipelagu z czterema cywilami. [Windows714](../../output/reset42-windows714-release-acceptance.json):290CPU318GPU,386PCK,12klatek startu,27obrazów (15bezpośrednio obejrzanych,12identycznych).

Generator korzysta z istniejących własnych parametrów Blockhold; nie wprowadza pomiarów Castle Story ani nowych wartości balansu. Brakujące biomy i powierzchnie, pełne partie, drugi komputer i cały M10 pozostają otwarte. Inwentarz714 obejmuje503 zestawy; ich nowa pełna macierz trwa osobno. Zakończone500/500 dotyczą starszego709.
