# Referencja: dane prefabów postaci

W przykładach PowerShell zmienna `CASTLE_STORY_DIR` wskazuje lokalny katalog instalacji gry referencyjnej.

Odczytano pięć właściwych prefabów na podstawie nazw, komponentów i zgodnego uchwytu fabryki Lua. Raport zawiera wybrane liczby, hashe źródeł i lokalizatory obiektów, bez kopii modeli, tekstur, dźwięków lub metod. Są to wartości zapisane w prefabach, nie obserwacja bieżącej postaci w grze.

| Prefab | _maxHP | _maxStamina | Regen/s | Opóźnienie regen | AttackCooldown (oryginalne jednostki) | NoRun |
|---|---:|---:|---:|---:|---:|---|
| Bricktron | 350.0 | 100.0 | 4.0 | 12.0 | 75 | False |
| Biftron | 2400.0 | 600.0 | 2.0 | 30.0 | 200 | True |
| Minitron | 250.0 | 600.0 | 2.0 | 30.0 | 75 | False |
| Corruptron | 500.0 | 300.0 | 2.0 | 30.0 | 75 | False |
| Magitron | 2400.0 | 600.0 | 0.0 | 10.0 | 75 | True |

Każdy z tych prefabów zapisuje także _hp=3. Nie uznano tego za startowe 3 HP: inicjalizacja, poziom i wyposażenie mogą zmieniać wartości. effective_runtime_max_hp i attack_cooldown_seconds pozostają null. Pola locomotion przechowują WalkSpeedMperS=4 oraz RunSpeedMperS=6; flagi NoRun i reguły profesji trzeba uwzględnić przed oceną rzeczywistego ruchu. Nie przeniesiono tych liczb bezpośrednio do jednostek świata Godota.

Schematy komponentów odtworzono z metadanych DLL, bez uruchamiania kodu gry. Generator używa backendu odczytu metadanych [Mono.Cecil](https://github.com/UnityPy-Org/TypeTreeGeneratorAPI/blob/main/TypeTreeGeneratorAPI/TypeTreeGenerator/MonoCecilResolver.cs), a integrację dokumentuje [UnityPy](https://github.com/K0lb3/UnityPy/blob/master/UnityPy/helpers/TypeTreeGenerator.py).

Wykryto niezgodność wyrównania bajtu m_Enabled w generowanym nagłówku Unity 5.6. Odczyt używa jawnej flagi wyrównania i ścieżki Python, a następnie wymaga zgodności czterech pól nagłówka z niezależnym standardowym odczytem Unity oraz odczytania dokładnie wszystkich bajtów komponentu. Niezaakceptowane próby nie wytworzyły danych referencyjnych. Czytnik sprawdza także kompletność pięciu prefabów, uchwyty fabryk i typy liczb.

Sprawdzono rzeczywisty odczyt instalacji. Wszystkie czytniki referencji mają obecnie 42 testy PASS, w tym siedem nowych kontroli statystyk i nagłówków. Runtime klas, wyposażenia i poziomów pozostaje otwarty w M0/M5.

    python -m pip install --target .godot/reference-tools -r tools/reference_unity_requirements.txt
    python tools/read_reference_characters.py --installation "$env:CASTLE_STORY_DIR" --output output/m0-installed-character-prefabs.json

[Dane, hashe i lokalizatory](../../output/m0-installed-character-prefabs.json), [testy parserów](../../output/m0-reference-character-tests.json).

Uzupełnienie: [REFERENCE_SEMANTIC_STATISTICS.md](REFERENCE_SEMANTIC_STATISTICS.md) odczytuje 23 opisy semantyczne, rzeczywiste pola obrażeń sprzętu oraz ścieżkę Protection do bonusu HP. Efektywne parametry runtime nadal wymagają weryfikacji.

M0: dodatkowo zweryfikowano warunkową inicjalizację HP z maksimum przy
pustym timestampie obrażeń i korektę bieżącego HP/staminy przy zmianie
maksimum: clamp(current+new_max-old_max,1,new_max). Nie przypisano runtime
zdrowia na podstawie prefabowego HP3. Końcowy komplet czytników: 73 testy
PASS. [Opis](REFERENCE_SEMANTIC_STATISTICS.md),
[testy i hashe](../../output/m0-health-initialization-tests.json).
