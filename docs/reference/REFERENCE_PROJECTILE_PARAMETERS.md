# Statyczne bramki zasięgu i staminy

Sprawdzono pięć metod zainstalowanej biblioteki. Czytnik nie uruchamia kodu ani delegatów gry. Właściwe przeciążenie Flatten wybrano po sygnaturze wywołania, zamiast zgadywać na podstawie nazwy.

| Bramka | Potwierdzony przepływ dla skończonych liczb |
| --- | --- |
| IsFarEnough | Pełna odległość 3D do kwadratu >= MinRange²; nie sprawdza maksimum. |
| Flatten(Vector3) | (x, y, z) przechodzi na (x, 0, z). |
| IsInRangeToShoot | MinRange <= odległość pozioma XZ <= MaxRange; obie granice włączone, bez LOS w tym ciele. |
| SpendStamina | Przy istniejącym odbiorniku raz przekazuje CurrentStamina - float(StaminaCost) do settera. |
| set_CurrentStamina | Żądanie > bieżąca wartość przekazuje min(żądanie, MaxStamina); żądanie < bieżąca przekazuje max(żądanie, 0). Równe skończone żądanie nic nie robi. |

Porównanie w setterze dotyczy żądania przed ograniczeniem. Gałęzie zwiększenia i zmniejszenia resetują odpowiednio istniejący timestamp leczenia lub utraty staminy. Wnętrza settera sieciowego nie interpretowano.

Nie ustalono kolejności wywołań obu bramek zasięgu ani liczby wydań staminy na udany strzał. Aktywacja klas, rzeczywiste trafienia, zużycie/uzupełnianie amunicji i kadencja runtime pozostają niepotwierdzone. Parametry domyślnej gry nie zostały zmienione.

[Raport pięciu metod](../../output/m0-installed-projectile-parameters.json), [260 testów czytników](../../output/m0-projectile-parameters-tests.json), [indeks](../../output/reference-evidence-index.md).
