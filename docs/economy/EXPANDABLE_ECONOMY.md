# Rozszerzalne surowce i receptury

Katalog gospodarki zachowuje pięć historycznych zasobów, ID i aliasy
ziemi/złota, grupy 0–4 oraz obie dotychczasowe receptury. Może zawierać do
32 definicji surowców. Nowe definicje mają własny klucz, niepowtarzalne ID
16–239 i kolejne grupy od 5. Kolejność wpisów pliku nie zmienia tych grup.
Odrzucony reload zachowuje cały poprzedni katalog.

Format katalogu i nagłówek zapisu pozostają w wersji 1. Stare zapisy rdzenia
są zgodne. Nowy zapis wymaga dostępności użytych definicji: nieznany materiał
lub niezgodny klucz jest odrzucany przed zmianą świata. ID rozszerzeń nie
stają się automatycznie ID terenu. Prefab nie może zajmować ID materiału.

BlockDefinition udostępnia nazwane pola:

- `build_resource_cost`: klucz surowca → liczba; niepuste zastępuje dawny koszt.
- `craft_resource_inputs`: klucz surowca → liczba; niepuste zastępuje dawne wejścia.
- `craft_output_key`: klucz produktu; zastępuje dawny indeks wyjścia.

Receptury wymagają rzeczywistych, znanych materiałów, całkowitych ilości i
ukończonego stanowiska. Zasób ma własny kształt kolizji; zwykły fallback
wizualny odpowiada jego rozmiarowi. Zmiana katalogu unieważnia cache
tworzonych meshy, materiałów i kształtów. Pula gruzu, niesiony materiał,
fizyczny stos, zwrot składników i zapis korzystają z tej samej definicji.

Filtry magazynu pokazują nowe klucze. Flagi zbierania używają nowych grup,
a ich maski przechodzą przez normalne polecenia i Save/Load. Dodatkowe
checkboxy mieszczą się w zawijanym rzędzie; układ pięciu starych pozostaje
dotychczasowy.

Próba wykorzystuje wyłącznie syntetyczne `test_fiber` / `test_rope` i stację
z `scenes/fixtures/test_loom.tscn`, poza katalogiem budowy gracza. Jeden
pracownik przenosi trzy nowe materiały i jedną deskę, wykonuje trzecią
recepturę, przywraca checkpoint pracy i magazynuje dwa różne produkty.
Sprawdzono zużycie oryginalnych ID, pusty ładunek, błędny klucz zapisu,
drop bez budżetu aktywacji oraz filtry zbierania i magazynu na GPU.

Nie zmieniono WorkerAI ani nie dodano mu gałęzi dla tego produktu.
Nie są to parametry kosztu, czasu ani kształtu liny/loom w Castle Story.
Rzeczywiste łańcuchy materiałowe i most linowy nadal wymagają dalszej pracy.

[Wyniki](../../output/m3-resource-extension-acceptance.json)

Automatyczne zależności korzystają teraz także z magazynowanych materiałów
rozszerzeń. Zapasy dawnych aliasów są liczone według rzeczywistych ID,
bez podwójnego kredytu. Diagnozy pojemności i brakujących producentów
pochodzą z pełnego katalogu. Zwykły projekt może automatycznie uruchomić
recepturę z nowymi wejściami, bez ręcznego zlecenia produkcji.

Native cykl z oryginalnymi czterema składnikami, escrow, dwoma produktami
w puli, kolejnym checkpointem, budową i pojedynczą nadwyżką ma 24 asercje CPU
/ 25 GPU PASS. [Integracja 10 profili](../../output/m3-material-balance-integrated.json)
potwierdza source_changed=false. Nowy [widok materiałów](MATERIAL_BALANCE.md)
pokazuje koszty, fizyczne zasoby i odrębne zamówione wyniki.
