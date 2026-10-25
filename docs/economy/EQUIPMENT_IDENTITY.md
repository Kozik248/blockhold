# Wyposażenie i tożsamość konkretnej sztuki

Definicje są w `data/equipment_catalog.json`, niezależnie od bajtów terenu.
Klucz `knight.sword` wskazuje istniejący przedmiot `sword`, rolę rycerza
i ilość jednej sztuki. Loader sprawdza rodzaj przedmiotu, unikalne klucze/role,
ilości i zgodność dotychczasowego kosztu. Niepoprawna aktualizacja zachowuje
poprzedni kompletny katalog. Numery materiałów pozostają mostem starszych danych.
Pozostałe klasy, zestawy wielu przedmiotów, pancerz i amunicja wymagają dalszej
implementacji i pomiarów. Widoczna tarcza nadal jest częścią modelu rycerza.

Jedno `resource_id` miecza przechodzi przez fizyczny drop, magazyn, cargo,
stojak i wyposażenie pracownika. Stojak i pracownik przechowują ten numer jako
`equipment_resource_id`, z kluczem definicji `equipment_key` w snapshotcie.
Przekazanie najpierw zmienia obu właścicieli, potem publikuje sygnał: synchroniczny
obserwator zapisu nie widzi miecza przypisanego do dwóch miejsc. Zwykłe surowce
zużywane w Kuźni znikają; wykonany miecz ma własne nowe ID, zachowywane w dalszym obiegu.

Powrót do pracy upuszcza ten sam miecz na wolnym polu. Powtórzony rozkaz nie
tworzy nowej sztuki. Zniszczenie stojaka zwraca jego wyposażenie z tym samym ID.
Śmierć wyposażonego pracownika odzyskuje jego miecz jako zwykły fizyczny drop;
przed publikacją czyści wyposażenie. Pełna pula lub wykorzystany budżet fizyki
zachowuje żądanie z ID do późniejszej aktywacji i zapisu. Upadek poza świat
podlega zwykłym regułom fizyki zasobów.

`entity_identity.version = 5` wymaga obu pól wyposażenia w każdym zapisanym
pracowniku i stojaku: dodatnie ID i znany klucz przy posiadanej sztuce,
zero i pusty klucz bez sprzętu. Wspólna kontrola unikalności obejmuje aktorów,
dropy, cargo, budowy, intencje i sprzęt. Błędny klucz, brak wymaganego pola,
przypisanie cywilowi/pustemu stojakowi lub powtórzone ID odrzuca odczyt przed
usunięciem świata. Kontener SaveManager pozostaje w wersji 1.

Wersje 1–4 i zapisy sprzed nagłówka pozostają obsługiwane. Dawny załadowany
stojak oraz żywy rycerz otrzymują po jednym świeżym ID przy odczycie, powyżej
zapamiętanej historii alokatora. Ponowny zapis używa wersji 5; dalsze odczyty
zachowują nadane numery. Rezerwacje pracowników nadal odtwarza się od nowa.

Próby obejmują walidację katalogu i atomowe odrzucenie błędnych właścicieli,
migrację starego zapisu, plik ZSTD oraz rzeczywistą dostawę, uzbrojenie,
odłożenie, ponowną dostawę i uzbrojenie, śmierć i odczyt oczekującego dropu.
Podczas sygnałów wyposażenia sprawdzana jest poprawność całego snapshotu.
Szczegółowe raporty i zakres regresji są w sekcji realizacji planu.
