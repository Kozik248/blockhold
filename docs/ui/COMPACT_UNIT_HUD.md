# Czytelny panel jednostek w małym oknie

Status: wdrożono. Kandydat10 CPU+10 GPU PASS na447 źródłach; główna integracja10 profili PASS na tych samych źródłach. Test zwartego układu ma133 asercje. [Raport główny](../../output/resume-2026-10-18-reset8-post-hud.json), [obraz](../../output/compact-unit-hud.png).

Przy zaznaczonych jednostkach i ograniczonym miejscu dolny pasek chowa duże przyciski narzędzi. Pozostają klasy/grupy i widoczna logistyka. Wyczyszczenie zaznaczenia lub wybór bloku przywraca narzędzia; boczne kategorie nadal otwierają katalog bez zmieniania aktywnego rozkazu.

Panel rozkazów ma mniejsze odstępy, a opis oczekiwania zajmuje jedną linię. Dymek zachowuje pełny opis oraz wszystkie różne powody oczekiwania grupy. Minimapka mieści się nad rozkazami, a panel statusu reaguje na swoje rzeczywiste minimum. Nie zmniejszono przycisków rozkazów. Normalny układ zachowuje poprzednie odstępy i trzy linie opisu.

GPU sprawdza1280×720 i1280×800 przy skalach0.75/1/1.25/1.5, brak nakładania widocznych paneli, działające kliknięcia klas i wybór bloku oraz zachowanie pełnego tooltipu grupy. Poprawiono też opis walki wręcz dodatkowej klasy i legendę koloru wojska na mapie. To układ interfejsu; nie zmienia zasad gospodarki, walki ani zapisu.
