# Przenoszenie i obrót grupy planów — M4

Otwórz **Projekty → Zaznacz konstrukcje**, zaznacz prostokątem środki
prefabów, potem wybierz **Przenieś zaznaczone plany**. Ukończone budynki
w tym samym zaznaczeniu pozostają w miejscu. Całe blueprinty tworzą wspólny
podgląd; **R / rolka** obraca układ i kierunki prefabów. **LPM** zatwierdza
całą grupę w nowym miejscu, **PPM** anuluje podgląd bez zmiany źródła.

Podgląd pozostawia stare plany na mapie do zatwierdzenia. Przy sprawdzaniu
nowego miejsca traktuje ich komórki jako wolne, więc przesunięcie może
częściowo nakładać się na własny dotychczasowy obrys. Pozostałe plany,
rzeczywiste bloki, jednostki, granice i wymagania podpór nadal obowiązują.
Źródłowe ghosty nie podpierają przeniesionej konstrukcji. Zaznacz także
wszystkie plany zależne od usuwanej podpory, inaczej cała operacja pozostaje
odrzucona. Przekroczony limit biblioteki też nie tworzy częściowego ruchu.

Zatwierdzenie ponownie sprawdza dokładne ID wszystkich źródeł i geometrię
całej grupy. Usunięty, ukończony lub zastąpiony prefab odrzuca ruch bez zmian.
Ustawienie identycznego układu i kierunków w tym samym miejscu zachowuje
dotychczasowe ID, rezerwacje i postęp. Udany ruch tworzy świeże ID planów,
przerywa stare zadania i zwraca niewykorzystane materiały. Budowa w nowym
miejscu zaczyna się jako nowy, nieopłacony plan.

**Ctrl+Z / Ctrl+Y** cofają i ponawiają całą relokację razem z obrotem.
Każda próba sprawdza obecne ID i podpory; kolizja zachowuje krok historii
do późniejszej próby. Save/Load przechowuje końcowe blueprinty oraz materiały,
a przejściową historię sesji czyści zgodnie z kontraktem planowania.

GameCommand v19 dodaje MOVE_BLUEPRINTS: cell koperty jest nowym minimum
układu, payload ma targets (cell / construction_id) i rotation (0–3).
Typy bloków oraz ich obecne kierunki pochodzą ze zweryfikowanego świata,
nie z dowolnego opisu od nadawcy. Starsze koperty nie przyjmują operacji.

CPU sprawdza częściowe nakładanie, wszystkie ćwierćobroty, dokładny powrót
geometrii, zależne podpory, kolizje, granice, replay i świeże ID.
Native Jolt przenosi kuźnię z jednym składnikiem w escrow i drugim niesionym,
cofa/ponawia ruch, zapisuje oczekujące refundy i buduje nową kuźnię z dokładnie
dwóch oryginalnych materiałów. GPU wykonuje rzeczywisty prostokąt, przycisk,
R, hover, LPM, skróty i Load; panel przewija się w dostępnej wysokości 720p.

Próby: `blueprint_move_test.gd`, `blueprint_move_physics_test.gd`,
`blueprint_move_input_test.gd`. [Odbiór](../../output/m4-move-acceptance.json),
[logi](../../output/m4-move-logs.zip), [podgląd](../../output/blueprint-move-preview.png),
[panel](../../output/blueprint-move.png).

Dodano [warstwy, ściany i obwody](BUILD_SHAPES.md). Infrastruktura bram
i mostów oraz dojście do dużych zamków pozostają dalszym zakresem M4.
