# Opcjonalny fundament kusznika

Rola ARBALIST zachowuje stałe ID4, osobny klucz arbalist i własny model kuszy. Wspólna polityka klas dystansowych obejmuje rzeczywiste zużycie amunicji, cooldown, Hold, wybór celu, fizyczny pocisk i zapis/odczyt. Każdy bełt zachowuje odrębną tożsamość. Łucznik nadal ma osobny zestaw i model łuku.

Domyślny katalog nie dodaje kuszy, bełtów ani nowych receptur. Klasa wymaga jawnego, poprawnego katalogu sprzętu z profilem pocisku i fizycznymi składnikami. Testowe prędkości, obrażenia i czasy pochodzą z istniejącego autorskiego fixture łucznika; nie są pomiarami Castle Story. Statyczne mapy referencji w REFERENCE_OCCUPATION_MAPS.md nie ustalają parametrów walki ani dostępności wyposażenia.

Próba czterech opłaconych klas sprawdza Rycerza, Halabardnika, Łucznika i Kusznika, dziewięć oryginalnych składników, dwa niezależne pociski, rzeczywiste trafienia, Save/Load w locie i odrzucenie niezgodnej roli. GPU klika klasy przy skalach0.75,1,1.25,1.5. Osobny obraz formacji pokazuje wszystkie cztery ciała bez HUD; obraz interfejsu pozostaje oddzielnym dowodem.

Naprawiono również opis zaznaczenia: zmiana członków lub roli od razu odświeża wyjaśnienie i czyści je po usunięciu zaznaczenia. Odczyt diagnostyki nie wykonuje rozkazów; zwykłe okresowe odświeżanie stanów pozostaje. Oryginalny RED76kontroli/2błędy zachowano.

Odbiór output/reset30-arbalist-acceptance.json:28CPU i8 odrębnych GPU na identycznym runtime621. Pierwotna końcowa macierz ma28CPU PASS i7/8GPU; ostatni test wejścia klikał poprzedni prostokąt przycisku przed przeliczeniem kontenera. Wyłącznie fixture otrzymał dwa oczekiwania klatki przed odczytem prostokąta; oryginalna asercja jednej fizycznej rezerwacji miecza pozostaje,14/0GPU. Nie przedstawiać pierwotnych7/8 jako pełnego PASS. Osobny ślad bazowy nie przeszedł przygotowania globalnych klas i nie jest wynikiem porównawczym.

Główne źródła621/570metadanych: output/reset30-current621-arbalist-manifest.json. Pełny rejestr435=307CPU+123GPU+5długotrwałych jest inwentarzem; zamrożone macierze611 i613 mają własne procesy i zakres. Fundament nie zamyka M5, balansu, animacji, naturalnej pełnej partii ani całego planu.
