# Jedno okno regresji GPU na pulpicie

Runner automatycznie rezerwuje nazwany mutex przed rozpoczęciem zestawów korzystających z GPU. Nazwa jest wspólna dla kopii projektu w tej samej sesji pulpitu Windows, dzięki czemu równoległe wywołania runnera czekają na swoją kolej. Dotyczy to także `-Test` wskazującego test GPU przy grupie headless oraz grupy all. Zwykłe zestawy CPU nie rezerwują pulpitu.

`-GpuLockTimeoutSeconds` domyślnie wynosi900. Przekroczenie czasu oczekiwania kończy wywołanie przed uruchomieniem zestawu i przed utworzeniem jego katalogu wyników. `try/finally` zwalnia mutex również po porażce lub timeoutcie testu. Raport zapisuje nazwę blokady, czas oczekiwania i moment uzyskania dostępu. Blokada koordynuje runnerów; nie blokuje ręcznej pracy użytkownika ani procesów uruchomionych z pominięciem runnera.

Odbiór obejmuje rzeczywiste dwa równoległe wywołania GPU, które wykonały się kolejno, test CPU przy zajętej blokadzie, odrzucone oczekiwanie GPU oraz celowy jednosekundowy timeout natywnego testu i udane następne uruchomienie. Zachowano celowy czerwony raport. Cztery pozytywne wykonania kandydata i pięć testów głównej integracji PASS na514 niezmienionych źródłach. Nie zmieniono symulacji ani danych gry i nie powtarzano całej macierzy.

Nie ustalono, czy wcześniejszą porażkę kliknięcia filtra spowodowały równoległe okna. Ta zmiana usuwa możliwość współbieżnego uruchamiania zdrowych runnerów GPU, bez przypisywania niepotwierdzonej przyczyny poprzedniemu zdarzeniu.

[Odbiór](../../output/resume-2026-10-20-reset15-gpu-lock-acceptance.json). Cały plan pozostaje otwarty.
