# Materiały przy kolejce pracy

Widok wdrożony w głównym projekcie po sprawdzeniu kopii roboczej i pełnej
regresji wcześniejszego snapshotu. Integracja ma 10/10 profili PASS,
`source_changed=false` i własne SHA-256.

W trybie Zleć produkcję otwórz Kolejkę i wybierz **Materiały**. Widok
pokazuje pozostałe koszty aktywnych zleceń, wolne i przydzielone surowce,
istniejące towary w drodze oraz zamówione wyniki. Pauza usuwa potrzeby i
obietnice wstrzymanej produkcji; wznowienie przywraca ten sam zamiar.
Gotowe budowle nie są zapasem do ponownego wydania.

**Brak** jest pozostałym kosztem po odjęciu wolnych magazynowanych i
luźnych sztuk, przydzielonych materiałów oraz istniejących towarów
w drodze lub oczekujących na aktywację. Dostarczone składniki zmniejszają
pozostały koszt dokładnie raz. Rezerwacja i podniesienie nie tworzą nowej
sztuki. Materiał niesiony poza tymi zleceniami ma osobny licznik w opisie.

**Zamówione** pokazuje wyniki aktywnych partii, które jeszcze nie powstały.
Nie zmniejsza fizycznego braku: receptura może nadal czekać na składniki.
Przykładowo lina ma koszt jednego projektu i zamówioną partię dwóch sztuk;
do zakończenia produkcji widok pokazuje brak 1 i zamówione 2. Po zbudowaniu
projektu jedna nadwyżka leży w magazynie, a potrzeba i obietnica znikają.

Widok obejmuje cały zarejestrowany katalog zasobów. Strona tworzy najwyżej
20 wierszy, dalsze rodzaje są dostępne przyciskami Dalej/Wstecz. Długie
nazwy nie zasłaniają licznika braku; pełna nazwa i szczegółowe liczniki
są w opisie po najechaniu. Przeładowanie katalogu usuwa nieaktualne wiersze.

Odczyt nie przydziela pracy, nie rezerwuje, nie tworzy towaru i nie szuka
drogi. Snapshoty kontrolują rzeczywiste ID materiałów oddzielnie, również
dawne aliasy. Nie dodano nowego polecenia mutującego symulację.

Odbiór: 17 asercji CPU / 31 GPU, 1280×720, rzeczywisty przycisk
Kolejka, zdarzenia klawiatury skierowane do okna popupu, 29 rodzajów,
strony 20+9 i powrót do siedmiu rodzajów. Próba produkcji Jolt ma 24 asercje CPU
i 25 GPU, również dla dwóch nieaktywowanych produktów z różnymi ID,
ich checkpointu oraz braku dodatkowych partii przy kolejnych odpytaniach,
w tym rzeczywiste escrow trzech włókien i końcową pojedynczą nadwyżkę.
Dotychczasowe GUI kolejki i polityk nadal przechodzą. Oryginalne nieudane
próby nowego fixture pozostają w raportach.

Dane włókna/liny są syntetyczne. Widok nie potwierdza receptur Castle Story.

[Integracja](../../output/m3-material-balance-integrated.json) ·
[Odbiór](../../output/m3-material-balance-acceptance.json) ·
[Obraz](../../output/material-balance.png)
