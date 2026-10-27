# Przezbrojenie w mijance

Cywil idący po opłacone wyposażenie korzysta z tymczasowej mijanki na tych samych zasadach co inne cywilne przejścia. EQUIPPING pozostaje przezbrojeniem: rezerwacja stojaka i pierwotny cel nie giną, a ekwipunek przechodzi dopiero po fizycznym dojściu. Nie zmieniono bramek Stop/Hold/Defend ani zachowania walki.

Kontrolowany korytarz z bocznym polem odtworzył zastój: niższeID miało rozkaz ruchu na drugi koniec, wyższeID szło po miecz w przeciwną stronę. Dawny filtr busy_waiter wykluczał EQUIPPING. RED10/3 zachowano; zmiana jednego filtra daje13/0CPU i14/0GPU, z oryginalnymID miecza i odstępem kapsuł. Odbiór obejmuje13CPU/4GPU oraz nowe naturalne CPU128/0 iGPU129/0, bez grantów, przyspieszeń ani wstrzykniętego terenu w naturalnych partiach. Pięć obrazów obejrzano.

Historyczna pełna628 miała440PASS/1FAIL: naturalny cywil utknął w EQUIPPING. Dawny snapshot nie zapisywał przejściowych pól ruchu; zwykły Load i ponowne Rearm działa, a świeża próba bez zmiany produkcji także przeszła128/0. Nie dowiedziono więc dokładnej przyczyny tamtego przejściowego przypadku. Oddzielny, deterministyczny zastój klasy przezbrojenia odtworzono i naprawiono. Pasywne próbki naturalnych prób zapisują teraz także ścieżkę, indeks kroku, czekanie, mijankę i rozkaz; asercje pozostają.

[Odbiór644](../../output/reset34-equipping-traffic-acceptance.json), [diagnoza historyczna](../../output/reset34-first-defender-diagnosis.json). Pełna644/453 działa oddzielnie i nie otrzymała jeszcze wyniku. Windows642 jest wcześniejszym pakietem. Cały plan otwarty.
