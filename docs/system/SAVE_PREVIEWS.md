# Miniatury zapisanej rozgrywki

Ręczny przycisk Zapisz w pauzie renderuje świat przez osobną kamerę320×180 współdzielącą World3D i widok aktywnej kamery. Render nie zawiera interfejsu, menu ani niezwiązanej grafiki. Symulacja pozostaje zamrożona podczas przygotowania obrazu. Wybranie slotu i odczyt są wtedy blokowane; zmiana sceny lub epoki świata odrzuca przestarzały zapis i zachowuje poprzedni plik.

PNG do256KiB jest opcjonalnym polem istniejącego kontenera ZSTD+SHA256, zapisywanym tą samą transakcją tymczasowego pliku i kopii. Przed dekodowaniem sprawdzane są zakodowany limit, nagłówek i dokładny wymiar320×180. Format świata i wersja kontenera pozostają zgodne. Starszy zapis bez obrazu lub bezużyteczne opcjonalne pole nie uniemożliwiają odczytu poprawnego świata. Dotychczasowe synchroniczne API i autozapis mogą nadal zapisać plik bez miniatury; headless nie tworzy udawanego obrazu.

Panel szczegółów pokazuje prawdziwą zachowaną miniaturę także po usunięciu pierwotnej sceny. W małym oknie podgląd może być ukryty z informacją o większym oknie; nazwa i działania pozostają dostępne. Oglądanie i potwierdzanie nazwy nie zmienia bajtów checkpointu.

Native zakrywa cały główny viewport nieprzezroczystą różową nakładką, a osobny podgląd nadal pokazuje rzeczywistą geometrię świata. Sprawdzono zgodność danych świata z zamrożonym checkpointem, blokadę konkurujących działań, odrzucenie zmienionej epoki, rzeczywisty przycisk Save, trwałą pauzę, cztery skale oraz odczyt obrazu w menu po zwolnieniu świata. Oba rzeczywiste obrazy zostały obejrzane. To funkcja ręcznych zapisów, nie deklaracja miniatur dla wszystkich dawnych plików czy pomiar FPS.

Odbiór:13 profili kandydata i13 głównych PASS/537 źródeł, świeży eksport92. Nie ponawiano całej bieżącej macierzy ani2long. Pełne M3/M11 i cały plan pozostają otwarte.

[Odbiór](../../output/resume-2026-10-21-reset17-save-preview-acceptance.json).
