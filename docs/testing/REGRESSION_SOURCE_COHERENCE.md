# Wynik całego przebiegu i zmiany źródeł

Runner zapisuje osobno wyniki zestawów oraz globalne `run_passed`. W czasie nieukończonego przebiegu globalny wynik ma wartość null. Po ostatnim teście jest true wyłącznie przy zaliczonych zestawach i niezmienionym snapshotcie monitorowanych źródeł.

Kod0 oznacza spójny sukces. Kod1 oznacza porażkę zestawu lub uruchomienia. Kod2 oznacza zmianę źródeł podczas przebiegu; raport wskazuje `source_changed_files`. Liczba zaliczonych zestawów pozostaje faktycznym wynikiem ich asercji. Przykład: passed1/failed0 przy source_changed=true daje globalny wynik false i kod2, a nie sukces całego uruchomienia.

Lukę odtworzono przed poprawką: rzeczywisty runner zwracał0 po zmianie komentarza w nieuruchamianym pliku testowym, mimo że raport poprawnie wykrywał zmieniony hash. Kontrolowany plik należał wyłącznie do prywatnej kopii i został przywrócony po próbie. Następnie zweryfikowano trzy przypadki nowego kodu: czysty sukces0/true, rzeczywistą zmianę2/false przy zaliczonym zestawie oraz celowy timeout1/false. Oba negatywne raporty i wcześniejszy kod zachowano.

Główna integracja2CPU+1GPU PASS na525 źródłach z globalnym wynikiem true. Zmienia się tylko tests/run_regression.ps1; dane i kod rozgrywki pozostają identyczne. Dotychczasowy katalog86 nadal odpowiada wszystkim zapisanym w nim hashom. Pełnej macierzy ani długich benchmarków nie ponawiano dla tej zmiany runnera.

[Odbiór](../../output/resume-2026-10-20-reset15-source-coherence-acceptance.json). Cały plan pozostaje otwarty.
