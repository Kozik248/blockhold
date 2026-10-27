# Gałęzie zegara LuaTimer referencji

Czytnik `tools/read_reference_lua_timer.py` sprawdza cztery kompletne przepływy Brix.Lua.LuaTimer: Start, Check, clr_ElapsedSeconds i clr_RemainingSeconds. To typ z metodami używanymi przez interfejs Lua; nie utożsamiono go z osobnymi .Timer, Brix.Utils.Timer ani Brix.Lua.BrixTimer. Kod gry nie jest wykonywany.

| Przepływ | Sprawdzona semantyka lokalnej metody |
| --- | --- |
| Start | Przy dodatkowym argumencie1 nadpisuje delay; zapisuje wybrany zegar jako startTime, ustawia initialized i żąda running=true |
| clr_ElapsedSeconds | Podczas running zwraca selected_clock-startTime; poza running odczytuje zapisane elapsedTime |
| clr_RemainingSeconds | max(0, delay-clr_ElapsedSeconds(timer)) |
| Check | Bez initialized zwraca false; dla skończonych wartości sprawdza selected_clock >= startTime+delay |

Dla useUnscaledTime=true odczytywany jest UnityEngine.Time.unscaledTime, dla false Time.time. Nie ustalono tutaj wartości flagi w aktualnej rozgrywce, domyślnego drugiego argumentu Timer.New ani kolejności wywołań konkretnego trybu. Pola actual_mode_clock i runtime_observed zachowują odpowiednio null i false.

Check nie odczytuje running ani nie resetuje zegara. To nie dowód, że zatrzymany lub zapauzowany tryb nadal generuje najazdy: kod wywołujący może sprawdzać running. Rejestracja Lua, odczyt zapisu i cała pętla fal wymagają osobnych kontroli. Konstruktor i przejścia Stop/running są opisane niżej. Nie zmieniono zegarów i fal Blockhold.

Sprawdzane są wszystkie symbole, sygnatury wywołań, porządek instrukcji, cele skoków i dokładne typy operandów. Wspólny walidator odrzuca bool zamiast indeksu Int32 oraz int/bool zamiast zdekodowanego Float32, nawet gdy Python uznałby wartości za równe. Ponowny odczyt rzeczywistej DLL po wzmocnieniu kontroli dał identyczne fakty dla LuaTimer i sześciu getterów pracy.

[Raport](../../output/m0-installed-lua-timer-reset31-strict.json), [631testów Python](../../output/reset31-python-strict-timer-result.json), [indeks dowodów](../../output/reference-evidence-index.json). DLL SHA-256 pozostaje `6f11399f7350ccbca05efca7f47ccb3f041b7dac36ae5b1bb2f1ab5b457a9f31`; zgodność docelowej wersji i faktyczne wyniki runtime pozostają osobnymi dowodami. M0 otwarte.


## Jawne argumenty konstruktora —26.10.2026

Osobny `read_reference_lua_timer_construction.py` sprawdza dwa kompletne przepływy: przeciążenie `.ctor(Float32, Boolean)` i `New`. Jawny argument konstruktora1 trafia do `_delay`, argument2 bez negacji do `_useUnscaledTime`, a `_startTime` otrzymuje0.0. New pobiera AsFloat(0, "Timer.New") i AsBool(1, "Timer.New"), przekazuje oba wyniki do dokładnie tego przeciążenia i zwraca obiekt przez CreateWithDescriptor oraz LuaTimer.desc. Sygnatury obu konstruktorów String oraz konstruktora LuaTimer są sprawdzane, nie tylko ich nazwy.

To dowód przekazania jawnych argumentów. Semantyka brakującego argumentu w MoonSharp, globalna rejestracja Timer i zegar aktualnego trybu pozostają nieustalone. Prywatne sondy MoonSharp są diagnostyką; nie są odbiorem parametrów gry. Czytnik nie wykonuje DLL ani Lua i nie zmienia fal Blockhold.

[Raport konstrukcji](../../output/m0-installed-lua-timer-construction.json), [odbiór narzędzi](../../output/reset32-python-construction-result.json). Nowy indeks32raportów wciąż odwołuje się do70 unikalnych źródeł, ponieważ konstrukcja pochodzi z tej samej DLL. Potwierdzenie docelowej wersji i runtime pozostaje otwarte.


## Stop i wznowienie zachowują zapamiętany czas

`read_reference_lua_timer_running.py` sprawdza trzy dalsze kompletne przepływy: Stop, get_running i set_running. Stop pobiera timer przez AsUserData<LuaTimer>, żąda running=false i zwraca DynValue.Void. Getter wybiera DynValue.True/False według zapisanego `_running`.

| Poprzednie running | Żądane running | Skutek set_running |
| --- | --- | --- |
| true | false | Zapisuje clr_ElapsedSeconds(timer) w `_elapsedTime`, zanim wyczyści `_running` |
| false | true | Ustawia `_startTime = selected_clock - _elapsedTime`, następnie `_running=true` |
| true | true | Zapisuje flagę; nie zmienia zegara ani zapamiętanego elapsed |
| false | false | Zapisuje flagę; nie zmienia zegara ani zapamiętanego elapsed |

Setter nie zeruje `_elapsedTime` ani nie ustawia `_initialized`. Połączenie z osobno sprawdzonym Start jest istotne: Start zapisuje swój odczyt zegara, a następnie wywołuje setter. Przy przejściu ze stopped setter może zastąpić ten zapis przez selected_clock-stored_elapsed. Start nie jest więc dowodem bezwarunkowego wyzerowania timera. Gdy timer już działa, setter nie zastępuje czasu startu zapisanego przez Start. To wniosek z połączenia zweryfikowanych metod, bez pomiaru aktualnej rozgrywki.

Sprawdzane są także konkretne argumenty generyczne mostów Lua: nie tylko sygnatura ogólnego AsUserData/CreateWithDescriptor, lecz zapis MethodSpec i jego rozwiązanie do nazwy Brix.Lua.LuaTimer. Błędny typ o tej samej definicji generycznej jest odrzucany. Ponowny odczyt rzeczywistej DLL zaliczył4 przepływy zegara,2 konstrukcji i3 running; wcześniejsze fakty pozostały zgodne.

[Raport running](../../output/m0-installed-lua-timer-running.json), [656testów Python i odbiór](../../output/reset33-python-lua-timer-running-result.json). Indeks33raportów/70źródeł pozostaje statyczny. Domyślny brakujący argument, wybrany zegar aktywnego trybu, jego wywołania i pauza nadal są niezmierzone. Blockhold nie otrzymał nowych czasów fal ani parametrów na podstawie tych wniosków.


## Set, Reset i nazwane metody serializacji

Nowy czytnik sprawdza siedem kompletnych przepływów. Set pobiera AsFloat argument1, zapisuje `_delay` i `_startTime=0.0`. Reset zapisuje wybrany zegar Unity do `_startTime`. Żadna z tych metod nie zapisuje running, initialized ani zapamiętanego elapsed; nazwa Reset nie dowodzi wznowienia zatrzymanego timera. Getter delay rozszerza pole do Float64 i opakowuje jako DynValue.Number. Setter useUnscaledTime zmienia tylko flagę, bez przeliczenia czasu startu.

OnSerializing zapisuje obliczony elapsed wyłącznie gdy running=true. OnDeserialized ustawia startTime=selected_clock-stored_elapsed, bez sprawdzania running i bez zapisu initialized. Zweryfikowano tu ciała metod o tych nazwach, a nie rejestrację atrybutów czy faktyczne wywołanie przez serializer. Wybrany zegar aktywnego trybu, kolejność wywołań, pauza i brakujące argumenty pozostają nieustalone.

[Raport](../../output/m0-installed-lua-timer-mutators.json), [668testów Python i odbiór](../../output/reset33-python-lua-timer-mutators-result.json). Indeks34raportów/70źródeł zachowuje runtime_observed=false. Nie zmieniono zegarów Blockhold.

Dalszy odbiór sprawdził także dokładne atrybuty System.Runtime.Serialization.OnSerializingAttribute i OnDeserializedAttribute, przypięte do właściwych MethodDef o oczekiwanej sygnaturze i pustym blobie argumentów01000000. Metody są zarejestrowane statycznie; rzeczywiste wywołanie przez serializer i runtime nadal niepotwierdzone. [672testy Python i odbiór atrybutów](../../output/reset33-python-lua-timer-attributes-result.json). Poprzedni odbiór668 pozostaje historycznym zakresem samych ciał metod.
