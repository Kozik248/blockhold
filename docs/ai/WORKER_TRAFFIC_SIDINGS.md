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

[Odbiór](../../output/m2-traffic-return-acceptance.json) · [Logi](../../output/m2-traffic-return-logs.zip)

## Okno29 — powrót bezczynnego cywila i jawny marsz wojskowych

Po osiągnięciu celu cywil może na chwilę pożyczyć swoje pole przechodzącej jednostce. Poprzednio zwykłe ustąpienie zastępowało zakończony rozkaz nowym trwałym Move: aktor nie wracał. Teraz przejściowy protokół zachowuje powrót. Jeżeli pole jest jawnym końcowym celem innego rozkazu, dotychczasowe zwolnienie zajętego celu pozostaje. Wzmocniony test zachowuje oryginalne cztery cele, Save/Load i minimalny odstęp; dodatkowo wykrywa nowe trwałe Move po już osiągniętym celu. RED9/2, po poprawce11CPU i2GPU PASS; obrazy obejrzano. [Odbiór609](../../output/reset29-idle-courtesy-acceptance.json).

Ten sam protokół zatoczki obejmuje teraz wojskowego wykonującego jawny MOVE w stanie DIRECT_MOVE. Pozostałe dotychczasowe warunki postoju, zakotwiczenia i rezerwacji pozostają. Rozszerzenie nie obejmuje walki, Hold, Defend lub Stop. W nowym kontrolowanym przejściu czterech cywilów rzeczywiście pobiera cztery skończone mieczeID8/9/10/11 przez Rearm, ustawia się przez zwykłe Move/Stop, następnie po rzeczywistym Save/Load wykonuje cztery przeciwne cele przez bramę i schody. Sprawdzane są także ID wyposażenia, odstęp oraz dodatkowe Stop po dotarciu.

Przed poprawką42 kontrole/1FAIL: nie kończył się wspólny marsz. Po zmianie42CPU/43GPU PASS,16 powiązanychCPU i3GPU PASS, w tym obrona zajętego celu, obrona w marszu, Hold dystansowy i kontakt grup w walce. [Odbiór611](../../output/reset29-military-junction-acceptance.json), [zamrożone źródła](../../output/reset29-current611-military-move-manifest.json). Kadr nowego testu powstaje po dodatkowej fazie Stop; sam obraz nie zastępuje asercji wcześniejszego dotarcia.

To kontrolowany test geometrii z240 tickami i czasem4, nie naturalne zarobienie mieczy i nie pomiar zgodności Castle Story. Naturalne partie Treningu mają osobne dowody czasu1 i rzeczywistego wydobycia. Pełna macierz426 dla611 pozostaje osobnym, jeszcze nieukończonym przebiegiem.


M2 okno29: jawny Atak zachowuje intencję podczas rzeczywistej przebudowy grafu. RED25/1 accepted0/3, po zmianie47CPU/49GPU,9CPU+3GPU PASS. Trzy fizyczne miecze, żywe dokończenie grafu bez nowego rozkazu, Save/Load pierwotnego checkpointu, faktyczne kontakty, późniejszy Stop i odrzucany trwale odcięty cel.3obrazy obejrzane. output/reset29-attack-navigation-acceptance.json. Jedna bramka worker.command_attack, bez zmiany statystyk i formatu zapisu. Nie udowodniono przyczyny naturalnego odrzucenia609/611. Główne613/562metadanych; świeży CPU613 przez run_natural_training w toku. Wydanie611 pozostaje ostatnim odebranym pakietem, nowego eksportu613 jeszcze nie uruchomiono.
