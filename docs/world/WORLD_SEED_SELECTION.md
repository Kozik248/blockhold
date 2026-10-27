# Wybór ziarna wyspy

Menu nowej gry udostępnia pole Ziarno. Ziarno istniejącej partii można odczytać w szczegółach jej zapisu. Puste pole zachowuje dotychczasowe losowanie; liczby 1–2147483647 wybierają konkretną wyspę. Błędne wejście pokazuje czytelny komunikat przy polu i zachowuje możliwość poprawienia tekstu, bieżącą scenę oraz oczekujący odczyt. Dopiero poprawny Start rozpoczyna generowanie.

Wybrane ziarno przechodzi przez istniejący generator, sesję i niezmieniony format zapisu. Restart po rzeczywistym zniszczeniu kryształu zachowuje ręczne ziarno i tryb; odtworzono identyczne bajty wokseli i bazę startową. Nowy powrót do menu domyślnie ponownie proponuje losową wyspę. Dla pustego pola restart zachowuje dotychczasową ścieżkę losowania. Ziarno opisuje mapę; symulacja i polecenia korzystają z osobnego zapisanego stanu RNG.

Kandydat 6CPU+4GPU oraz główna integracja6CPU+4GPU PASS przy tych samych542 źródłach. Odbiór obejmuje rzeczywiste nowe Invasion, zapis/odczyt, porażkę, restart i nową losową sesję; natywne kliknięcie Start i cztery skale UI. Wizualne QA znalazło początkowo niewidoczny komunikat przy 150%; umieszczono go przy polu i dodano kontrolę faktycznego prostokąta. Szybka sekwencja błędnych wejść ujawniła odroczony układ odłączonego menu; naprawiono ochronę cyklu życia bez usuwania asercji. Obie diagnozy zachowano.

Katalog92 rekordów i30 hashy wejściowych zgodne. Pełna macierz267CPU+96GPU nadal dotyczy osobnej zamrożonej bazy538; ten odbiór nie deklaruje pełnej aktualnej macierzy. Dwa długie benchmarki nieponowione. Parametry generatora, gospodarki, fal i walki bez zmian. Cały plan pozostaje otwarty.

[Odbiór](../../output/resume-2026-10-22-reset18-world-seed-acceptance.json).
