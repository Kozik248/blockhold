# Kolejność ruchu i bramki aktualizacji pocisku

Siedem metod tej samej biblioteki potwierdza przepływ danych. Kod/delegaty gry nie są wykonywane.

Inicjalizator czyta Physics.gravity.y do G, następnie G/2 do HalfG. Wartość liczbowa i późniejsze zmiany tych pól pozostają nieustalone; nie przyjęto domyślnego9.81 ani żadnego innego przyspieszenia.

ComputeNextPosition najpierw dodaje HalfG*delta do składowej Y prędkości przekazanej przez ref, potem przesuwa pozycję o tę prędkość*delta, a na końcu ponownie dodaje HalfG*delta do tej samej prędkości. Kolejność dwóch zapisów pozostaje jawna; uproszczenie algebraiczne nie jest obietnicą identycznego zaokrąglania float. ComputeNextVelocity zmienia kopię prędkości przez Y += G*delta i zwraca kopię.

Update ma bramkę porównania FiredPosition z zerem przez operator Unity, pobiera Time.deltaTime i dla skończonej dodatniej wartości obsługuje start oraz wywołuje kontrolę granic. Niestandardowy ruch dotyczy braku Rigidbody lub trybu isKinematic. Wynik true CheckCollisions omija Move; ta sama delta trafia do obu wywołań. Nie jest to pomiar częstotliwości klatek ani dowód działania rozwiązywania kolizji.

Move i GetVelocity rozdzielają aktywny komponent magic od ścieżki standardowej. Standard rekonstruuje prędkość z FiredVelocity i przesunięcia względem FiredPosition, delegując obliczenie czasu lotu. Dodatni skończony wynik trafia do ComputeNextVelocity; niedodatni zachowuje początkową prędkość. Wnętrza ComputeFlightDuration, magic movement, fizyki Rigidbody i trafienia pozostają niepotwierdzone. Nie zmieniono ruchu ani balansu prototypu.

[Raport siedmiu metod](../../output/m0-installed-projectile-motion.json), [314 testów czytników](../../output/m0-projectile-motion-tests.json), [indeks18 raportów](../../output/reference-evidence-index.md).
