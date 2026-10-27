# Statyczne powiązania prefabów referencji

Aktualny czytnik tools/read_reference_template_links.py rozwiązuje162 klucze w trzech wybranych grupach:69 Accessories,10 BuildResources i83 Blocks. Sceny pochodzą z rzeczywistego BuildSettings.scenes: level5,9,15,16,17,21. Rozróżnia148 CloneTemplate i14 PeekTemplate; obie klasy dziedziczą po tym samym FactoryTemplate, lecz Peek nie jest dowodem klonowania przedmiotu.

Wymagane są zgodny rodzic Factory, bezpośrednie dziecko, para Factory/Name z niezależnego konstruktora AssetKey, niezależny nagłówek MonoBehaviour oraz zgodne pełne bajty. ID jest lokalne dla pliku source_level. Źródła hashowane przed i po odczycie.23 wyniki receptur mają statyczny łańcuch do prefabu; dodatkowym wynikiem względem127 powiązań jest Planks. Dla Fabric i Rope potwierdzono ten sam level9 i ID co we wcześniejszych deskryptorach; brak LuaDriver pozostaje null.

| Klucz Accessories | GameObject | LuaDriver |
| --- | ---: | --- |
| Crossbow |94|fy_ArbalistWeapon|
| Pouch |66|fy_ArbalistPouch|
| Kepi |92|fy_ArbalistHat|
| Bow |67|fy_BowProp|
| Quiver |88|fy_QuiverProp|
| Sword |1|fy_SwordProp|
| Poleaxe |18|fy_HalberdierWeapon|
| KettleHat |9|fy_HalberdierHelmet|

Dowody: output/m0-installed-template-links.json, output/reset27-reference-final-links-acceptance.json i odpowiadające evidence.zip. Indeks26 raportów sprawdza70 plików instalacji.514 testów CPU czytników PASS, w tym27 nowego czytnika. Starsze69/16 i127/22 pozostają osobnymi historycznymi archiwami.

To wyłącznie odczyt metadanych, bez uruchamiania gry lub DLL. Rozwiązanie wszystkich162 wybranych kluczy nie oznacza wszystkich fabryk gry. Wersja1.1.10a, rejestracja runtime, nadpisania, jednostki fizyczne, liczebności oraz parametry walki nadal niepotwierdzone. Nie zmieniono katalogów rozgrywki ani statystyk. M0 i cały plan pozostają otwarte.


M0 okno29: indeks obejmuje teraz27 raportów i70 aktualnie zgodnych plików instalacji. Nowy ścisły czytnik `tools/read_reference_character_level.py` potwierdza przypisanie1 do `_characterLevel` w konstruktorze Profession i bezpośredni odczyt tego samego pola przez getter. Nie ustala poziomu żywej postaci, wpływu setterów, zapisu lub konfiguracji trybu; efektywne HP nadal nieznane. [Pomiar i lokalizatory metod](../../output/m0-installed-character-level-reset29.json). Dziesięć nowych kontraktów parsera PASS; pełne559 testów Python PASS. Nie zmieniono statystyk ani katalogów rozgrywki.
