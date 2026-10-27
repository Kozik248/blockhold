# Cofanie, ponawianie i anulowanie planów — M4

**Ctrl+Z** cofa ostatnie planowanie; **Ctrl+Y** albo **Ctrl+Shift+Z** ponawia.
Przyciski Cofnij / Ponów są też w panelu **Projekty**. Pojedynczy klocek,
przeciągnięta linia i wklejona konstrukcja stanowią osobne kroki. Historia
przechowuje najwyżej 32 kroki po 512 prefabów / 4096 komórek. Większe partie
nadal można planować dotychczasowym narzędziem, ale czyszczą historię.

Aby anulować grupę, wybierz **Projekty → Zaznacz konstrukcje**, przeciągnij
prostokąt wokół środków prefabów i kliknij **Anuluj zaznaczone plany**.
Ukończone budynki w zaznaczeniu pozostają; zmieniane są tylko blueprinty.
Cały prefab jest jedną jednostką anulowania. Wybranie podpory bez zależnych
planów odrzuca operację: zaznacz całą zależną grupę albo zacznij od góry.
Anulowanie również jest odwracalnym krokiem historii.

Operacja weryfikuje kotwice i dokładne ID konstrukcji przed zmianą. Ukończony,
usunięty lub zastąpiony plan blokuje cofnięcie całej pierwotnej partii.
Historia nie rozbiera gotowych budynków. Ponawianie jeszcze raz sprawdza
wolne obrysy, granice, podpory i ID; przeszkoda zachowuje krok do ponownej
próby po zmianie warunków. Odtworzenie tworzy świeże ID, a następne cofnięcie
sprawdza właśnie te ID. Nowe planowanie czyści gałąź Ponów.

Zarezerwowany towar zostaje zwolniony, dostarczone składniki wracają z escrow,
a cywil zwraca niesiony składnik przez zwykłą obsługę anulowanego zadania.
Materiały zachowują swoje ID; odtworzenie planu ponownie wymaga zapłaty.
Próba fizyki obejmuje kuźnię z jednym składnikiem dostarczonym i drugim
niesionym, opóźnione refundy w puli i zapis/odczyt przed aktywacją obu zasobów.

Historia jest przejściowa dla sesji świata. Save/Load i nowa mapa czyszczą
jej uchwyty; zaplanowane prefabrykaty pozostają w zwykłym checkpointcie.
Skróty w polu tekstowym należą do edytora tekstu. Pauza i zmiana narzędzia
anulują jeszcze niewykonane żądania UI. Dwa naciśnięcia przed jednym krokiem
fizyki zachowują oba polecenia.

GameCommand v18 dodaje CANCEL_BLUEPRINTS (lista cell / construction_id),
UNDO_PLANNING i REDO_PLANNING (puste payload). Polecenia mają zerowy cel,
rewizję i cell, zachowują autoryzację nadawcy, kontekst świata i ochronę
przed powtórzeniem. Starsze koperty nie przyjmują nowych operacji.

Próby: `blueprint_history_test.gd`, `blueprint_history_physics_test.gd`,
`blueprint_history_input_test.gd`.
[Odbiór](../../output/m4-history-acceptance.json), [logi](../../output/m4-history-logs.zip),
[przyciski 720p](../../output/blueprint-history.png).

Dodano [przenoszenie i obrót grupy planów](BLUEPRINT_MOVE.md), także objęte
historią. Planowanie warstw i dalsza edycja grup pozostają zadaniami M4.
