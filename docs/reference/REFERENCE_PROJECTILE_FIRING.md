# Rozdzielanie rzutów i lokalne rozliczenie amunicji

Cztery sprawdzone metody instalacji wiążą kolejność prób z jawną zmianą lokalnego licznika. Odczyt nie wykonuje metod ani delegatów gry. Ograniczony dekoder literałów CIL traktuje napisy diagnostyczne jako dane.

Fire próbuje kolejno TryThrowUnit, TryThrowThing i TryThrowBullet. Pierwszy wynik true kończy rozdzielanie i zwraca przypisany wynik; po trzech false następuje diagnostyka i null. Nie oznacza to, że każda próba albo zwrócony wynik jest poprawnym trafieniem.

W TryThrowBullet wynik true predykatu IsNullOrInvalid kończy metodę false przed fabryką. Na ścieżce dochodzącej do końcowego true występują wywołania FireAt, NetworkServer.Spawn, zapis wyniku GetAttack, jedno SpendStamina i ustawienie AmmoCountGetter - 1. Getter czyta AmmoCount, a setter przed opcjonalnym callbackiem rodzica zapisuje żądanie bez ograniczenia we własnym polu. Wnętrza callbacku i settera sieciowego nie zostały zinterpretowane.

Nie ma osobnego testu dodatniej amunicji ani wyjątku dla wartości sentinel w samym odejmowaniu TryThrowBullet. Nie dowodzi to dostępności broni u wywołującego, ostatecznego stanu po callbackach, aktywacji klasy, liczby strzałów runtime, uzupełniania ani kadencji. Ataki przez rzut jednostką/przedmiotem są innymi ścieżkami. Nie zmieniono domyślnego balansu prototypu.

[Raport metod](../../output/m0-installed-projectile-firing.json), [290 testów czytników](../../output/m0-projectile-firing-tests.json), [indeks17 raportów](../../output/reference-evidence-index.md).
