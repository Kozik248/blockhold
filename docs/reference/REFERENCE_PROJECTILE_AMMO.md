# Referencja: mostek licznika amunicji

[Raport4 metod](../../output/m0-installed-projectile-ammo.json) wiąże opcjonalny callback settera ProjectileWeapon z CharacterState. Nie uruchomiono gry, CLR ani delegata. Wersja semantyczna, fizyczny ekwipunek i uzupełnianie pozostają niepotwierdzone.

Płaska nazwa anonimowej metody `.<>c__AnonStorey0::<>m__0` jest niejednoznaczna. Wybór wymaga jednocześnie sygnatury2001011298a0 i RVA655584, a instrukcja ldftn w zamkniętym, sprawdzonym setterze musi wskazywać dokładnie ten sam cel. Pominięcie lub zmiana kotwicy powoduje odrzucenie. Odczyt używa tego samego Assembly-CSharp-firstpass.dll o SHA2566f11399f7350ccbca05efca7f47ccb3f041b7dac36ae5b1bb2f1ab5b457a9f31.

ProjectileWeapon najpierw zapisuje własne AmmoCount=requested_value, a później może wywołać callback rodzica przez WithComponent. Sprawdzone ciało callbacku przekazuje przechwyconą wartość do CharacterState.set_AmmoCount. Ten setter kolejno wywołuje set_NetworkammoCount(requested_value), odczytuje bieżący updateId po tym wywołaniu, dodaje1 i przekazuje wynik do set_NetworkupdateId. Getter AmmoCount czyta pole CharacterState.ammoCount. Wnętrza obu setterów sieciowych pozostają nieprzeanalizowane; nie zakładamy dodatkowego clampu ani końcowego stanu po ich skutkach ubocznych.

Te cztery ciała potwierdzają przekazanie licznika do stanu postaci. Nie potwierdzają przenoszenia strzał, pojemności kołczana, zużycia jednego zasobu na dekrement, uzupełnienia ani semantyki9999999. Opcjonalny jednorundowy kandydat Blockhold ma jawne własne reguły fizycznej amunicji i nie traktuje tego raportu jako ich pomiaru w referencji.

Wspólny ekstraktor zachowuje dotychczasowe selektory sygnatur, dodaje ograniczony selektor signature+rva i zapisuje cel ldftn jako metadane. Dziewięć testów sprawdza jednoznaczność, błędne klucze/RVA/typy oraz brak mutacji. Piętnaście testów mostka odrzuca inną metodę o tej samej nazwie, złą sygnaturę, pole i kolejność operacji.

[Pełna regresja422 PASS](../../output/m0-projectile-ammo-tests.json),49 fingerprintów bez zmian. [Katalog260 nazwanych wpisów](../../output/reference-facts-reset9-ammo.json) obejmuje22 raporty i68 sprawdzonych plików instalacji, z runtime_measurement nadal unobserved/null. Domyślne parametry i zawartość gry nie zostały zmienione.
