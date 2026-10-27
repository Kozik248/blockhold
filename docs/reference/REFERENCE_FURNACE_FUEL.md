# Statyczne zużycie paliwa pieca

Sześć zamkniętych metod lokalnej instalacji sprawdzono bez uruchamiania kodu gry. Recipe.HeatFrom wybiera adjective orangeCrystal i wywołuje ConsumeFrom; tylko po true odejmuje jedną jednostkę pozostałego heat. ConsumeFrom wybiera jeden obiekt przez Recepteur.FirstObjectOf i przekazuje go do ReleaseAndTryUnspawn; brak obiektu daje false. NeedsHeat oznacza heat > 0. Jeden wybrany obiekt nie jest jeszcze zmierzoną liczbą fizycznych sztuk ani dowodem tożsamości jednostki magazynowej.

Osobna metoda korzysta z GeneralRules.get_BrimstoneBurnTimeMs i przekazuje wynik do CraftingInstructions.Process. Ten sam argument trafia do stanowiska i warunku oczekiwania Milliseconds. Furnace.OnProcess przekazuje efektom całkowitoliczbowe argument/1000; samo ciało efektu nie przetwarza paliwa ani pracy.

Nie ustalono liczbowego czasu wypalania ani bieżących nadpisań reguł. Nie zweryfikowano w tym czytniku budowy delegatów całej pętli CookRecipeNode ani jej aktywacji runtime. Lokalne fakty nie oznaczają działającego pieca Blockhold. Istniejące heat2 dla żelaza i heat5 dla szkła pozostają statycznymi jednostkami; nie zamieniono ich w sekundy.

Czytnik odrzuca zmienione opcodes, skoki, pola, paliwo i sygnatury. 22 nowe testy oraz cały komplet487 testów czytników/generatorów PASS przy56 niezmienionych fingerprintach. Indeks25 raportów/68 plików i434 wpisy dziedzinowe. Dane są przygotowaniem do prawdziwego pieca M3; pełny plan i pomiary runtime pozostają otwarte.

[Raport sześciu metod](../../output/m0-installed-furnace-fuel.json), [testy](../../output/m0-furnace-fuel-tests.json), [nazwane fakty](../../output/reference-facts-reset12-furnace-fuel.json), [archiwum](../../output/reset12-furnace-fuel-evidence.zip).
