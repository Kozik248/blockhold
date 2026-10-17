# M0: semantyczne deskryptory fizycznych surowców

Czytnik `tools/read_reference_resource_descriptors.py` odczytuje16 nazwanych prefabów z level9/15/17, po sprawdzeniu pełnych bajtów, nagłówka MonoBehaviour, sumy MD5 obojętnego JSON i hashy plików instalacji przed/po. Eksportuje wyłącznie nazwy, skalarne znaczniki/ilości, hash i lokalizatory. Profile z deskryptorami delegatów pozostają obojętnymi danymi; nie są wykonywane ani eksportowane.

RawFiber ma Plant1; RawIron — RawIron1; IronIngot — Iron1; GlassIngot — Glass1; RawStone — Stones1. Wood_DoublePlank_AA i Wood_SinglePlank mają po PlankBlock1. Stone_Brick i Stone_DoubleBrick mają po StoneBlock1. Nazwa „Double” nie oznacza automatycznie dwukrotności ilości semantycznej. Wood_SingleLog ma WoodBlock1. Encombrement jest surową statystyką, nie kilogramami ani potwierdzoną pojemnością noszenia.

`output/m0-installed-resource-descriptors.json` nie potwierdza wymienności wariantów, ilości zaobserwowanej w grze ani zużytych kosztów budowy. Rozróżnia kontener blueprintu od fizycznego prefabowego przedmiotu. Dwa Grip na prefabie są poprawne; dwa wybrane deskryptory fizycznego obiektu są niejednoznaczne. Nie zmienia katalogu ani balansu Blockhold.

Regresja: `output/m0-resource-descriptor-tests.json` —200 testów PASS,30 fingerprintów źródeł, bez zmiany podczas uruchomienia. Trzynastoelementowy dotychczasowy indeks pozostaje na czas pełnej regresji gry niezmieniony; nowy raport jest na razie samodzielny.

Integrated into the immutable evidence index:14 reports and 67 verified installed source files. Full reader/index acceptance remains200 PASS with30 fingerprints, source_changed=false. Previous index/report snapshots remain preserved. This independent Python/output update does not change the frozen Godot sources.
