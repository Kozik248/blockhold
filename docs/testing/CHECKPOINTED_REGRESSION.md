# Regresja z trwałymi punktami kontrolnymi

Sterownik `tools/run_checkpointed_regression.py` realizuje macierz zapisaną w manifeście: absolutny katalog `root`, pełne `source_sha256` oraz listy `cpu_tests` i `gpu_tests`. Każdy zestaw korzysta z istniejącego runnera PowerShell i jego izolowanego APPDATA/LOCALAPPDATA. Natywne zestawy nadal korzystają ze wspólnego mutexu pulpitu, zwalnianego po każdym zestawie.

Wznowienie: uruchom dokładnie to samo polecenie z tym samym manifestem, nazwą, grupą, silnikiem i timeoutem. Sterownik sprawdzi hashe źródeł, własnego kodu, silnika, PowerShella, ukończonych raportów, obu logów i obrazów. Nie powtarza ukończonych zestawów, także FAIL. Niepełny surowy raport zachowuje pod nazwą interrupted i ponawia tylko ten zestaw. Zmiana kodu wymaga nowego manifestu i nazwy raportu. Nie wolno podmieniać dowodów starego przebiegu.

`--max-suites N` ogranicza liczbę nowo uruchomionych zestawów; kod wyjścia3 oznacza zachowany, nieukończony przebieg. Kod0 oznacza pełny PASS,1 pełny przebieg z FAIL,2 błąd spójności/sterownika. Przed końcem `source_changed` i `run_passed` pozostają null. Kontroler zapisuje zbiorczy raport atomowym replace, surowe raporty pozostają osobno. Blokada plikowa jednej grupy jest zwalniana przez system także po śmierci procesu; ponowny start nie wymaga usuwania pliku lock. Odczyt zmienionego manifestu/źródeł/dowodów odrzuca wznowienie przed startem kolejnego zestawu.

Rzeczywista próba silnika: zatrzymano po worker_role, wznowiono equipment_catalog bez ponowienia pierwszego. Powtórzenie zakończonego przebiegu zachowało oba surowe raporty. Kontrolowane zmiany logu i źródła zostały odrzucone, pliki przywrócono. Równoległy drugi sterownik każdej aktualnie działającej grupy został odrzucony przed uruchomieniem Godota. [Dowody](../../output/reset18-checkpoint-controller-proof.json).

Aktualna pełna macierz: `.godot/coherent-validation-reset18`, manifest `output/reset18-coherent-validation-prepared.json`,267CPU+96GPU, te same538 źródeł z poprawionym fixture przyszłej wersji7. Trwające przebiegi nie stanowią363 PASS. Poprzednie nieukończone79CPU/39GPU zachowano; nie zostały użyte jako ukończone części nowej macierzy. Dwa długie zestawy nie są wybrane.

Przykład dla tej kopii (podaj lokalne ścieżki programów):

```powershell
python tools/run_checkpointed_regression.py --manifest output/reset18-coherent-validation-prepared.json --group headless --name reset18-current538-full --godot <godot.exe> --powershell <pwsh.exe>
```

Druga grupa używa tego samego polecenia z `--group gpu`. Nie zmieniaj plików zamrożonej kopii podczas macierzy. Narzędzie nie uruchamia agentów, nie publikuje wyników i nie korzysta z zapisów gracza.
