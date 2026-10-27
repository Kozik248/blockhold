# Ręczne ekipy po Save/Load

Nowy zapis zachowuje ręczne przydziały cywilów do kopalni, ścinania,
zbierania i tuneli. Po odczycie karta pokazuje tę samą ekipę; nie trzeba
ponownie zaznaczać pracowników i wydawać PPM. Pauza i limit pozostają.
Obniżony limit nowych przydziałów nie usuwa istniejących członków,
również podczas odczytu. Do pracy i Stop nadal zwalniają przydział.

Każda flaga zapisuje `manual_workers`: stabilne ID aktorów, bez obiektów,
bieżących ścieżek, roszczeń ani rezerwacji zasobów. Walidacja całego zapisu
przed teardown odrzuca nieistniejących/obcych aktorów, zmarłych, spadających,
wojsko, sprzeczny rozkaz oraz powtórzone ID w jednej lub kilku flagach.
Odtwarzanie korzysta ze świeżych encji świata i dopiero później przywraca
limit, który nie może odrzucić poprawnie zapisanej dotychczasowej ekipy.

Automatycznych członków nie zapisuje się jako ręcznych. Po odczycie jawna
polityka Auto uzupełnia strefę na zwykłych zasadach; ręczne członkostwo
liczy się do docelowej wielkości ekipy. Starsze pliki bez `manual_workers`
zachowują poprzednią regułę: strefy pozostają, ale ręczny przydział trzeba
wydać ponownie. Jest to opcjonalne rozszerzenie checkpointu.

Niesiony towar nadal ma ten sam logiczny ID. Przy pełnym istniejącym
magazynie odczyt zachowuje towar i ekipę do pojawienia się miejsca.
Gdy magazynu nie ma, dokładnie ten przedmiot wraca jako fizyczny drop,
dostępny do uruchomienia budowy pierwszej palety; ekipa pozostaje.
Nie jest przywracany stary HAUL/MINE ani callback poprzedniego świata.
Ukończone wykopy i ścięte drzewa zachowuje teren/zapis. Częściowy czas
badanego podzadania flagi nie jest nowym trwałym rekordem postępu.

Test logiki sprawdza dwa ręcznie przypisane ID, pauzę, ekipę ponad obniżony
limit, rozdzielenie od Auto i starszy format. Błędne oraz powtórzone
referencje nie niszczą bieżącej sceny. Native CPU/GPU obejmuje zapis podczas
transportu, pełny magazyn, nową paletę, dokładny ID dostawy, wznowienie
kolejnego bloku oraz odczyt po zniszczeniu ostatniej palety przed następnym
tickiem AI. Regresja UI sprawdza rzeczywiste kontrolki i ZSTD w 720p.

[Odbiór](../../output/m2-crew-acceptance.json),
[wszystkie próby i poprawki fixture'ów](../../output/m2-crew-logs.zip).
