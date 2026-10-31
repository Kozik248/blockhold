# Szkic terenu edytora — fundament M10

**Aktualny zakres714:** pełny projekt mapy, znaczniki, zapis/odczyt,3D, wspólna historia, izolowana próba, opcjonalne reguły i [generowanie z ziarna](GENERATED_MAP_PROJECT.md). [Bieżące odbiory](MAP_EDITOR_STATUS.md) rozróżniają wyniki zakończone i trwające. Poniższe opisy pierwszych etapów są historyczne; ich ówczesne listy braków nie opisują dzisiejszego kodu.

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


## Przenośny projekt mapy

MapProject v1 przechowuje pełny teren z sumą SHA256 oraz tytuł i wszystkie znaczniki, także null dla nieukończonych pozycji. Format blockhold.map-project odróżnia projekt od zapisu partii i wcześniejszego pliku terenu. Import wcześniejszych terrain-draft tworzy jawne puste metadane. JSON-owe współrzędne wracają do kanonicznych liczb całkowitych. Limit3MiB, atomowy zapis .tmp, zachowanie odzyskiwania i ochrona aktywnego profilu są własnymi zasadami edytora. Cztery testy CPU, w tym37nowych kontroli: output/reset36-map-project-acceptance.json. Podłączenie nowego pliku do interfejsu, znaczniki na płótnie i test/powrót nadal otwarte.


## Narzędzia projektu w edytorze

Edytor używa MapDraft: nazwa, kryształ, cztery starty cywilów, drzewa, rośliny, podpory wysp i wejście wrogów są dostępne w selektorze, a symbole pokazują znaczniki wybranej warstwy. Usuń znaczniki zachowuje teren; całe usunięcie można cofnąć jednym krokiem. Zapisz/Wczytaj projekt zachowuje metadane i nieukończone pozycje; poprzednie pliki terenu otrzymują jawne puste znaczniki. Pięć testów CPU i trzy GPU,18obejrzanych obrazów: output/reset36-map-editor-acceptance.json. Natywne klawiatura, wybór narzędzi i plików oraz cofanie/ponawianie sprawdzono w czterech skalach. Pozostałe: Testuj mapę/powrót z zachowaniem projektu, izolacja zapisów podczas próby i grupowanie etykiety Nazwa przy skali150%.


TestMapReturn672 integrated: Testuj mapę runs authored world, return restores same draft/history/view/menu. Manual Save/Load and autosave unavailable only in trial; actual private existing save bytes unchanged, ordinary slots/recovery pass.7CPU3GPU terminal independently verified;17 images actually reviewed. Evidence output/reset36-editor-playtest-acceptance.json. Failed dotted metadata candidate preserved; final valid underscore keys. Current Windows export remains651; no whole-plan or full471-matrix claim. Follow-up: overlapping anchor/crystal glyph and camera hint overlapping HUD titles.

EditorCloseFocus main672 integrated: deferred callback now checks inside-tree, switching, visibility before grab_focus. Original editor detached/immediate-start tests also PASS, so no editor RED claim. Real standalone template with EXACT same harness hash as historical failedv1 passes101CPU112GPU clean; source changes guard and test only relative to overlay main.1CPU1GPU targeted and one actual returned editor image reviewed, output/reset37-editor-close-focus-green-acceptance.json. AllnormalZIPentrySHA+CRC verified, compiled images retained but not fully reviewed; README remains prior independently accepted release. CI37/37 accepted before focus change on previous672 fingerprint. Full plan remains open.

MapProjectCatalog674 integrated3CPU: bounded32-file sorted directJSON scan, Unicode project title, explicitrejected/truncation, oldterraincompatibility, readonlyexactbytes checksum verified before decode/load. Changed/deleted selection refused; refresh sees newdata. output/reset37-map-project-catalog-acceptance.json. Puremodelonly, user-visiblebrowser remainsnext; no runtimeplayabilityclaim. Currentcanonical reset37-current674-map-project-catalog-manifest.json/sources.zip,472inventoryonly. Frozen672471 fullmatrix controller98432 remainsseparate/live, no duplication.

MapBrowser677 integrated3CPU1GPU/16actualimages: Przeglądaj mapy in editor opens foldercatalog; backgroundThread scans bounded32directJSONs; explicit selection/refresh/load, stalefile guard, rejectedcount, Escape returnseditor. Native75/100/125/150% picker+row+stale+loaded verified. output/reset37-map-browser-acceptance.json. Largerfolders currently explicittruncation; pagination remains next. Maincanonical reset37-current677-map-browser-manifest.json/sources.zip;474inventorynotfullrun; frozen672471controller98432 separate. No runtimeplayability/wholeplanclaim.

BrowserPaging677 integrated3CPU1GPU,4actualsecondpageimages. Previous/Next retain bounded32-file background scans while covering wholefolder; rejected JSON countsperpage, page deletionclamp, clearstale selection and hashverifiedload. output/reset37-map-browser-paging-acceptance.json. Firstimportwrongpath stoppedonlyownedprocesses withidentity proof; initialCPUfixture2fails preserved and waitcorrected. EarlyGPUselected0 is NOTPASS; finalexplicitregisteredGPUselected1passed. Frozen672 full471 controller98432 separate,wholeplanopen. Nextbiome staticLua dispatch/palettes investigation, runtimeunmeasured.

TerrainBrush680 integrated4CPU2GPU12actualimages: bounded slice-editor square/round widths1/3/5/7, native exactareas/interpolateddedupdrag and one-actionUndoRedo at4scales, brush setting restored after actual trial. output/reset37-terrain-brush-acceptance.json. Widths are own prototype authoring bounds, NOT measured reference sizes (reference UI slider0..1 normalized). Whole3Dsculpting/biomes not claimed. Canonicalreset37-current680-terrain-brush-manifest.json/sources.zip,476inventoryonly. Frozen672471controller98432 independent; README still acceptedolder672package.

Okno38: ręcznie utworzony w edytorze archipelag682 odebrany4CPU2GPU i7obejrzanych obrazów. Trzy oddzielne wyspy,651komórek, wspólny przenośny MapProject i cztery odrębne prywatne profile. Sandbox/Invasion/Trening: normalny start, faktyczny ruch cywila, ścięcie drzewa i trzy kłody oraz powrót do zaimportowanego projektu. output/reset38-archipelago-exchange-acceptance.json. Pierwszy CPU21PASS; pierwszy GPU utracił fokus pierwszego selektora i5kontroliFAIL zachowano, poprawiono wyłącznie testowe skupienie okna. Runtime680 bez zmian. To lokalne profile na jednym komputerze, nie dowód drugiego komputera/multiplayer/pełnych partii.

Okno38: Podgląd3D685 odebrany5CPU4GPU,28PNG hashów i16obejrzanych obrazów. Pełny szkic, kolorowe znaczniki, obrót, zoom, dopasowanie, pusty projekt, powrót i niezmienność historii. output/reset38-map-preview-acceptance.json; MAP_EDITOR_3D.md. Pierwsze4FAIL fit były błędem testu: brak release kółka; diagnostyka potwierdziła zatrzymanie przechwycenia GUI. Oryginalny kod produktu przeszedł po poprawieniu testu. Niewłączony eksperyment input-isolation zachowano. Kolejny kandydat688 dodaje rzeźbienie; pierwszy raycast wykrył null assigned World3D, poprawiana kopia używa find_world_3d. Nie promować przed CPU/GPU.

Okno38: rzeźbienie3D690 odebrane8CPU5GPU,52CPUray,40PNG hashów i21obejrzanych obrazów. Dodawanie tylkoAIR, erase/paint tylko istniejącego terenu, sześcian/kula1/3/5/7, wspólne64Undo/Redo i atomowy limit4096. Kamera obrót/pan/zoom/FOV-aspect-fit, zachowanie ujęcia po przebudowie. Początkowe promienie Jolt poza fazą fizyki odrzucono; kolejka poprawiona przechodziła7CPU5GPU, ale dodatkowyRED wykazał2 błędy dwóch kliknięć przed następną fizyką. Finalnie bezpieczny promień przechodzi dokładną wyświetlaną siatkę, zakończone gesty są synchroniczne, tylko przebudowy siatki łączą się w tle. Wszystkie stare raporty zachowano. output/reset38-spatial-sculpt-acceptance.json; pełny484 kontroler106372 uruchomiony osobno, nie wynik484PASS. MapProjectv1/metadane i gameplay bez migracji.


2026-10-30 window42 MAIN718 accepted:6CPU3GPU24newactualimages; original prototype upper Dirt palettes Lato/Pustynia/Zima, strict projectv3/sourcev2 and exact default legacy envelopes. Real private save restore/corrupt preflight, frozen file/browser/3D/trial/return, unchanged physics and other colors. Windows718 independently318CPU352GPU388PCK12normalframes33contentimages(20direct13exact-byte714), source/PCK/harness/PNGCRC+decoded scanlines/ZIPCRC+allentrySHA verified. Acceptance output/reset42-biome-caps-acceptance.json and output/reset42-windows718-release-acceptance.json. Full714503 remains separate and running; current718506 inventory only. Camera occlusion found at125/150has separate722 candidate, no main promotion yet. No fullbiome/referencepixel/secondPC/fullparty/M10/wholeplan claim.
