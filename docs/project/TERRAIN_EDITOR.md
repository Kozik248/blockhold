# Szkic terenu edytora — fundament M10

`TerrainDraft` posiada własną kopię terenu128×64×128 zgodnego z obecną siatką. Nie odczytuje ani nie modyfikuje węzłów świata, aktorów, ekwipunku ani zapisów gry. Zmiany komórek są atomowe; błędna komórka, materiał, duplikat lub niepoprawny schemat odrzuca całe pociągnięcie. Puste zmiany nie usuwają ponawiania.

Paleta obejmuje obecne bajty naturalnego terenu0/1/2/3/4/214/225; struktury i wyposażenie nie należą do tego dokumentu. Maksymalnie4096komórek na operację i64cofane operacje to własne ograniczenia pamięci edytora, nie pomiary CastleStory. Usunięcie najstarszej historii nie zmienia terenu; nowa operacja po cofnięciu odcina ponawianie. Kopie wejścia i wyjścia nie udostępniają bufora modelu.

Odbiór37CPU: `output/reset35-terrain-draft-acceptance.json`. PoprzedniRED1/1 i błąd typowania pierwszego testu zachowano. To dopiero model: interfejs rzeźbienia/malowania, roślinność, starty, kryształy, walidacja grywalności, pełny format i import/eksport map oraz próba normalnej partii pozostają otwarte. Presety ziarna są oddzielnym wcześniejszym formatem.

## Panel warstwowy

Menu ma przycisk Edytor obok ziarna. Panel pokazuje32×32komórki wybranej warstwyY; początekX/Z umożliwia dostęp do całej siatki. LPM i przeciąganie malują lub usuwają teren w jednej odwracalnej operacji. Pozycja puszczenia przycisku kończy pociągnięcie także przy scalonych zdarzeniach ruchu. Wróć do menu zachowuje szkic w tej instancji menu i nie zmienia ziarna/trybu/slotu. Zamknięcie sceny/aplikacji nie zapisuje jeszcze szkicu: trwały format oraz Save/Load pozostają do wdrożenia.

Odbiór panelu:102rzeczywiste kontrole wejściaGPU, cztery skale, wpisywanie warstwy i początku obszaru, paint/erase/undo/redo; dodatkowo37CPUmodelu,48CPUprzepływu gry,113GPUmap i99GPUmenu.20obrazów obejrzano. output/reset35-terrain-editor-acceptance.json. To edytor szkicu, nie pełne M10.


## Plik szkicu terenu

TerrainDocument zapisuje własny dokument blockhold.terrain-draft v1: pełne128×64×128 bajtów, base64 i SHA256. Weryfikuje schemat, wymiary i paletę; ogranicza plik do2MiB. Zapis używa pliku .tmp i zachowuje istniejący plik odzyskiwania lub katalog, blokuje aktywny profil użytkownika. Odbiór40CPU: output/reset36-terrain-document-acceptance.json. To usługa pliku; przyciski Zapisz/Wczytaj w edytorze oraz metadane startowe i uruchamianie pełnej mapy pozostają otwarte.


## Zapis i odczyt z edytora

Przyciski Zapisz szkic i Wczytaj szkic otwierają rzeczywiste okno plików. Udany odczyt zastępuje teren oraz zeruje historię poprzedniego dokumentu; tytuł okna i podpowiedź uprzedzają o tym. Błędny plik, anulowanie i spóźniony callback zachowują teren i historię. Zapis zachowuje historię, a konflikt .tmp oraz chroniony profil daje jawny błąd. Odbiór4CPU3GPU, cztery skale,15obejrzanych obrazów: output/reset36-terrain-file-ui-acceptance.json. To szkic samego terenu: nadal brakuje metadanych startowych, roślinności i normalnej próby pełnej własnej mapy.


## Metadane pełnej mapy — model

MapDefinition weryfikuje jawny kryształ, cztery starty cywilów obecnego trybu single player, drzewa, rośliny włókniste, kotwice i wejście przeciwników. Odrzuca obce dane runtime, błędne typy, duplikaty, nakładanie, brak podpory i miejsca nad komórką. Kontrola granic poprzedza konwersję Vector3i, także dla liczb przekraczających32bity. Limity tytułu64 i kolekcji4096 są własnymi zasadami edytora. Odbiór: output/reset36-map-definition-acceptance.json. Model nie jest jeszcze podłączony do generowania, edycji markerów ani pełnego dokumentu mapy. Nie bada dostępności zasobów i nawigacji; te warunki musi sprawdzić istniejący MapStartValidator na faktycznym świecie.


## Wątek budowania własnego terenu

GenerationJob przyjmuje sprawdzone kopie terenu i metadanych. Własna mapa przechodzi przez ten sam builder chunków, solid_ids i walkable_ids co generowana wyspa; nie dodaje proceduralnej roślinności ani złóż. Zmiana konfiguracji po rozpoczęciu pracy jest odrzucana. Odbiór4CPU: output/reset36-custom-generation-acceptance.json, w tym rzeczywisty WorkerThreadPool i regresja normalnego generowania oraz kryształów paliwowych i pomarańczowych. Start sceny, jawne rozmieszczenie jednostek, restart/SaveLoad własnej mapy i przycisk testowania w edytorze pozostają otwarte.


## Start własnej mapy i projekt z metadanymi

Runtime661 przyjęty po końcowych4CPU1GPU oraz wcześniejszych6CPU1GPU. Świeża scena przyjmuje sprawdzony teren i dokładne starty, drzewa/rośliny oraz wejście przeciwników. MapStartValidator działa na rzeczywistym grafie przed startem sesji. Zapis opcjonalnie zachowuje oryginalny teren i metadane, więc odczyt i restart odtwarzają własną mapę; uszkodzone dane są odrzucane przed usunięciem sceny. Natywne wyjście z błędnej mapy i cztery skale przeszły po poprawce sygnału odłączonego GameFlow. Odbiór: output/reset36-runtime661-acceptance.json. Brak modelu kryształu został naprawiony w odbiorze output/reset36-crystal-binding-acceptance.json: scena główna używa istniejącej sceny z modelem;5CPU1GPU i6obejrzanych obrazów potwierdzają start, odczyt i restart.

MapDraft663 daje wspólną historię64 operacji terenu, znaczników i tytułu, zachowując nieukończone pozycje jako null. Trzy testy CPU: output/reset36-map-draft663-acceptance.json. To model projektu; format pliku z metadanymi, narzędzia markerów i test/powrót edytora pozostają otwarte.
