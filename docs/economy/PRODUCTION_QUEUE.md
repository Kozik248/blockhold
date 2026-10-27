# M3 — partie i zarządzanie produkcją

Narzędzie Zleć produkcję pokazuje „Partie” (1–20). Jedno kliknięcie ukończonego
stanowiska zamawia tę liczbę pełnych receptur. Pień daje 2 deski na partię,
Kuźnia 1 miecz. Liczba jest utrwalona przy kliknięciu i nie zmienia się przed
wykonaniem w kroku fizyki. Każda partia ma własną intencję, komplet materiałów
i postęp; odczyt nie łączy jej z sąsiednimi partiami ani nie powtarza zamówienia.

Przycisk Kolejka otwiera listę ręcznej produkcji. Pauza zwalnia wykonawcę,
rezerwacje, dostarczone składniki i ładunek, zachowując intencję oraz zarobiony
czas pracy. Wznów ponownie zbiera komplet i kontynuuje pracę. Usuń odrzuca tylko
wskazaną intencję. Materiały wracają fizycznie z tymi samymi ID; zużyta,
ukończona receptura nie podlega zwrotowi. Późny rozkaz na usunięty ID jest pusty.

Pauza/anulowanie rodzica usuwa stare automatyczne zależności i ich obietnice
wyniku. Inne aktywne zapotrzebowanie wyznacza nowe zależności ze zwróconego
materiału. Nie pozostaje oczekiwanie na deskę obiecaną przez wstrzymaną partię.
Odczyt używa wcześniejszego pola `task_intents.active`; nie zapisuje właścicieli
ani starych rezerwacji. Wstrzymane zlecenia pozostają w zapisie, usunięte znikają.

Lista zachowuje istniejące wiersze i konstruuje najwyżej 20 na stronę. Można
przeglądać całą kolejkę przyciskami Wstecz/Dalej. Zamykanie panelu/przełączanie
narzędzia nie usuwa pracy. Panel jest domyślnie zamknięty, aby nie zasłaniać
stanowiska przy pierwszym kliknięciu. Wszystkie przyciski kolejkowane są do
fizyki, respektują menu pauzy oraz blokują wejście do świata pod panelem.

## Granice i zgodność

GameCommand wersji 4 dodał opcjonalny `CRAFT.payload.batches`. Wersja 5 dodaje
`SET_INTENT_ACTIVE` i `CANCEL_INTENT`, adresowane trwałym ID intencji z pustą
listą jednostek. Wersje 1–4 zachowują wcześniejszy zakres; wersje 2/3 CRAFT
zamawiają jedną partię i nie przyjmują nowego payloadu. Całe zamówienie partii
odrzuca się przy braku stanowiska, miejsca w kolejce lub ID; nie powstaje
częściowe zamówienie ani spalony ID. Powtórzenie numeru, obcy nadawca i stary
kontekst po odczycie są odrzucane. Zastąpiona stacja unieważnia stare CRAFT.

Koszty, czas i ilości pochodzą z obecnej receptury; nie zmieniono ich w tym
etapie. Format pojedynczej intencji nadal ma `quantity=1`.

## Produkcja ciągła i cel zapasu

Selektor narzędzia produkcji ma Partie, Ciągle, Do zapasu i Wyłącz. Wybierz tryb
i kliknij gotowe stanowisko. Do zapasu używa liczby 1–100; wykonuje pełne partie,
więc cel 3 przy recepturze 2 desek daje 4 sztuki. Bilans uwzględnia także transport,
escrow, fizyczne dropy czekające na pulę/kolider, odzysk zawalenia oraz aktywne
obietnice produkcji. Dzięki temu opadający produkt lub inna zamówiona partia
nie powodują podwojenia zamówienia. Po faktycznym zużyciu zapasu cel ponawia pracę.

Tryb ciągły utrzymuje najwyżej jedną własną partię na stanowisko; brak surowca
pozostawia jedno zapotrzebowanie, a nie rosnącą kolejkę. Zakładka Automatyzacja
w panelu pokazuje tryb/cel i umożliwia pauzę, wznowienie oraz wyłączenie.
Polecenie SET_PRODUCTION_POLICY wersji 6 jest ogrodzone ID i rewizją konstrukcji.
Wyłączenie polityki nie usuwa niezależnych ręcznych partii ani gotowych produktów.

Opcjonalny DTO `production_policies` wersji 1 zawiera cel, tryb, limit, aktywność
i zarobiony czas jednej partii. Odczyt rekonstruuje z niego zapotrzebowanie po
zwrocie rzeczywistych składników; nie przenosi starych rezerwacji. Błędne ID
stanowiska, duplikat, nieznany tryb i postęp ponad czas receptury odrzucają odczyt
przed skasowaniem świata. Starszy zapis bez polityk nie uruchamia automatyzacji.

Native próba przechodzi częściowy checkpoint, osiąga 4 deski dla celu 3, odczytuje
cel, buduje dwie palety z dwóch desek i uzupełnia zapas ostatnią kłodą. Potem
sprawdza pojedyncze żądanie trybu ciągłego, pauzę, dostawę surowca i kolejną
rzeczywistą partię. GPU sprawdza kliknięcie stanowiska oraz przyciski polityki.
[Filtry magazynów](STOCKPILE_FILTERS.md) są wdrożone; nowe łańcuchy wymagają
osobnych pomiarów i pozostają kolejnym krokiem M3.

Podpowiedź wiersza pokazuje rzeczywisty powód oczekiwania: brak magazynu,
składników, zajęte stanowisko lub pauzę. Cel pokryty zamówionymi partiami jest
opisany jako pokryty towarem lub zamówieniem, bez twierdzenia, że produkt już
istnieje. Odczyt wykorzystuje wspólną migawkę diagnostyczną HUD i nie tworzy
zadań, rezerwacji ani ID. Zmiana zakładki wraca do pierwszej strony.

Ręczne partie oraz zlecenia drzew mają priorytet −10 do 10 w polu wiersza.
Wyższy jest wybierany wcześniej, gdy cywil szuka następnej pracy. Zmiana
nie przerywa zarezerwowanej pracy, nie zwraca składników i nie zeruje czasu.
Automatyczne zależności dziedziczą priorytet nadrzędnego zlecenia, także po
ponownym zaplanowaniu. Zapis korzysta z istniejącego pola TaskIntent.
GameCommand v10 dodaje SET_INTENT_PRIORITY dla trwałego ID; stary lub usunięty
cel i błędny zakres/typ nie zmienia kolejki. UI kieruje zmianę przez fizykę.

Dodatkowa próba Kuźni przerywa automatyczną rzeczywistą pracę, zwraca oba
oryginalne składniki, zapisuje pauzę i czas, wznawia, wyłącza ponownie podczas
pracy i wykonuje jedną ręczną partię z tych samych sztuk. Asercja końcowa
sprawdza fizyczny miecz, a nie obietnicę bilansu. Wspólny test pliku przechodzi
SaveManager z ręczną partią, polityką i filtrem naraz; wadliwa transakcja
nie zastępuje wcześniejszego poprawnego pliku.

## Próby

Native Jolt potwierdza 3 kłody → 6 desek po checkpointcie w trakcie pierwszej
partii. Próba Kuźni przerywa rzeczywistą pracę, odnosi oba oryginalne składniki,
odczytuje dwie wstrzymane partie, wznawia częściowy czas, anuluje pierwszą,
ponownie zwraca te same sztuki i wykonuje drugą jako dokładnie jeden miecz.
GPU sprawdza prawdziwe kliknięcia, paginację 25 zleceń, menu pauzy i zamknięcie.
Podglądy: [partie](../../output/craft-batches.png), [kolejka](../../output/production-queue.png).

Panel ma widok „Pozostałe zlecenia”: pojedyncze kopanie, rozbiórka i przywołanie.
Pokazuje wyłącznie ręczne intencje z trwałym ID, z nazwą rodzaju oraz X/Y/Z.
Dostęp do panelu jest również w narzędziach Przywołaj i Rozbierz przez „Zlecenia
pracy”; Kop zachowuje przycisk „Zlecenia drzew”, a selektor widoku daje przejście
na pozostałe zadania. Zmiana narzędzia ustawia jego domyślny widok. Odczyt świata
wraca do Zaznacz; ponowne wybranie narzędzia otwiera zachowany panel.
Pauza, wznowienie, usunięcie oraz priorytet używają tych samych zweryfikowanych
GameCommand co pozostałe intencje. Nie ma osobnej kolejki ani nowego formatu
save. Automatyczny transport, dostawy i projekty budowy nie są ręcznymi
intencjami tego widoku. Stronicowanie ogranicza ekran do dwudziestu wierszy.
Widoki ręcznych intencji sortują wiersze od wyższego priorytetu, a remisy
według trwałego ID. Zmiana kolejności ekranu nie przestawia zadań menedżera,
nie przerywa pracy i nie obiecuje kolejności dojścia: przy równym priorytecie
wykonawca nadal uwzględnia własne położenie i dostępność.
