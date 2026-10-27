# Izolacja testu i nazwane snapshoty rejestru

Pełna CPU miała200 PASS i jeden błąd otwarcia wspólnego pliku diagnostyki.
Niezmieniony test ponowiony na tym samym źródle przeszedł; z GPU61 daje to
262 zaakceptowane profile wcześniejszego punktu. Dokładnej przyczyny odmowy
otwarcia starego celu nie ustalono; pierwotny raport i logi zachowano.

Test teraz zapisuje we własnym user:// pod profilem izolowanym przez
harness. Sprawdza flush, dokładne świeże bajty obu formatów i ponowną
walidację JSON, zamiast polegać na współdzielonym pliku poprzedniego
przebiegu. Nowe35 kontroli PASS jest częścią21 profili końcowego etapu.

Eksporter przyjmuje opcjonalne `-- --name=reference-catalog-reset4`.
Zapisuje i sprawdza plik tymczasowy, zamyka go, a potem zastępuje docelowy
pojedynczy plik przez rename. Błędy zawierają ścieżkę i kod; poprawny tmp
pozostaje dostępny przy odmowie zastąpienia. JSON/Markdown są osobnymi
operacjami; nie deklarujemy transakcji obejmującej parę plików.

Sprawdzono6 przypadków: nazwany snapshot, zastąpienie, nazwa spoza katalogu,
zabroniony znak, znormalizowany przez uruchomienie końcowy newline oraz
nieznany argument. Pierwotne błędne oczekiwanie fixture dla newline zostało
zachowane; w końcowym sprawdzeniu wymagany jest dokładnie bezpieczny cel.
[Walidacja eksportu](../../output/reference-artifact-export-validation.json).

Aktualny nazwany snapshot45 rekordów:
[JSON](../../output/reference-catalog-reset4.json), [Markdown](../../output/reference-catalog-reset4.md).
Historyczny reference-catalog.json pozostaje punktem sprzed końcowej zmiany
oprawy. Statystyki prototypu nie stają się przez to pomiarami referencji.
