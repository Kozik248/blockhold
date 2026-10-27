# Fizyczny cykl dodatkowej klasy wręcz

Status: wdrożono i zweryfikowano w głównym projekcie. Pełna wcześniejsza baza294 PASS/442 źródła; kandydat48 PASS/446; główna integracja8 PASS/446. Późniejszy zwarty HUD ma20 PASS/447 w kopii i10 PASS/447 po wdrożeniu. [Akceptacja](../../output/resume-2026-10-18-reset8-acceptance.json), [obraz opłaconej jednostki](../../output/reset8-halberdier-art.png).

Katalog v4 przyjmuje nazwany zestaw halabardnika, którego pierwszy slot jest fizycznym przedmiotem rodzaju equipment. Poprawne dotychczasowe zestawy rycerza w wersjach1-3 zachowują koszty i format. Pozostałe identyfikatory klas są nadal rezerwacją na przyszłość; nie są działającymi klasami dystansowymi. Pierwotny etap nie rozszerzał domyślnych produktów. Późniejszy normalny opłacony łańcuch opisuje [HALBERDIER_PRODUCTION.md](../economy/HALBERDIER_PRODUCTION.md).

Cywil musi dostarczyć wszystkie oryginalne przedmioty do stojaka, zarezerwować zestaw i fizycznie dojść do punktu pobrania. Transfer zachowuje rolę wskazaną w katalogu. Brakujący manifest nie tworzy darmowej broni dla nowej klasy. Cały zestaw i ewentualny lokalny bonus HP wracają przy powrocie do pracy; śmierć oddaje każdy pierwotny ID raz. Nowy nagłówek worker_roles_version1 pozwala odróżnić rozszerzone role od starych zapisów0/1, z walidacją roli/manifesta przed usunięciem świata.

Polearm jest autorskim współdzielonym modelem z drewnianym drzewcem i metalowym grotem/ostrzem. Używa istniejącego przyłącza ramienia; kopia śmierci nie ma ID, AI ani kolizji. Inspektor, wybór klasy, grupowe rozkazy i rozpoznawanie wroga obsługują opłaconą jednostkę.

Parametry ruchu, zasięg i kadencja są dotychczasowym lokalnym wykonaniem walki wręcz, nie pomiarem halabardnika Castle Story. Fixture używa testowego zestawu i bonusu25HP; nie dodaje ich do kampanii. Osobno wdrożona poprawka zwartego HUD usuwa zauważone podczas QA nakładanie mapy i panelu rozkazów przy wysokiej skali. Pełne M5 pozostaje otwarte.
