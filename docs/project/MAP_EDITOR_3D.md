# Przestrzenna edycja projektu mapy

W edytorze przycisk **Podgląd3D** otwiera cały teren i kolorowe punkty znaczników. Wybierz **Dodaj teren**, **Usuń teren** lub **Maluj materiał**, następnie rozmiar bryły oraz materiał. LPM i przeciąganie tworzą jedną operację. Dodawanie wypełnia powietrze obok trafionej powierzchni; malowanie zmienia istniejący teren, a usuwanie go wycina.

PPM obraca kamerę, ŚPM przesuwa ujęcie, kółko przybliża. W trybie **Obracaj** działa też LPM. **Cała mapa** dopasowuje wszystkie narożniki terenu i znaczników do proporcji widoku. **Wróć do projektu** lub Esc wraca do warstwy. Pusty projekt wymaga dodania pierwszej warstwy w widoku2D.

**Cofnij/Ponów** ma wspólną historię z edytorem warstw. Każde zakończone pociągnięcie od razu zmienia projekt; obraz aktualizuje się w tle, zachowując ostatnie ujęcie. Dwa szybkie kliknięcia pozostają dwoma krokami historii. Esc anuluje trzymany, niedokończony gest. Zbyt duża operacja jest odrzucana w całości.

Sześciany i kule mają własne rozmiary1/3/5/7 komórek; limit4096 komórek i64 operacje historii chronią pamięć prototypu. Nie są pomiarami narzędzi CastleStory. Wyboru dokonuje promień kamery w dokładnej, niezmiennej kopii wyświetlanej siatki. Edytor nie odczytuje stanu fizyki gry i nie uruchamia partii. Kolorowe punkty pokazują znaczniki; można je ustawiać zarówno w warstwie, jak i w przestrzeni.

Wybierz tryb **Znaczniki**, a następnie kryształ, jeden z czterech startów cywilów, drzewo, roślinę włóknistą, kotwę lub wejście wrogów. Kliknij górną ścianę terenu. Jeden zakończony gest umieszcza jeden znacznik; przeciąganie nie tworzy szeregu obiektów. Ponowne kliknięcie przełącza drzewo, roślinę lub kotwę. **Usuń znaczniki** usuwa wszystkie rodzaje ze wskazanej komórki. Boczne ściany i kliknięcia poza terenem nie zmieniają projektu. Cofanie jest wspólne z widokiem warstwy. Kolorowe punkty są oznaczeniami, pełne modele obiektów pozostają osobnym etapem. Edytor dopuszcza nieukończone ustawienia; **Testuj mapę** sprawdza warunki startu.

[Odbiór692](../../output/reset39-spatial-markers-acceptance.json):4CPU4GPU,33PNG o sprawdzonych skrótach i8 obejrzanych nowych obrazów. Natywne wybory narzędzi, cztery starty cywilów, usuwanie i wspólne cofanie sprawdzono przy75/100/125/150%. Format MapProjectv1 zachowano.

[Odbiór690](../../output/reset38-spatial-sculpt-acceptance.json):8CPU5GPU,52 kontrole samego przejścia promienia przez siatkę, rzeczywiste gesty75/100/125/150%,40 plików PNG o sprawdzonych skrótach i21 obejrzanych obrazów. Zachowano wcześniejszy odczytowy [odbiór685](../../output/reset38-map-preview-acceptance.json) oraz dwie wykryte porażki szybkich gestów na poprzedniej kolejce. Obecna wersja zachowuje dotychczasowy MapProjectv1 i metadane.

Pełne M10 pozostaje otwarte: biom/powierzchnia, pełne obiekty referencji, wymiana między komputerami i pełne partie we wszystkich zgodnych trybach wymagają osobnych odbiorów.


## Window39 current698 reconciliation

Native698 static own object art is accepted4CPU4GPU: orbit-only Models checkbox, seven authored objects/eighteen mesh instances/twelve shared groups; edit modes use pins. No actor scene instantiation, AI or colliders; fitting uses logical marker positions instead of headless renderer readback. Native695 brush feedback is accepted4CPU4GPU: green add/red remove/yellow paint prospective and held cells, release commits once, Escape cancels; render-only feedback never mutates history. These are own Blockhold assets, not reference appearance.

Latest verified standalone Windows remains695 (186CPU203GPU378PCK12normalframes16image content reviews), which includes brush feedback but predates698 object models. Compiled698v1 and diagnosticv2 fail one of200 CPU assertions: expected model top>23.8, observed22.66, despite strict enclosure and all projected corners passing. Under diagnosis; neither package is accepted. Original failures preserved.

Inventory698490 is not490PASS. Full692486 remains separate/running; frozen690484/484 independently verified. M0 now767PythonPASS,41reports80sources; column metadata verified statically, active rendering and reference version unverified. No MapProjectv1 schema change.


### Wspólne skróty historii (701)

Ctrl+Z cofa, Ctrl+Y lub Ctrl+Shift+Z ponawia w widoku warstwy i3D. Te same wpisy historii są dostępne po zmianie widoku. Skrót anuluje trzymane pociągnięcie przed zmianą historii; jego późniejsze puszczenie nie dopisuje zmiany. W polu nazwy i innych polach tekstowych Cofnij pozostaje operacją tekstu. Otwarte pliki/przeglądarka, ukryty edytor i trwająca przebudowa nie przyjmują skrótów mapy.4CPU4GPU, rzeczywiste wejście w skalach75/100/125/150 i cztery obejrzane obrazy: output/reset40-map-history-shortcuts-acceptance.json.


### Pobierz materiał (705)

Wybierz Pobierz materiał i kliknij widoczną ścianę terenu. Dopiero puszczenie myszy ustawia materiał w palecie3D i warstwy; tryb pozostaje aktywny do kolejnego wyboru narzędzia. Następnie Dodaj teren lub Maluj materiał użyje pobranej wartości. Samo pobranie nie zmienia terenu, znaczników, numeru rewizji ani Ponów. Escape anuluje trzymany wybór. Źródłem jest dokładny wyświetlany snapshot, również wtedy, gdy model projektu ma już nowszą zmianę oczekującą na przebudowę. Odbiór4CPU4GPU: output/reset40-material-sampler-acceptance.json; cztery nowe obrazy w75/100/125/150.

### Nieudana próba mapy (703)

Rzeczywista walidacja grafu i zasobów podaje sposób naprawy, np. dostępne drzewo albo połączenie rozdzielonych startów. Tekst i przycisk powrotu mieszczą się w czterech skalach. Gra nie startuje przy krytycznym błędzie; powrót zachowuje projekt i historię. To nie jest dowód pełnej ekonomii lub możliwości ukończenia partii. Odbiór4CPU2GPU: output/reset40-map-start-feedback-acceptance.json.
