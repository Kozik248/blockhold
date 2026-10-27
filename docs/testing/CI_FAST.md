# Skupiona regresja CPU i ręczny workflow CI

`tools/run_fast_ci.ps1` importuje projekt i uruchamia dziewiętnaście wybranych testów: katalog gospodarki i prefabów, komendy, rozkazy, fale, zwykłą sesję, zapis jednostek, postęp poradnika oraz rzeczywistą walkę rycerza przy zajętym punkcie obrony i jednoczesny kontakt trzech uzbrojonych jednostek w Jolt. Wymaga PowerShell7.2+ i zainstalowanego Godot `4.7.2.stable.steam.ed1daf0bf`, zgodnego z lokalną bazą walidacji. Ścieżkę podaj parametrem `-Godot` lub zmienną `GODOT_BIN`. Silnik nie jest pobierany ani dołączany do repozytorium.

```powershell
./tools/run_fast_ci.ps1 -Godot 'D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
```

Każde wywołanie tworzy nowy katalog `output/ci/<czas-i-losowy-id>` z `summary.json`, pełnym raportem, logiem importu i osobnymi profilami. Nie nadpisuje poprzednich przebiegów. Import oraz testy używają odseparowanych APPDATA/LOCALAPPDATA; środowisko procesu jest przywracane po zakończeniu. Niezgodna wersja kończy pracę przed startem testów. Błąd testu, brak raportu lub zmiana źródeł daje niezerowy kod wyjścia. Limit pojedynczego testu jest jawny (`-TimeoutSeconds`, domyślnie300s).

`.github/workflows/fast-cpu.yml` jest przygotowany do ręcznego `workflow_dispatch` na osobnym runnerze Windows/X64 z etykietą `blockhold`, PowerShell i `GODOT_BIN`. Pobiera wskazaną rewizję do katalogu `blockhold-ci`, używa uprawnień tylko do odczytu i nie zachowuje poświadczeń Git. Nie ma automatycznego triggera push ani pull_request i nie publikuje pakietów lub raportów. Oficjalny [checkout v7](https://github.com/actions/checkout/blob/main/README.md) opisuje aktualny interfejs akcji i wymagania runnera.

Workflow nie został wypchnięty ani uruchomiony w GitHub. Rejestracja runnera i pierwsze zdalne wykonanie pozostają osobnym etapem. Lokalny wynik dwunastu testów nie zastępuje pełnej regresji CPU/GPU, długich naturalnych partii ani testu na drugim komputerze.


Regresja obrony korzysta z dodatniego ID rzeczywistego miecza, normalnego przezbrojenia i kroków fizyki; sprawdza walkę przed dotarciem do zajętego punktu oraz późniejszy powrót do tego samego celu. Historyczny odbiór22 obejmował8 testów na570; rozszerzenie do9 ma osobny raport bieżącego kodu.


Okno24 rozszerza9→10 o fizyczną regresję trzech rzeczywistych kontaktów i zachowania ID mieczy po odczycie. Nieruchomy1000HP dummy jest jawnym fixture’em, bez zmiany parametrów wrogów głównej gry. Wynik bieżących10 jest zapisywany osobno; historycznych9 na579 nie przepisano.

Lokalny odbiór24.10:10/10 PASS na dokładnym588, bez zmiany źródeł. [Raport i archiwum logów](../../output/resume-2026-10-24-reset24-ci10-current588-acceptance.json). Workflow zdalny nadal nie był uruchamiany.

Okno25 dodaje dwa zestawy Hold: rzeczywiście opłacony miecz i fizyczną strzałę opcjonalnego łucznika. Trwałość zamiaru, brak pościgu i brak uzupełnienia amunicji po Load mają osobny lokalny raport CI12 na592; wynik nie zastępuje pełnej regresji.


Odbiór CI12 V2 na dokładnym592:12/12 PASS. Podsumowanie wrappera oblicza liczbę z faktycznie wybranych zestawów; poprzedni napis Nine zachowano w dowodzie. Raport: output/resume-2026-10-24-reset25-ci12-current592-v2-acceptance.json. Żadnego wykonania zdalnego.


Bieżący zestaw rozszerzono12→15 o kontrakty profilu Trening: rejestr/zgodność wersji, odczyt świata przez WorldSaveSerializer oraz normalny przepływ menu–zapis–restart. Wszystkie są headless/CPU. Nie ma w nim testów renderowania. Historyczne raporty CI12 dotyczą poprzedniego wyboru; odbiór nowego CI15 jest zapisywany osobno.


CI15 zakończone15/15 PASS, headless/CPU, bez zmian źródeł podczas przebiegu: output/reset26-ci15-current600-acceptance.json. Dotyczy dokładnego600 przed poprawką termiki. Pełna regresja wykryła osobny błąd procesu wypalania; zielone CI15 nie jest odbiorem całej gospodarki ani GPU.


Aktualny wybór18CPU dodaje cykl życia pieca, zmianę zajętego punktu odbioru i fizyczne wyposażenie halabardnika, aby zwykłe CI blokowało ponowne pominięcie tych kontraktów przy refaktoryzacji. Historyczny odbiór CI15 zachowuje własny zakres; wynik CI18 jest zapisywany osobno.


CI18 zakończono18/18 PASS na600 V3 po naprawie dostaw i rozszerzonych klas: output/reset26-ci18-current600-v3-acceptance.json. Aktualny wybór19CPU dodaje osobny kontrakt trwałego zaliczenia obrony po wojskowym Hold, z normalnym Save/Load i bez przyznawania celu za Stop lub odrzucony rozkaz cywila. Wynik CI19 ma osobny raport.


Bieżące CI19 zakończone19/19 PASS na601 V4, wyłącznie headless/CPU, bez zmian źródeł podczas przebiegu. Raport output/reset26-ci19-current601-v4-acceptance.json. Pełna296CPU, długie scenariusze i GPU mają odrębny zakres; całego planu nie zamknięto.


Okno27: szybki zestaw rozszerzono do20 CPU o escrow_exit_physics_test.gd, aby chronić zwrot zasobów przy wyjściu sceny po refaktoryzacji. Dotychczasowy CI19 PASS dotyczy snapshotu601 V4 sprzed tej poprawki; wyniku CI20 nie deklarować przed odczytem rzeczywistego raportu.


Zakończony CI20:20/20 PASS, output/reset27-ci20-current601-v1-acceptance.json. Następnie sam test menu rozszerzono bez zmiany produkcji: rzeczywisty menu Load/Restart32 kontrole PASS, output/reset27-menu-load-cpu-acceptance.json. Dodatkowo sześć dalszych łańcuchów produkcji CPU na601 v2 PASS (output/reset27-post-refactor-chains-cpu-acceptance.json). To odrębne zakresy, bez deklarowania jednego nowego pełnego wyniku296. Powtarzalne snapshoty z UID i ochrona przed błędnie wybranym GPU: CPU_SNAPSHOTS.md.
