# Ustępowanie do zatoczki

Cywil oczekujący z ruchem lub zadaniem może chwilowo ustąpić do bezpiecznej
zatoczki poza dalszą trasą jednostki z pierwszeństwem. Zachowuje oryginalny
cel, stan pracy i ładunek. Ustępowanie nie jest końcem jego zlecenia.

Wyszukiwanie jest ograniczone do czterech kroków i sprawdza rzeczywisty
profil przejścia. Omija bieżące/rozpoczęte kroki jednostek, zajęte cele
oraz zatoczki, z których powrót wymagałby przejścia przez końcowy cel
jednostki przepuszczanej. Na ciasnej ścieżce głębszy cel nie może być
zablokowany przez wcześniejsze zajęcie płytszego, także gdy jego jednostka
chwilowo stoi w zatoczce.

Przy łańcuchu oczekujących zwalniane jest miejsce dla jednostki, której
pozostała trasa rzeczywiście przez nie przechodzi. Ustępujący czeka na
minięcie tego miejsca; nie wraca natychmiast przed przepuszczaną jednostkę.
Może również sam zejść z końca kolejki, gdy zablokowany poprzednik nie ma
miejsca na odwrót. Zwykłe pierwszeństwo korzysta ze stabilnych ID.

Stop nie jest nadpisywany. Bezczynny cywil bez aktywnej intencji zachowuje
dotychczasową możliwość ustąpienia i powrotu do zwykłej autonomii.
Anulowanie zadania podczas postoju zwalnia je i odkłada niesiony zasób
przez istniejący mechanizm tożsamości. Ustępowanie jest stanem przejściowym;
zapis zachowuje pierwotny rozkaz i rozpoczęty fizyczny krok, nie stare
roszczenia do przejścia.

worker_traffic_siding_physics_test odtwarza cztery jednostki przy wejściu,
bramę, schody jako zatoczkę i zablokowanie przed Save/Load. Sprawdza wszystkie
cztery oryginalne cele i minimalny odstęp kapsuł. Zachowano też stare próby
zamiany celów, cyklu, przewozu, schodów i Stop. Najnowsza dobrana regresja CPU
obejmuje 26 profili PASS, w tym te przypadki oraz 24-osobową gospodarkę.
Nie jest to dowód rozwiązania każdego geometrycznie niemożliwego rozkazu
ani domknięcie całego M2.
## Utrata drogi podczas postoju

Po ustąpieniu pracownik czeka na kompletny graf nawigacji. Sama przebudowa
nie zwalnia jego zadania ani niesionego materiału. Jeśli po zakończeniu
przebudowy pierwotny cel pozostaje niedostępny, zadanie autonomiczne
zostaje przerwane: rezerwacja wraca do kolejki, a jeden fizyczny materiał
zachowuje swoje ID. Nie jest to dalsze oczekiwanie na innego pracownika.

Ręczny ruch zachowuje wskazany przez gracza cel. Panel wyjaśnia brak drogi;
po przywróceniu dojścia jednostka wznawia ten sam rozkaz i usuwa stary
komunikat. Test worker_traffic_return_physics wykonuje rzeczywisty marsz
do zatoczki, transakcję nawigacji, utratę dojścia, fizyczny zwrot materiału
oraz Save/Load. 24 asercje CPU i 27 GPU PASS; obraz traffic-return.png
obejrzano. Siedem powiązanych profili CPU również przeszło.

[Odbiór](output/m2-traffic-return-acceptance.json) · [Logi](output/m2-traffic-return-logs.zip)