# Opłacony domyślny halabardnik

Wdrożono końcowy łańcuch razem z piecem na505 źródłach:337 zwykłych profili kandydata i28 głównej integracji PASS, katalog69. [Odbiór](../../output/resume-2026-10-19-reset13-furnace-class-acceptance.json). Dwa long nieponowione.

Warsztat201 oferuje halabardę217 za1deskę/work10 oraz kapalin218 za1sztabkę żelaza/work10. Zestaw dodaje dwa niezależne, opłacone zlecenia. Nie istnieje syntetyczny przedmiot kit. Oba materiały mają odrębne fizyczne ID; własne modele przechowywane poziomo mieszczą się w koliderach i stosach. Skorygowano też wykazany audytem zwrot normalnych kryształu paliwa; pięć nowych modeli ma prawidłowe oświetlenie.

Domyślne wyposażenie zachowuje knight.sword za jeden miecz i dodaje halberdier.poleaxe wymagający obu wyprodukowanych przedmiotów. Zwykłe menu stojaka wybiera klasę bez przyznawania sprzętu. Cywil fizycznie dostarcza wszystkie itemy, rezerwuje gotowy komplet i dochodzi po niego. Własne ID przechodzą do manifestu żołnierza. Odczyt, powrót do pracy i śmierć oddają każdy przedmiot dokładnie raz. Brak kapalina odrzuca niepoprawny checkpoint przed teardown.

Nowa klasa używa istniejącego autorskiego wykonania walki wręcz oraz noszonego modelu długiej broni. Nie dodano wymyślonej referencyjnej wartości HP/pancerza przedmiotu: item_health={} i bonus0; pozostały dotychczasowe lokalne parametry ruchu, zdrowia, zasięgu i kadencji. To działający koszt/wyposażenie/rozkazy/walka/odczyt prototypu, nie pełny zmierzony balans halabardnika Castle Story.

Native zaczyna z20 prawdziwymi surowcami:4kamienie+4deski+10rudy+2paliwa. Buduje piec, warsztat i stojak, automatycznie wypala żelazo, produkuje oba itemy, dostarcza je i uzbraja cywila. Nie wstrzykuje sztabki ani wyposażenia. Osobno cały łańcuch działa wyłącznie z popytu stojaka (korzeń trwałego ciepła typu Rack). Testy obejmują rzeczywisty kontakt walki, Save/Load w połowie automatycznego ciepła i po uzbrojeniu, zwrot, śmierć i wyczerpany budżet aktywacji. Prawdziwe selektory produkcji i stojaka przeszły4 skale GUI.

Dotychczasowe łuk/kołczan/czapka pozostają trzema produktami warsztatu. Kołczan nie oznacza amunicji; nie dodano darmowego łucznika ani strzał. Pełne M5 i cały plan pozostają otwarte.
