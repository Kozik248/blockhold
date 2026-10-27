# Opcjonalne wyposażenie z kilkoma płatnymi pociskami

Katalog wyposażenia v6 może definiować do czterech osobnych slotów amunicji. Każdy wymaga własnego fizycznego przedmiotu i ID. Wersje1–5 zachowują poprzedni kontrakt, a domyślne pliki danych nie dodają łucznika, strzał, receptur ani parametrów walki. Cztery sloty są granicą autorskiego protokołu; nie deklaracją pojemności kołczana referencji.

Stojak wymaga całego zdefiniowanego kompletu przed rozpoczęciem przezbrajania. Strzał wybiera pierwszy dostępny slot w stałej kolejności i przenosi wyłącznie jego oryginalny ID do wykonawcy lotu. Pozostałe pociski nadal należą do jednostki. Wyposażenie po strzale może mieć częściowo pusty magazynek, lecz wszystkie trwałe przedmioty pozostają obowiązkowe. Każdy slot amunicji musi mieć zerowy bonus HP. Śmierć i powrót zwracają wyłącznie nadal posiadane przedmioty; już wystrzelony pocisk pozostaje osobnym właścicielem swojego ID.

Widoczny licznik oraz podpowiedź pokazują rzeczywistą liczbę pocisków. Wskaźnik noszonej amunicji znika dopiero po ostatnim strzale. Native sprawdza4skale oraz szerokość tekstu, aby licznik nie był tylko uciętym końcem etykiety. Uzupełnienie odbywa się przez dotychczasowy powrót do pracy i odbiór kompletnego zestawu; nie dodano automatycznego przeładowania w walce.

Scenariusz dostarcza rzeczywistą logistyką sześć oryginalnych przedmiotów: łuk, ochronę głowy i cztery strzały. Czterokrotnie wykonuje normalny Atak z dotychczasowym autorskim profilem fixture. Częściowy magazynek i lecący pocisk przechodzą Save/Load; zdublowany ID zostaje odrzucony przed teardown. Powrót oraz śmierć przy wyczerpanej puli zachowują sześć rozłącznych ID. Po zakończeniu zagrożenia cywil fizycznie zbiera pociski i trwały sprzęt, napełnia ten sam stojak, ponownie się uzbraja i strzela odzyskanym przedmiotem. Nie przyznaje się darmowych zamienników ani nowego zdrowia.

Kandydat15CPU+6GPU PASS na wspólnych525 źródłach, potem4CPU+2GPU głównej integracji PASS i świeży eksport86. Zachowano dwie wcześniejsze porażki fixture odzysku: nieprzywrócony budżet aktywacji oraz pozostawionego żywego przeciwnika podczas pracy cywila. Naprawiono wyłącznie fixture. Osobny batch starszych testów, podczas którego zmieniono niepowiązany plik fixture, miał source_changed=true i został wykluczony z odbioru; spójne14CPU wykonano ponownie na zamrożonym snapshotcie. Pełnej bieżącej macierzy352 oraz2 długich benchmarków nie powtarzano. Cały M5 oraz plan pozostają otwarte.

[Odbiór](../../output/resume-2026-10-20-reset15-ammunition-capacity-acceptance.json). Cały plan pozostaje otwarty.
