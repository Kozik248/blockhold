# Palety biomów w zainstalowanym edytorze referencji

Źródło: lokalna instalacja Castle Story. Wersja docelowa1.1.10a pozostaje niepotwierdzona. Raport: [m0-installed-editor-biome-palettes.json](../../output/m0-installed-editor-biome-palettes.json). Czytnik nie uruchamia Lua ani gry i nie odczytuje zapisów użytkownika.

WeTerrainBrushSettingsMenu.lua wybiera osobno paletę terenu i roślin przez GetBiomeName(). Green wskazuje SummerTerrainType/SummerPlantType; Desert i Winter wskazują odpowiednie własne metadane. Każda paleta terenu zawiera pięć symboli w tej kolejności: TerrainType.Grass, Snow, Pavement, ThickGrass, Clover. Palety roślin mają sześć pozycji1–6. Nazwy i ikony zależą od biomu; w Winter symbol Grass ma klucz compactedsnow, Snow — powderysnow, ThickGrass — crunchysnow, Clover — stickysnow. Pavement zachowuje klucz pavement.

To nie dowodzi równości z identyfikatorami wokseli Blockhold. W referencji występuje osobny wybór powierzchni, nazwany symbolami TerrainType. Przypisanie jego wartości liczbowych, materiałów i kolorów, prefabów roślin oraz ich dropów wymaga osobnego dowodu. W raporcie te pola pozostają null, runtime_observed=false. Na podstawie samych etykiet nie zmieniono kosztów, zasobów ani wyglądu gry.

Sześć plików Meta i plik menu są związane z raportem przez SHA256. Czytnik wymaga dokładnej deklaratywnej postaci i pełnego przepływu trzech gałęzi; odrzuca dodatkowy kod, dynamiczne wyrażenia, brakujące/zdublowane/przestawione pozycje i przekierowaną gałąź. Testy obejmują11 przypadków.


## Wybór biomu w metadanych C#

[Raport wyboru](../../output/m0-installed-biome-selection.json) sprawdza cztery kompletne przepływy oraz trzy deklaracje enumów. GetBiomeName odczytuje GameParam.Map.biomeName z Asset_Map. BiomeToLoad pobiera Environment.BiomeIndex, a następnie wybiera z BiomeIndex.Biomes element przez predykat Biome.Name == GameParam.Map.biomeName. To dowód odczytu i wyboru według nazwy; sposób zapisu mapy oraz powiązanie konkretnej instancji Biome z materiałami i prefabami pozostają osobne.

GetBiomeType rozpoznaje dokładne nazwy Green=0, Desert=1, Winter=2. Niepasująca nazwa zwraca0 tylko w tym getterze. Nie dowodzi to renderowania nieznanego biomu jako Green: wybór BiomeToLoad używa innego przepływu i exact-name predicate.

Enumy Brix.Engine.FlatWorld.TerrainType i Brix.Engine.VoxelTerrainType potwierdzają Grass=2, Snow=3, Pavement=5, ThickGrass=7, Clover=9. Są to wartości zadeklarowanych typów referencji, bez przypisania do wokseli Blockhold. Zarejestrowanie globalnego TerrainType w Lua nie zostało jeszcze prześledzone. Pełne listy, w tym różnice enumów, są w raporcie. Nie utożsamiać ich na podstawie podobnej nazwy.

Czytnik sprawdza kolejność/opcody wszystkich instrukcji, cele skoków, sygnatury i typy generyczne. Deklaracje enumów wymagają Int32 oraz dokładnego zestawu nazw i stałych.12 nowych testów obejmuje mutacje instrukcji, skoków, sygnatur, generyków i stałych. Żadna metoda gry nie została uruchomiona. Materiały, kolory i dropy pozostają niezmierzone.


## Serializowany indeks materiałów i prefabów

[Raport zasobów](../../output/m0-installed-biome-assets.json) odczytuje jeden BiomeIndex z level8: GameObject92, komponent575, skrypt713,408bajtów. Niezależny nagłówek Unity i pełne zużycie bajtów są sprawdzone; surowe referencje przechodzą kontrolę typów i rozwiązują się do rzeczywistych Material oraz Transform/GameObject.

| Biom | Materiał | Serializowana kolejność sześciu roślin | Drzewo | Głazy |
| --- | --- | --- | --- | --- |
| Green | TerrainNextGen | Plant_F,A,B,C,D,E | Sapin | BoulderMat |
| Desert | DesertBiome | DesertPlant_F,A,B,C,D,E | DesertSapin | BoulderDesertMat |
| Winter | WinterBiome | WinterPlant_F,A,B,C,D,E | WinterSapin | BoulderMat |

Green i Winter wskazują ten sam Transform głazów199 w level8. To nie dowodzi równości zasobów/dropów ani aktywnej populacji. Kolejność listy prefabów jest potwierdzona; sposób powiązania indeksów UI z listą runtime pozostaje osobny.

Materiały mają różne odnośniki, ale wszystkie trzy zapisują `_Color=[1,1,1,1]`. Ten wektor nie jest dowodem białego terenu. Pola materiału mogą przechowywać także dane niebędące kolorami: `_XRayFocus` zawiera współrzędne większe od1. Raport rozróżnia surowe Vector4 i Float od effective_rendered_colors=null. Pięć odnośników tekstur na materiał zapisano bez rozwiązywania lub eksportowania ich zawartości. Shader, atlas, światło i aktywne nadpisania wymagają dalszego ustalenia.

Nie kopiowano tekstur ani modeli do Blockhold. Nie uruchomiono metod gry i nie odczytano zapisów użytkownika. Nazwy Sapin oraz Plant_A itp. są nazwami obiektów źródłowych, nie tłumaczeniem interfejsu ani obietnicą zachowania gospodarki.10 nowych testów odrzuca m.in. brakujące/zdublowane biomy, błędne referencje, liczbę pozycji i niefinitywne parametry materiału.

## Metadane atlasów i wspólny shader – okno38

[Nowy raport](../../output/m0-installed-biome-materials.json) rozwiązuje wszystkie15 odwołań do odrębnych obiektów Texture2D i wspólny Shader110 w sharedassets2.assets: `Castle Story/Terrain/Terrain 2 MultiTrans`. Pełne odczyty natywnych drzew typów i skróty źródeł sprawdzono. Shader deklaruje10 właściwości, w tym pięć slotów tekstur.

| Zapisana właściwość | Nazwa obiektu tekstury | Deklaracja shadera |
| --- | --- | --- |
| `_MainTex` | Diffuse | Base Atlas Tex |
| `_NormalTex` | Normals | Base Normal Map |
| `_TransTex` | Transitions_Diffuse | Transitions Atlas Tex |
| `_TransNormalTex` | Transitions_Normals | Transitions Normal Map |
| `_SpecularTex` | Transitions_Specular | Transition Specular Tex |

W każdym z trzech biomów zapisane obiekty mają2048×2048,12 mipów,format12/DXT5 i wymiar2D. Dla_MainTex/_NormalTex/_TransTex zapisano scale=(0.0625,-0.0625),offset=(0,0); dwa pozostałe sloty mają scale=(1,1),offset=(0,0). Są to surowe transformacje materiału, nie dowód układu kafli ani używanych runtime współrzędnych UV. Nie eksportowano pikseli, programów shaderów ani modeli.

PlayerSettings podaje bundleVersion=`1.0`, a BuildSettings wersję Unity=`5.6.5f1`. Te pola nie ustalają rzeczywistej wersji gry; nie należy opisywać instalacji jako CastleStory1.0 ani uznawać docelowego1.1.10a za potwierdzone.

[Odbiór](../../output/reset38-python-biome-materials-result.json):16 nowych/721 wszystkich testów Python PASS,38 raportów i80 odrębnych plików referencji. Dwa niezależne odczyty dały identyczne raporty. Pozostają mapowanie enumów na UV/przejścia, wiązanie Lua, rzeczywiste nadpisania runtime, wygląd i dropy.


## Pakowane współrzędne UV — okno39

[Raport](../../output/m0-installed-terrain-uv.json) sprawdza trzy kompletne, wybrane sygnaturami przepływy VoxelMeshInfo i deklarację pola typeVariante jako Byte. get_type odczytuje górne4 bity, get_variante dolne4 bity. GetUv w trybie0 zwraca x=variant,y=type; dla dowolnego niezerowego argumentu rozdziela każdą nibblę na pary bitów: x=(variant&3)|((type&3)<<2), y=((variant>>2)&3)|(type&12).

Są to całkowite współrzędne przed transformacją materiału/shadera. Nie ustalono przypisania TerrainType do zapakowanego type, znaczenia lub faktycznego wyboru argumentu trybu, pikseli atlasu ani końcowego wyglądu biomów. Nie należy utożsamiać wartości enumu z zapakowanym typem na podstawie podobnych nazw. Nie uruchomiono metod gry ani nie wyeksportowano tekstur/programów shaderów/modeli/zapisów.

[Odbiór](../../output/reset39-python-terrain-uv-result.json):12 nowych/733 wszystkich testów Python PASS,39 raportów/80 źródeł. Testy mutują każdą instrukcję/wartość, cele skoków, długość przepływu, offsety i typ pola. Dwa odczyty raportu są identyczne; integralność dowodów sprawdzona SHA/CRC. Wersja gry1.1.10a nadal niepotwierdzona.


## Przypisanie globalnego TerrainType w BigLib — okno39

[Raport](../../output/m0-installed-lua-terrain-binding.json) potwierdza pełne109 instrukcji BigLib i101 instrukcji inicjalizatora LuaLibs oraz trzy zgodne sygnatury generyczne: pola _enumTerrainType, konstruktora deskryptora i wywołania CreateDynValue. BigLib przypisuje do script.Globals["TerrainType"] deskryptor **Brix.Engine.VoxelTerrainType**. Nie jest to podobnie nazwany Brix.Engine.FlatWorld.TerrainType. Odczytano wszystkie stałe właściwego enumu; pięć pozycji palet ma wartości Grass2,Snow3,Pavement5,ThickGrass7,Clover9.

To zastępuje wcześniejszą lukę dotyczącą samego przypisania nazwy w BigLib. Nie dowodzi, że każda instancja skryptu używa BigLib, że nie ma późniejszych nadpisań globali, ani że wartości enumu są bezpośrednio zapakowanymi typami lub kaflami renderowanego atlasu. Nie wykonano Lua ani metod gry. Aktywna ścieżka renderowania i wersja1.1.10a pozostają osobne.

[Odbiór](../../output/reset39-python-lua-terrain-binding-result.json):16 nowych/749 wszystkich testów Python PASS,40 raportów80 źródeł. Każda instrukcja/operand i sygnatury wywołań, skoki, generyki, backing enumu i kompresowane tokeny są sprawdzane. Dwa niezależne odczyty raportu identyczne; SHA/CRC dowodów zweryfikowane. Nie zmieniono identyfikatorów terenu Blockhold ani formatu MapProject.


## Column surface metadata - window39

[Accepted evidence](../../output/reset39-python-column-surfaces-result.json):18 new/767 total Python tests PASS,41 reports/80 sources; two identical independent reads, source SHA and evidence ZIP CRC/all-entry SHA verified. Seven complete instruction flows establish GrassBrushSettings Int32 terrainType storage, VoxelEngine column wrappers and LayerVoxelEngine column-crust implementation. The latter updates only packed Color32.b metadata at key x | (z << 16), with outside guards. One closed eight-instruction argument block proves the brush passes candidate x,z and its settings type to SetColumnType; outside branches and exception/filter entries cannot enter this block midway.

This is a column API/storage proof, not an interpretation of the whole brush method or proof that every surface/overlay is two-dimensional. Color32.b is packed metadata, not blue rendered color. Active implementation instance, atlas mapping, serialization, coordinate limits and target version1.1.10a remain unverified. No game/Lua execution or reference assets exported.


## Most tabeli ustawień Lua - okno40

[Odbiór](../../output/reset40-python-lua-terrain-settings-result.json):16 nowych/783 wszystkich testów Python PASS,42 raporty80 źródeł. Dwa niezależne odczyty identyczne; źródła i ZIP zweryfikowane SHA/CRC. Dwa kompletne wrappery UIGameObserver delegują do WeTerrain.GetLuaBrushSettings/SetLuaBrushSettings. Oddzielnie sprawdzono zamknięte prefiksy, gałęzie ITerrainType i końcowe return/signal: zagnieżdżona tabela terrainType.terrainType otrzymuje boxed Int32 gettera, a setter odczytuje Number i przekazuje conv.i4 do ITerrainType.set_TerrainType. Źródłem ustawień w obu gałęziach jest GetBrushSettings(); lokale korzeni nie są później zastępowane ani wystawiane przez adres. Wszystkie zewnętrzne skoki/switch i przepływ wyjątków są sprawdzone.

Nie zinterpretowano całych228/225 instrukcji metod ustawień ani pozostałych pól. Nie dowodzi to rejestracji globalnych funkcji UIGame, aktywnej klasy pędzla, walidacji poza gałęzią, aktywnego renderowania lub wyglądu biomów. Wersja1.1.10a pozostaje niepotwierdzona. Nie wykonano metod gry/Lua, nie wyeksportowano jej zasobów ani zapisów.


## Normalizacja rozmiaru pędzla - okno40

[Odbiór](../../output/reset40-python-brush-size-result.json):14 nowych/797 wszystkich testów Python PASS,43 raporty80 źródeł. Dziewięć kompletnych przepływów, deklaracje i pełna deklaratywna sekcja Lua Size sprawdzone; ponowny odczyt identyczny, SHA/CRC dowodów zweryfikowane. Bazowy BrushSettings przechowuje Single sizeRatio, inicjalizowany-1. Getter Size zapisuje wirtualną wartość domyślną, gdy ratio jest uporządkowanie mniejsze od0, następnie wywołuje Clamp01; setter najpierw zapisuje surową wartość i przekazuje wirtualne ConvertedSize do highlight/grid.

Bazowe wirtualne gettery zwracają min1,max20 oraz dokładny Float32 default0.4000000059604645. ConvertedSize wywołuje RoundToInt((max-min)*Size)+min; nie ustalano reguły zaokrąglania połówek. GrassBrushSettings dziedziczy bezpośrednio po BrushSettings i nie deklaruje własnych metod rozmiaru, ale nie jest to uniwersalny zakres wszystkich klas/aktywnych instancji.

Suwak Lua ma ciągłą wartość0..1, pobiera size.size, wyświetla size.sizeString i dosłowny sufiks px. Sufiks nie dowodzi średnicy w wokselach ani jednostek świata. Promień/średnica, rzeczywisty kształt, aktywny pędzel i wersja1.1.10a pozostają niepotwierdzone. Rozmiarów1/3/5/7 Blockhold nie zmieniono na podstawie samej etykiety UI.


## Konsumenci wielkości podglądu — okno41

[Odbiór](../../output/reset41-python-brush-highlight-result.json):14 nowych/811 wszystkich testów Python PASS,44 raporty80 źródeł. Siedem kompletnych przepływów bez handlerów wyjątków oraz dziesięć wybranych pól i ich typy/static sprawdzono; deklaracje wirtualne i dziedziczenie ustawień ponownie zweryfikowano. Drugi odczyt identyczny, źródło i archiwum SHA/CRC sprawdzone.

Bazowe UpdateBrushHighlight ustawia flagę active z Active && !StandBy, a wielkość pobiera przez callvirt ConvertedSize także poza tym warunkiem. BrushHighlight.set_Size zapisuje Single i nadaje obu obiektom CircleHighlight/SquareHighlight lokalną skalę Vector3(value,value,value). WorldGridController setter zapisuje value/2.0 do parametru materiału nazwanego _Radius, getter mnoży odczyt przez2.0. GrassBrush i RemoveGrassBrush po wywołaniu bazy wybierają odpowiednio pola DefaultBrushColor/DefaultRemoverColor tylko przy Active && !StandBy.

Lokalna skala, nazwa _Radius i typ Color nie dowodzą rzeczywistej średnicy/promienia, kształtu prefabów, skali rodziców, programu shadera, literalnych kolorów ani wyglądu biomów. Nie uruchomiono metod gry i nie eksportowano jej pikseli, modeli, shaderów ani zapisów. Parametry pędzla Blockhold pozostają własnymi wartościami; docelowa wersja referencji1.1.10a nadal niepotwierdzona.


## Wybrany zserializowany atlas — okno42

[Odbiór](../../output/reset42-python-terrain-atlas-result.json):18 nowych/829 wszystkich testów Python PASS,45 raportów82 źródła. Wbudowany level20 zawiera MondeAtlasComponent116, właściciel29, pełne592bajty. Terrain_LOD0 ma15mapowań i12odrębnych deskryptorów VisualEntry oraz typed padding2048/inner8/outer0. Powtórny odczyt identyczny; źródła i ZIP sprawdzone SHA/CRC. Dodatkowe pliki to level20 i sharedassets20.assets. Nie czytano pikseli tekstury.

Pięć znanych kluczy edytora ma deskryptory Grass2, Snow3, Cobblestone5, ThickGrass7 i Clover9. SandType4 wskazuje nazwę deskryptora Mud — nazwy pól/deskryptorów nie są pomiarem kolorów. Zapisane mapowania obejmują także wartości38/44/54 i55/57/59; trzy pary współdzielą deskryptory, a dziewięć par light/dense ma jawne metadane konwersji. Nie wolno utożsamiać wszystkich tych kluczy z czterobitowym typem starego VoxelMeshInfo.

Snow i Empty mają to samo bazoweuv(3,3), lecz inne dane przejść. UV, warstwa, flagi special/transitions i wagi wierszy nie wystarczają do wniosku o pikselach lub wyglądzie. Kolory deepTypeColors są kluczami tabeli, a nie końcowym kolorem terenu. Ten komponent wybranej sceny nie dowodzi aktywnej instancji w każdej grze/edytorze ani braku nadpisań runtime. Powiązanie z rendererem, jednostki UV i wersja1.1.10a pozostają osobne. Nie zmieniono materiałów ani formatu map Blockhold.


## Typowane wyszukiwanie atlasu — okno42

[Odbiór](../../output/reset42-python-atlas-lookup-result.json):23 nowe/852 wszystkie testy Python PASS,46raportów82źródła. Piętnaście kompletnych przepływów Brix.Core bez handlerów wyjątków,22 wybrane pola, typy słowników/delegatów, surowe sygnatury i właściciel zagnieżdżonych callbacków sprawdzone; drugi odczyt identyczny, SHA/CRC dowodów potwierdzone. Parser rozszerzono wąsko o pełne, kanoniczne VAR/MVAR TypeSpec z osobnymi sześcioma testami.

MondeAtlas.Init buduje osobno cache terrainType2entry z kluczy mapping i słownik lightType→denseType z dwóch zweryfikowanych callbacków. Każdy cache powstaje tylko, gdy jest null. GetEntry używa Dictionary<Int32,MondeAtlasEntry>; wybrany helper zwraca odnalezioną wartość albo default(TValue), w tej konkretnej instancji null. Null zastępowany jest mapping[0]. Clear czyści i zeruje tylko cache wpisów — nie zeruje słownika konwersji.

GetVisuals/GetUv odczytują wybrany deskryptor. GetLayer zwraca layer przy włączonych przejściach, inaczej0; wyłączone przejście/special wywołuje Vector2.one zamiast odczytu własnych UV. Getter szerokości odczytuje padding po dodatnim wyniku Unity Object.op_Inequality(...,null), inaczej zwraca literal1024. MondeAtlasComponent.Init przypisuje statyczny dicoAtlas[atlas.name]=atlas; nie jest to obserwacja wywołania metody podczas gry.

To uzupełnia statyczny kontrakt wybranego zserializowanego atlasu. Nie dowodzi jego aktywności w każdej scenie, braku nadpisań, końcowego przeliczenia współrzędnych w shaderze ani wyglądu pikseli. Nie łączy automatycznie starego czterobitowego VoxelMeshInfo z tym rendererem. Materiały, format map i parametry Blockhold nie zostały zmienione na podstawie tych dowodów; wersja referencji1.1.10a nadal niepotwierdzona.


## Klasyfikacja gestosci i pustego wpisu - okno42

Odbior output/reset42-python-atlas-classification-result.json:21nowych/873wszystkie testy Python PASS,47raportow82zrodla.6kompletnych metod bez handlerow wyjatkow,3wybrane pola i6pol enumu DensityLevel sprawdzone; drugi odczyt identyczny, ZIPCRC/SHA sprawdzone. Pierwsze przypuszczenie o zwyklym polu Int32 zostalo odrzucone przez sygnature i zachowane wraz z bledem; dowod opiera sie na rzeczywistym enumie.

DensityLevel dziedziczy System.Enum, underlying value__ ma System.Int32. Piec deklarowanych stalych:Empty0,Crust1,Packed2,Solid3,Core4. Nie dowodzi to walidacji zakresu wszystkich wartosci runtime. IsCroute(type) sprawdza density==1. Pozostale przeciazenia dopuszczaja density<=1 oraz dodatkowo:wariantInt32 arg2>0 i density<=3; wariantBoolean arg2 i density<=2; wariantBoolean+Int32 laczy te galezie. Parametr calkowity wlacza galaz o stalym progu3, nie jest dowodem dowolnego progu gestosci.

IsEmpty wywoluje UnityEngine.Object.op_Equality(GetVisuals(type),mapping[0].visuals). To nie jest porownanie samego ID0, nazwy Empty ani UV. GetTypeName pobiera nazwe wybranego obiektu wizualnego. Zgodne bazowe UV Snow/Empty z raportu45 nie wystarczaja do ustalenia wyniku tego operatora w runtime. Aktywny atlas, shader, piksele i wersja1.1.10a pozostaja niepotwierdzone. Nie uruchomiono metod referencji ani nie zmieniono parametrow Blockhold na podstawie tych danych.
