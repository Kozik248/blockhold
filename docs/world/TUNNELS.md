# Drążenie tuneli — kontrakt M3

Trwała strefa typu Tunel ma prostokątny obszar i wysokość co najmniej dwóch
komórek. Początek zaznaczenia jest dolną komórką ściany do usunięcia;
podłoga leży o jedną komórkę niżej. Górna kotwica i objętość pozostają zgodne
z istniejącym formatem flag. Strop i podłoga poza obszarem nie są wydobywane.
Jest to reguła prototypu Blockhold, nie potwierdzony pomiar Castle Story.

Wymagany odbiór:

- Cywil otwiera dolny i górny blok pierwszej kolumny, następnie wchodzi
  w powstały korytarz i drąży kolejne kolumny z boku na wysokości podłogi.
- Nie korzysta z dachu jako stanowiska kopania. Front jest dostępny dopiero
  po sprawdzeniu fizycznej geometrii, zasięgu i spójnej nawigacji.
- Pauza, limit, filtry, współdzielone roszczenia i transport zachowują bilans
  oraz ID materiałów. Ochrona schodów innych kopalni pozostaje wiążąca.
- Wielopolowy prefab musi w całości mieścić się w zaznaczeniu; jego część
  poza tunelem nie zostaje przypadkowo usunięta.
- Skanowanie frontu ma budżet i wznawia się między tickami. Brak dostępnego
  frontu zatrzymuje pracę, zachowując flagę i ekipę dla zmiany warunków.
- Zapis zachowuje obszar, typ, wysokość, filtry, pauzę i limit. Niepoprawny
  tunel zostaje odrzucony przed wymianą świata. Przydział po odczycie pozostaje
  ręczny, zgodnie z dotychczasowym kontraktem flag.
- Renderer sprawdza prawdziwy wybór rodzaju, wysokość, gest, edycję i 720p.

Wdrożono powyższe reguły. W narzędziu Kop / Ścinaj zaznacz Trwała strefa,
wybierz Tunel i wysokość. Alt + przeciągnięcie LPM wyznacza prostokąt od
dolnej ściany; wysokość pochodzi z kontrolki, a nie z końca gestu. Zaznaczonych
cywilów przypisz PPM do flagi. Karta udostępnia pauzę, limit, filtry i Edytuj;
inspektor zmienia szerokość, długość, wysokość i położenie.

Front jest skanowany pierścieniami od pracownika, od dołu kolumny, najwyżej
256 kandydatów na wywołanie. Kursor wznawia skan i resetuje się po zmianie
geometrii lub grafu. Roszczenia kopania są wspólne z kamieniołomami. Brak
frontu nie zwalnia ekipy. Pełny magazyn także po podniesieniu kamienia zachowuje
przydział i dokładnie ten sam ładunek do czasu dostępnej dostawy.

GameCommand v16 dodaje TUNNEL_AREA. Checkpoint sprawdza wysokość, granice,
typ i maskę przed wymianą świata. Próba zapisu po usunięciu bloku, ale przed
aktywacją zasobu w puli, potwierdza brak powtórnego kopania i duplikacji ID.

Dowody: tunnel_test.gd, tunnel_physics_test.gd i tunnel_input_test.gd,
[odbiór](../../output/m3-tunnel-acceptance.json), [logi](../../output/m3-tunnel-logs.zip),
[inspektor 720p](../../output/tunnel-editor.png), [korytarz](../../output/tunnel-corridor.png).
Końcowe CPU i GPU mają source_changed=false. Nie zaliczono tym samym
automatycznych przydziałów ani całego zakresu M3.
