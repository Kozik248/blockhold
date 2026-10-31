# Palety powierzchni projektu mapy

W edytorze **Paleta biomu** wybiera Lato, Pustynię albo Zimę. Zmiana ma własny wpis we wspólnej historii Cofnij/Ponów. Paleta obejmuje odsłonięte górne powierzchnie ziemi; geometria, surowce, fizyka, nawigacja i roślinność pozostają bez zmian. Podgląd warstwy uwzględnia również górną granicę świata. Widok3D i rzeczywista próba używają tej samej palety.

Są to własne prototypowe kolory Blockhold: lato zachowuje60845a, pustynia używa c6ad72, zima d9e5e8. To wartości wejściowe palety, nie pomiar wyrenderowanych pikseli referencji. Oświetlenie może zmienić wygląd koloru. Pełne biomy, tekstury, warianty roślin i malowanie osobnej warstwy powierzchni pozostają otwarte.

Domyślne lato zachowuje dokładny MapProjectv1 albo v2 dla jawnych reguł próby. Niedomyślna paleta używa ścisłego MapProjectv3: format,version,terrain,definition,rules,biome. Reguły mogą być null. Stare pliki przywracają lato. Brakujące, obce lub nieobsługiwane wartości są odrzucane przed zastąpieniem szkicu. Eksport zamraża paletę w chwili otwarcia okna; późniejsze zmiany nie zmieniają oczekującego zapisu.

Wewnętrzny authored_mapv2 przechowuje paletę również w zwykłym zapisie rozgrywki; dawny authored_mapv1 pozostaje bez zmian. Walidator odrzuca nieznaną paletę przed zmianą aktywnego świata. Próba edytora nadal blokuje zwykłe zapisy. Nowy projekt z generatora przywraca lato i nową historię, a anulowanie zachowuje poprzednią paletę wraz z Cofnij/Ponów.

[Odbiór natywny718](../../output/reset42-biome-caps-acceptance.json):6CPU3GPU,24 bezpośrednio obejrzane nowe obrazy przy75/100/125/150%. Osobny wcześniejszy kandydat:11CPU3GPU. Wynik obejmuje zgodność dawnych formatów, niezmienione trójkąty fizyki i materiały inne niż górna ziemia, prawdziwy zapis/odczyt, katalog, podgląd i próbę. Kadry próby125/150 ujawniły wcześniejszy problem startowej kamery małej mapy zasłanianej przez HUD; poprawka ma osobnego kandydata722 i nie jest częścią odbioru718.

[Samodzielny Windows718](../../output/reset42-windows718-release-acceptance.json):318 kontroli CPU,352GPU,388 wpisów PCK,12 klatek zwykłego uruchomienia,33 obrazy treści (20 obejrzanych bezpośrednio,13 identycznych z odebranym714). Cały wcześniejszy harness zachowano. Nowy inwentarz506 zestawów nie jest wynikiem pełnej macierzy. Zamrożony714 nadal ma własną działającą kolejkę503 zestawów. M10 i cały plan pozostają otwarte.


W bieżącym722 osobno odebrano [czytelny start kamery](AUTHORED_START_VIEW.md). Nie zmienia to historycznego zakresu ani obrazów718. Windows722 pozostaje osobnym odbiorem.
