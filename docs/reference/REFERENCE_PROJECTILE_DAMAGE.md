# Referencja: szablony i obrażenia pocisku przed odbiorcą

[Raport8 metod](../../output/m0-installed-projectile-damage.json) pochodzi ze statycznie sprawdzonego Assembly-CSharp-firstpass.dll. Czytnik nie wykonuje konstruktora statycznego, ataku ani delegatów. Skanowane są instrukcje, wszystkie skoki i sygnatury wywołań. Zmiana wzoru lub stałej powoduje odmowę dopasowania.

Konstruktor statyczny ustawia dziewięć początkowych szablonów:

| Pole | Bazowe damage | type ID | ForceFactor | Reaction | Lift |
| --- | ---: | ---: | ---: | --- | ---: |
| ThrownRock |20|1|1|4 przy StoneKnockback, inaczej1|0.25|
| Arrow |20|1|4|1|0|
| Bolt |45|1|4|1|0|
| WarlockBlast |60|4|4|1|0|
| ArtificerShot |30|4|4|1|0|
| MagicProjectile |12|4|4|6|0|
| ThrownUnit |80|2|0.800000011920929|4|0.25|
| AlchemistBomb |20|2|3|1|0.25|
| DefaultMelee |5|0|1|1|1|

To inicjalne pola szablonów. Późniejsze zapisy do nich i wartość StoneKnockback runtime nie zostały przeskanowane. Wartość ForceFactor rzuconej jednostki zachowuje dokładną reprezentację float32. Te liczby nie są bezpośrednim pomiarem HP traconego przez cel ani zmianą balansu Blockhold.

ProjectileAttack.Set zapisuje projectile, origin i attack, po czym zwraca self, bez alokacji w swoim ciele. Getter DamageValue czyta attack.damage; nie odczytuje Weapon.Power. Getter Force mnoży GetImpactVector przez ForceFactor, a getter Attacker zwraca origin.

Apply działa wyłącznie przy aktywnym NetworkServer i niepustej referencji odbiorcy. Wywołanie ReceiveAttack dostaje float(FloorToInt((template.damage * receiver.ProjectileMultiplier) * CombatRules.ArrowDamageMultiplier)). Zachowana jest kolejność obu mnożeń, zaokrąglenie w dół i konwersja z powrotem na float. Dalej przekazywane są type, Reaction, pozycja pocisku, Force, Lift i Attacker. Zwrócona wartość ReceiveAttack jest odrzucana. Odrębna ścieżka powiadamia projekt RaidProject po wywołaniu odbiorcy.

Getter globalnego mnożnika czyta backing field CombatRules, a getter mnożnika celu pole DamageReceiver._projectileMultiplier. Bieżące wartości obu pozostają null. Nie zakładamy, że wynoszą1, że Arrow20 odejmuje20HP ani że Power120 jest obrażeniem. Wnętrze ReceiveAttack, odporności/zdrowie danej instancji, późniejsze modyfikacje szablonów i skuteczny strzał wymagają dalszego powiązania lub pomiaru.

[398 testów PASS](../../output/m0-projectile-damage-tests.json) obejmuje wszystkie czytniki i generatory na46 niezmienionych źródłach Python. Nowy moduł dodaje23 testy, m.in. wartości dziewięciu szablonów, dokładny float32, bramki serwera, FloorToInt, sygnatury, kierunek skoków i brak mutowania wejścia. [256 nazwanych wpisów](../../output/reference-facts-reset9-damage.json) łączy21 raportów z68 sprawdzonymi plikami instalacji. Wersja semantyczna gry i runtime nadal nie są potwierdzone; domyślne katalogi/profil obrażeń prototypu pozostają wcześniejsze.
