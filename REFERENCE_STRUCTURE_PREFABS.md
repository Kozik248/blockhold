# 37 fabrycznych budowli — surowe HP i odporności

Czytnik `tools/read_reference_structures.py` łączy ObjectDamageReceiver
z jednoznacznym Brix.Lua.LuaDriver.Handle w level6 zainstalowanej referencji.
Pełne nagłówki i zużycie bajtów Unity są sprawdzane. Nie uruchomiono metod
gry ani nie eksportowano modeli, tekstur, dźwięków lub delegatów.

| Obiekt / fabryka | Zapisane _maxHP |
| --- | ---: |
| Catapulte / fy_Catapult | 1500 |
| Furnace | 1500 |
| HeavyDoor | 960 |
| Loom, Forge, Workbench, MachineShop, Lab, Altar | 480 |
| Toolrack, SingleToolrack | 480 |
| Porte | 480 |
| ShakyDoor, BearTrap, Palette | 240 |
| Chest | 180 |
| Window, DoubleWindow | 60 |

To wartości prefabów, a nie zmierzone początkowe HP. Zachowano również
_hp (często3), regen, opóźnienie, progi, flagę Invincible oraz pięć
surowych pól odporności: melee, piercing, magic, explosive, siege.
Sam odczyt prefabów nie ustala wzoru redukcji. Osobny późniejszy
[odczyt DamageRules](REFERENCE_DAMAGE_RULES.md) potwierdza etap
damage×(1-resistance); efektywne HP i cały wynik runtime pozostają null. Nie przypisano tych liczb
terenowi lub wszystkim cegłom, a balans prototypu pozostał bez zmian.

Zakres obejmuje 37 obiektów z fabryką. SoulStone z komponentem obrażeń
nie miał tutaj jednoznacznego LuaDriver i został pominięty. Obiekty modeli
oraz blueprinty mogą mieć te same nazwy (np. Lab/fy_WorkbenchBlueprint);
czytnik wymaga komponentu zdrowia i zgodnego uchwytu właściwej fabryki,
nie opiera się wyłącznie na nazwie.

`output/m0-installed-structure-prefabs.json` zawiera fakty, hashe źródeł,
wersje czytników i lokalizatory. Nowych14 testów sprawdza tożsamość fabryki,
brakujące komponenty, granice i typy pól, niezmienność wejść oraz brak
nieuprawnionych twierdzeń o runtime. Całe dziesięć czytników:117 testów
PASS, źródła i hashe w `output/m0-structure-reader-tests.json`.

Indeksowanie wykryło istotną niejednoznaczność:37 prefabów ma35 różnych
uchwytów. Toolrack i SingleToolrack współdzielą fy_Toolrack; PylonGround
i PylonWard współdzielą fy_PylonWard, chociaż _maxHP wynosi odpowiednio
120 i60. Raport zachowuje oba warianty, nazwy i pathID; sam uchwyt nie
pozwala wybrać aktywnego wariantu w runtime. Nie wolno z tego indeksu
automatycznie przypisać HP fabryce bez rozstrzygnięcia sposobu tworzenia.
