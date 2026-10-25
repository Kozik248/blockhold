# Dostępność komponentu broni dystansowej

Odczytano pięć ściśle sprawdzonych metod tej samej zainstalowanej biblioteki
Assembly-CSharp-firstpass.dll; wynik z hashem źródła i RVA jest w
`output/m0-installed-projectile-rules.json`. Czytnik nie uruchamia kodu gry.

| Metoda | Potwierdzony warunek | RVA |
| --- | --- | --- |
| get_AmmoCountGetter | zwraca pole AmmoCount | 653876 |
| HasAmmo | AmmoCount > 0 | 654060 |
| HasEnoughStamina | dla skończonych liczb: CurrentStamina >= StaminaCost | 654032 |
| HasThrowableUnit | przenoszony GrabbedTarget nie jest null w porównaniu Unity | 654072 |
| IsAvailableFor | (HasAmmo OR HasThrowableUnit) AND HasEnoughStamina | 654108 |

AmmoCount0 w tym getterze nie jest dodatnią amunicją. Może jednak istnieć
alternatywa przenoszonego celu. Nie utożsamiono jej ze skutecznym rzutem:
TryThrowUnit oraz pełne sprawdzanie celów są osobnymi etapami. Metoda
IsAvailableFor nie sprawdza w swoim ciele odległości ani LOS; te warunki
mogą być narzucone wcześniej lub później. Nie uznano więc komponentów
prefabów przeciwników za aktywne ataki, a AmmoCount prefabów za stan po
inicjalizacji. Runtime, zużywanie i uzupełnianie amunicji pozostają otwarte.

Nowych 14 testów sprawdza różne źródła, porównania oraz skoki omijające
staminę/odwracające odmowę. Wszystkie dziewięć czytników: 103 testy PASS,
`output/m0-projectile-rules-tests.json`. Starszy raport 89 testów pozostaje
historycznym punktem przed współdzieleniem ekstraktora metadanych.
