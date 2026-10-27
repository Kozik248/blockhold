# Atak na cel w rozpoczętym kroku

Świeża partia625 jest weryfikowana osobno. Uchwycona próba621 wygrała trzy fale, ale miała192kontrole/1błąd: czterech opłaconych rycerzy jednocześnie odrzuciło wroga schodzącego między podporami. Graf był spójny; dopiero następne polecenie po0.516s przyjęło4/4. Rzeczywisty snapshot zachowano wraz ze wszystkimi siedmioma próbami rozkazu.

W poprzednim planowaniu każda pozycja podejścia musiała już teraz spełniać warunki fizycznego kontaktu z aktualną komórką i pozycją wroga. Podczas schodzenia ciało było blisko niższego końca kroku, podczas gdy komórka nadal wskazywała górny początek. Samo chwilowe niespełnienie kontaktu nie powinno usuwać poprawnej intencji przechwycenia.

Targeting uwzględnia teraz kontakt przy końcu już rozpoczętego legalnego kroku. Wymaga żywego poprawnego celu, rzeczywistego ruchu, nieukończonego segmentu, obu dostępnych podpór i legalnego przejścia między nimi. Nadal wymaga osiągalnego wolnego stanowiska, dopuszczalnej odległości i logicznej widoczności przyszłego kontaktu. Oba końce zajętego segmentu pozostają wyłączone z miejsc dla napastników.

Rzeczywiste zadawanie obrażeń nadal używa niezmienionych CombatRules i WorkerMeleeCombat z aktualnym położeniem ciała. Nie zmieniono HP, obrażeń, kadencji, leczenia, kosztów, frakcji ani formatu zapisu.

Dowody output/reset31-attack-transition-acceptance.json i archiwum:

- Dokładny snapshot odrzuconego rozkazu: RED11/1, accepted0/4; po zmianie22/0, accepted4/4 na identycznym runtime625. Normalny Save/Load zachowuje pierwotne cztery miecze i intencje. Zatrzymany w środku kroku wróg nie traci HP przez dwie sekundy gry; po wznowieniu rzeczywistego ruchu otrzymuje25obrażeń. Stop wyklucza późniejszy zaległy cios.
- Trwały test attack_descending_target_physics_test.gd: skończony miecz, zwykły Rearm/Move, rzeczywisty schodzący EnemyAI, Save/Load i rzeczywisty kontakt. RED29/1 przechodzi w42/0CPU oraz45/0GPU. Drugi przypadek zachowuje odrzucenie ruchomego celu na stale odciętej wyspie i poprzedni Stop.
- Łącznie15CPU i5GPU PASS: obrona, Hold, grupowe kontakty, nieukończony graf, wrogość, widoczność, geometria, zapis i obie opcjonalne klasy dystansowe. Siedem obrazów z raportów GPU obejrzano. Kopie obrazów zaobserwowane równocześnie przez CPU są jawnie wyłączone z dowodów wizualnych.

Główne625źródeł/574metadanych: output/reset31-current625-attack-transition-manifest.json. Pełny inwentarz439zestawów nie jest pełnym odbiorem. Windows625 i nowa pełna partia625 mają własne wyniki; poprzednia wygrana621 z jednym błędem pozostaje niezaliczonym kontraktem. To nie zamyka całego planu.
