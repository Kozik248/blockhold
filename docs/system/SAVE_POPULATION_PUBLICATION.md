# Ludność po wczytaniu w pauzie

Po zakończeniu zwykłego wczytywania etykieta zapasów i ludności oraz jej tooltip i szczegóły od razu odpowiadają odtworzonemu światu. Gracz nie musi wznawiać gry ani czekać na kolejny cykl odświeżania.

Na obrazie naturalnego scenariusza724 widoczny był płatny niebieski rycerz, lecz etykieta nadal pokazywała4 cywilów i0 wojska. Odtworzone role, tożsamość miecza i zapis były poprawne. Końcowe `_show_task_counts` odkładało publikację, jeżeli Load kończył się w klatce fizyki; w pauzie przyszły cykl świata nie musiał nastąpić.726 używa jednego `_refresh_task_counts` dopiero po całej transakcji, po zdjęciu `_resetting_environment` i po `world_reset`. Tłumienie pośrednich aktualizacji podczas przywracania pozostaje zachowane.

[Odbiór726](../../output/reset44-load-population-acceptance.json):8CPU3GPU,6 bezpośrednio obejrzanych obrazów z kontrolą SHA/CRC i dekompresji PNG. Identyczny test przed zmianą:12 kontroli i2 błędy widocznej etykiety oraz dostępnych szczegółów. Po zmianie CPU12/0 iGPU13/0; callback działa w rzeczywistej klatce fizyki podczas pauzy. Sprawdzono faktycznego odtworzonego rycerza, dokładny płatny miecz i brak zmiany danych przekazanych do Load. Dodatkowe scenariusze obejmują zapisy, odzyskiwanie, podglądy, UI, wyposażenie, przygotowanie Invasion oraz skalowanie widoku własnej mapy.

To kontrolowany test publikacji zakończonej transakcji, nie dowód naturalnej produkcji. Ta ostatnia ma osobny odbiór724 CPU128/0 GPU125/0. Pełna macierz724511 jest niezależnie zweryfikowana; pełna726513 i Windows726 mają osobne raporty. Brak odbioru całego planu i czystego drugiego komputera.
