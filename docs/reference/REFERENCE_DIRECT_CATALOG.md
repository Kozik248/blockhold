# Statyczne receptury i zestawy referencji

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

Z tej samej instalacji odczytano 31 jawnych definicji RecipeMaker, sześć zestawów wyposażenia i osiem menu stacji. Są to fakty danych dla zapisanego hasha DLL oraz pliku menu Lua. Czytniki nie wykonują CIL ani Lua. Czasy sekundowe pozostają niezmierzone.

Zestaw wyposażenia jest listą osobnych receptur, a nie jedną recepturą o wielu wynikach. To rozróżnienie jest istotne dla przyszłego planowania, kolejek, fizycznych ID i ubierania klas.

| Zestaw | Osobne receptury | Łączne wejście | Jednostki Work |
|---|---|---|---:|
| HalberdierKit | Poleaxe, KettleHat | 1 Iron, 1 PlankBlock | 20 |
| ArcherKit | Bow, Quiver, Cap | 1 Fabric, 2 PlankBlock, 1 Rope | 30 |
| KnightKit | Sword, Shield, Helmet | 5 Iron | 30 |
| ArbalistKit | CrossbowWeapon, CrossbowPouch, CrossbowMorion | 2 Cog, 1 Fabric, 2 Iron, 1 Rope | 30 |
| ArtificerKit | Staff, Sachel, ArtificerHat | 2 Fabric, 1 Glass, 1 Iron, 80 OrangeCrystal, 1 PlankBlock | 30 |
| AlchemistKit | AlchemistPouch, AlchemistHat | 3 Fabric, 3 Glass, 30 OrangeCrystal | 31 |

| Stacja Lua | Pozycje menu w kolejności |
|---|---|
| fy_Furnace | IronIngot, GlassIngot |
| fy_PrimitiveWorkbench | Planks |
| fy_Loom | FabricPile, RopeBallot |
| fy_Workbench | HalberdierKit, ArcherKit, LanternWard |
| fy_Anvil | KnightKit, Cog |
| fy_MachineShop | ArbalistKit, BearTrap |
| fy_Laboratory | AlchemistKit, Bomb, ExplosiveBarrel |
| fy_Altar | ArtificerKit, SentinelWard, HealingWard, CaptureWard, PylonWard |

| Receptura jawna | Składniki Lua | Wynik fabryki | Work | Heat |
|---|---|---|---:|---:|
| Sword | 2 Iron | 1 Sword | 10 | 0 |
| Shield | 2 Iron | 1 Shield | 10 | 0 |
| Helmet | 1 Iron | 1 Helmet | 10 | 0 |
| Bow | 1 PlankBlock, 1 Rope | 1 Bow | 10 | 0 |
| Quiver | 1 PlankBlock | 1 Quiver | 10 | 0 |
| Cap | 1 Fabric | 1 Cap | 10 | 0 |
| CrossbowWeapon | 2 Cog, 1 Rope, 1 Iron | 1 Crossbow | 10 | 0 |
| CrossbowPouch | 1 Iron | 1 Pouch | 10 | 0 |
| CrossbowMorion | 1 Fabric | 1 Kepi | 10 | 0 |
| AlchemistPouch | 2 Fabric, 3 Glass, 30 OrangeCrystal | 1 Backpack | 21 | 0 |
| AlchemistHat | 1 Fabric | 1 Bonnet | 10 | 0 |
| Staff | 40 OrangeCrystal, 1 PlankBlock, 1 Iron | 1 Staff | 10 | 0 |
| Sachel | 40 OrangeCrystal, 1 Fabric, 1 Glass | 1 Sachel | 10 | 0 |
| ArtificerHat | 1 Fabric | 1 ArtificerHat | 10 | 0 |
| Poleaxe | 1 PlankBlock | 1 Poleaxe | 10 | 0 |
| KettleHat | 1 Iron | 1 KettleHat | 10 | 0 |
| RopeBallot | 10 Plant | 1 Rope | 10 | 0 |
| FabricPile | 10 Plant | 1 Fabric | 10 | 0 |
| Planks | 1 WoodBlock | 3 Wood_DoublePlank_AA | 3 | 0 |
| IronIngot | 10 RawIron | 1 IronIngot | 0 | 2 |
| GlassIngot | 10 Stones | 1 GlassIngot | 0 | 5 |
| Cog | 1 Iron | 1 Cog | 6 | 0 |
| Bomb | 15 OrangeCrystal | 3 Bomb | 10 | 0 |
| BearTrap | 1 Iron | 1 BearTrap | 6 | 0 |
| ExplosiveBarrel | 1 PlankBlock, 10 OrangeCrystal | 1 Baril | 10 | 0 |
| SentinelWard | 40 OrangeCrystal, 1 Iron | 1 SentinelWard | 10 | 0 |
| HealingWard | 20 OrangeCrystal, 1 Iron | 1 HealingWard | 10 | 0 |
| CaptureWard | 40 OrangeCrystal, 1 Iron | 1 CaptureWard | 10 | 0 |
| LanternWard | 5 OrangeCrystal, 1 Iron | 1 LanternWard | 10 | 0 |
| PylonWard | 10 OrangeCrystal, 1 Iron | 1 PylonGround | 10 | 0 |
| FireFly | 10 BlueCrystal | 1 Firefly | 0 | 0 |

Planks w tej referencji daje trzy Wood_DoublePlank_AA z jednego WoodBlock. Obecny demonstrator projektu daje dwie deski z kłody. Sword w referencji zużywa dwa przetworzone Iron; obecny demonstrator zużywa rudę i deskę. Są to otwarte różnice gospodarki M3; nie należy utożsamiać rudy projektu z referencyjną sztabką. Migracja wymaga zachowania znaczenia wcześniejszych zamówień i zapisów, pełnych jednostek zasobów oraz pomiaru czasu. Nie zmieniono ich automatycznie na podstawie samego katalogu.

Krosno w menu ma kolejno FabricPile i RopeBallot. Piec używa Heat przy Work=0; aktualny model projektu nie implementuje jeszcze równoważnej rafinacji cieplnej. Zestawy, rafinacja i pełny katalog pozostają do wdrożenia. Odczyt 31 bezpośrednich definicji nie oznacza ukończenia wszystkich danych M0 ani całego M3.

Testy parserów: 27 PASS (10 receptur, 9 pracy/zbioru, 8 zestawów/menu), także odmowa interpretacji dynamicznych wyrażeń i obcych symboli. Pełny odczyt rzeczywistej instalacji zakończył się poprawnie.

    python tools/read_reference_recipes.py --installation "$env:CASTLE_STORY_DIR" --all-recipes --output output/m0-installed-direct-recipes.json
    python tools/read_reference_bundles.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-recipe-bundles.json

[Receptury i lokalizatory](../../output/m0-installed-direct-recipes.json), [zestawy i menu](../../output/m0-installed-recipe-bundles.json), [testy i hashe](../../output/m0-reference-catalog-tests.json).
