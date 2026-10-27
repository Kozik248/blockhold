# Fizyczne zwroty i escrow zleceń

Wdrożono w głównej grze:323 zwykłe profile kandydata i8 profili głównej integracji PASS na486 źródłach. [Odbiór](../../output/resume-2026-10-19-reset13-refund-acceptance.json). Dwa długie benchmarki nieponowione. Trzy pierwsze timeouty300s zachowano; poprawne ponowienia900s dotyczą tych samych źródeł.

Zwroty dostarczonych materiałów i snapshot escrow planują niskie miejsca przy połączonych podporach nawigacji. Planista omija palety, aktorów, oczekujące woksele i aktywne ciała; własne bufory AABB chronią pozycje tej samej partii, wspólny bufor snapshotu także różne zadania. Planowanie jest wartościowe: nie tworzy ciał ani ID i nie zmienia ilości magazynu. Zwrot zachowuje oryginalne fizyczne ID, a anulowanie czy powtórny odczyt nie dopisuje składników.

Poszukiwanie pobliskiego węzła jest ograniczone do2 pól; przejście po grafie do256 węzłów i promienia6. Przy braku miejsca lub niedokończonym grafie pozostaje dotychczasowy fizyczny fallback. To nie gwarancja odzyskania wszystkich przedmiotów w dowolnie ciasnym świecie.

Natywny scenariusz14kamieni sprawdza anulowanie, częściowy Save/Load, prawdziwy transport, wszystkieID i powtórny odczyt. Stary kod zawiódł cztery kontrole wysokości; w tej otwartej scenie ostatecznie odzyskał wszystkie kamienie. Osobny wcześniejszy pomiar pieca wykazał pięć śpiących kamieni poza zasięgiem. Nie stwierdzono zniknięcia ich ID. Diagnostykę obu przypadków zachowano. Dodatkowe15kontraktów obejmuje64pozycje, rozłączne kolidery, współdzielony snapshot, palety, istniejące ciała, przesunięty świat i fallback.

Ta integracja nie dodaje pieca, paliwa ani nowej klasy. Późniejszy wspólny etap pieca i wyposażenia został odebrany20.10.2026; opisują go FURNACE_PRODUCTION.md i HALBERDIER_PRODUCTION.md. Cały plan pozostaje otwarty.
