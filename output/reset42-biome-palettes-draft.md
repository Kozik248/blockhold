# Palety powierzchni projektu mapy (kandydat718)

W edytorze opcja **Paleta biomu** wybiera Lato, Pustynia albo Zima. Zmiana podlega wspolnej historii Cofnij/Ponow. Paleta obejmuje tylko odsloniete gorne powierzchnie ziemi. Nie zmienia geometrii, surowcow, fizyki, nawigacji ani roslinnosci.

Sa to wlasne prototypowe kolory Blockhold: lato zachowuje dokladnie istniejacy GREEN_LIGHT60845a, pustynia c6ad72, zima d9e5e8. Nie sa pomiarem pikseli ani rekonstrukcja materialow referencji. Pełny biom, warstwy powierzchni, tekstury i warianty roslin pozostaja otwarte.

Projekt zapisuje pelny teren i wybrana palete. Domyslne lato zachowuje dokladny schemat MapProjectv1 albo v2 (jawne reguly proby). Palety niedomyslne maja scisly MapProjectv3: format,version,terrain,definition,rules(null lub obslugiwane),biome. Stare pliki bez palety wczytuja lato. Nieznane palety, brakujace pola i obce pola sa odrzucane przed zastapieniem szkicu.

Wersja2 wewnetrznego authored_map zachowuje palete przy zapisie zwyklej rozgrywki i restarcie. Stary authored_mapv1 pozostaje bez zmian. Proba edytora nadal blokuje zwykle zapisy. Eksport pliku zamraza palete w chwili otwarcia okna; pozniejsza zmiana szkicu nie zmienia oczekujacego zapisu.

Odbior natywny i samodzielny eksport sa jeszcze w toku. Nie oznaczac M10 ani calego planu jako zakonczonych.
