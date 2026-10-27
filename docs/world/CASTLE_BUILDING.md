# Budowa zamku i zachowanie dojść

Scenariusz M4 obejmuje otwarty od góry, dwukondygnacyjny zamek 5×7:
116 prefabów, bramę i wewnętrzne schody z podestami. Koszt wynika
z dotychczasowego katalogu Blockhold: 112 kamieni i 6 desek. To prototyp
Blockhold; nie potwierdza wymiarów, HP ani pełnej zgodności z referencją.

Czterech zwykłych cywilów pobiera konkretne fizyczne materiały z magazynów.
Po pierwszych dwunastu ukończonych prefabach test wykonuje Save/Load.
Otwarcie zbudowanej bramy odbywa się przez zwykły GameCommand. Budowniczowie
kończą pomieszczenia, podłogę piętra i ściany oraz wychodzą na cztery osobne
pola na ziemi. Każdy plan zachowuje konstrukcyjne ID. Każde pierwotne ID
materiału jest zużyte dokładnie raz; magazyny i niesione ładunki nie zawierają
nieopłaconej reszty. CPU: 359 asercji PASS, source_changed=false.
GPU: 360 asercji PASS. Obraz castle-built.png obejrzano. Podczas GPU zmieniono tylko fixture wejścia flag, nie kod symulacji; raport uczciwie oznacza source_changed=true.

Budowa chroni nie tylko wyjście wykonawcy, lecz również istniejące dojścia
pozostałych żywych pracowników. Rozpoczęty krok jest reprezentowany przez
jego docelową kotwicę. Kontrola jest ponawiana przy rzeczywistym zatwierdzaniu
pracy; cache uwzględnia graf, zajętość i pozycje pozostałych jednostek.
Już odcięty pracownik nie blokuje automatycznie niezwiązanej konstrukcji.

W konstrukcyjnych miejscach kolejki najpierw wybierane są niższe poziomy,
schody i narożniki. Jawny priorytet pozostaje nadrzędny, a inne rodzaje
zadań zachowują swoje miejsca. Niedostępny/unfundowany cel nie wycina
możliwości wykonania pozostałych zleceń.

Zasięg pracy pozostaje ograniczony do dwóch metrów i testu widoczności.
Promień prowadzi do powierzchni obrysu komórki zwróconej ku ręce, zamiast
przechodzić przez dolną kolumnę do sztucznego punktu w środku projektu.
Trzeci poziom może powstać z ziemi; czwarty nadal wymaga wyższego stanowiska.
Nie wolno budować własnej bryły w kapsule ani świadomie zamykać wyjścia.

Pierwotne próby ujawniły kolejno zbyt krótki budżet, zbyt krótkie podesty
fixture, utratę dojść, niewłaściwy promień pracy i zatory wejścia/schodów.
Nie usunięto asercji materiałów, tożsamości, wyjścia ani zapisu.
Kolejne raporty i oryginalne błędy pozostają w output/m4-castle-*.json.
Nie zamknięto całego M4: mosty linowe, dachy i pełny katalog konstrukcji
pozostają odrębnymi zadaniami.
[Odbiór](../../output/m4-castle-acceptance.json) · [Wszystkie próby](../../output/m4-castle-logs.zip) · [Obraz](../../output/castle-built.png)
