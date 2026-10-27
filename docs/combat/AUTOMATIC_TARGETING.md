# Sterowanie wybieraniem nowych celów M5

Przełącznik **Nowe cele** w panelu zaznaczonych jednostek włącza lub
wyłącza automatyczne wybieranie kolejnych przeciwników. Preferencja jest
osobna dla każdej jednostki. Dla mieszanego zaznaczenia panel pokazuje
„różne”; kliknięcie ustawia wspólną wartość. U cywila wybór pozostaje
zachowany i zaczyna mieć znaczenie po uzbrojeniu. Nie przerywa jego pracy.

Wyłączenie dotyczy pozyskania **następnego** celu. Rozpoczęta walka trwa,
a jawne Atak / Idź i atakuj zachowują swoje znaczenie. Przycisk Stop nadal
przerywa walkę i wstrzymuje rozkazy. Opcja nie zmienia zasięgu, obrażeń,
kadencji ani reguł wrogości. Jest to autorska kontrola prototypu, nie
pomiar niepotwierdzonej postawy Castle Story.

Polecenie grupowe `SET_AUTOMATIC_TARGETING` ma opcode40 i kopertę v25,
payload `{ "enabled": false }`, pusty cel i komórkę zerową. Wymaga
niepustej listy unikatowych ID. Cała grupa musi być żywa, własna i należeć
do bieżącego świata, zanim zmieni się choć jedna preferencja. Polecenie
nie anuluje zadań, ścieżek, formacji ani bieżącego ataku i nie przydziela
ID. Powtórzenie jest odrzucane przez zwykły licznik sekwencji.

Kontrolka GUI zamraża ID widocznego zaznaczenia i kontekst świata;
zmiana grupy przed wykonaniem kroku fizyki nie przenosi ustawienia na
nowe jednostki. Pauza i nieaktywny świat odrzucają zmianę. Aktualizacja
kontrolki nie emituje dodatkowych poleceń. Długi opis zaznaczenia mieści
się przez przycięcie i pełny tooltip; przyciski istniejących rozkazów
zachowują wymiary.

Zapis pracownika ma opcjonalne bool `automatic_targeting`. Brak pola
w starym zapisie przywraca wcześniejsze zachowanie (true), a niewłaściwy
typ odrzuca cały odczyt przed zmianą świata. Nowy świat/reset jednostki
zaczyna z true; zwykłe przezbrojenie i powrót do pracy nie usuwają
preferencji. Cel automatyczny nadal jest przejściowy, jak wcześniej;
jawny rozkaz Atak zachowuje docelowe ID w istniejącym DTO rozkazu.

Przy dodawaniu tej kontroli wydzielono z WorkerAI kwalifikację celu,
wyszukiwanie przeciwnika i wybór dostępnej pozycji kontaktu do
`worker_targeting.gd`. Stare punkty wejścia delegują do modułu. Reguły
zasięgu, obrony punktu, frakcji, geometrii prefabów i najbliższego
osiągalnego przeciwnika zachowują wcześniejsze znaczenie. Wyłączone
pozyskanie celu pomija skan przeciwników i zapytania dróg.

Akceptacja obejmuje grupę i stare zapisy, fizyczną pogoń i trafienia,
manualny atak przy wyłączonej opcji, kontynuację rozpoczętego starcia,
attack-move, natywne GUI, uchwycenie zaznaczenia, pauzę i skalę 100/150%.
Akceptacja celowana: **18 profili PASS, 0 FAIL**. Nowe profile mają
16 kontroli koperty/zapisu, 14 rzeczywistej fizyki i 10 natywnego wejścia.
Po wydzieleniu modułu powtórzono osiem bezpośrednio zależnych profili,
w tym frakcje i geometrię kontaktu. Zachowano pierwszą czerwoną próbę
przed implementacją oraz log błędu parsowania z pierwszego wydzielenia;
pominięte odwołania do aktora poprawiono przed końcowym przebiegiem.

[Wyniki](../../output/m5-auto-targeting-acceptance.json),
[obraz GUI](../../output/automatic-targeting.png),
[pierwszy błąd wydzielenia](../../output/m5-auto-targeting-extraction-error.zip).
To regresja etapu, a nie pełny ponowny przebieg 259 zestawów.
