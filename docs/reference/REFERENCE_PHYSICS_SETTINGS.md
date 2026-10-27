# Zapisana domyślna grawitacja projektu referencji

Z pliku globalgamemanagers odczytano dokładnie jeden PhysicsManager, classID55, pathID10, z pełnym sprawdzeniem odczytu typetree oraz SHA-256 przed/po. Eksport obejmuje wyłącznie wektor i lokalizator; nie kopiuje zasobów ani nie wykonuje kodu/delegatów gry.

Wektor m_Gravity ma x=0, y=-9.8100004196167, z=0. Zachowano dokładną wartość float32 zamiast zaokrąglania do wygodnego9.81. Jest to zapisany domyślny parametr projektu. Nie potwierdza wartości Physics.gravity w działającej partii ani chwili inicjalizacji ProjectilePhysics: kod startowy/tryb może ją wcześniej nadpisać. Pole runtime_gravity pozostaje null; grawitacja i balans Blockhold nie zostały zmienione.

[Raport](../../output/m0-installed-physics-settings.json), [348 testów czytników i generatorów](../../output/m0-physics-settings-tests.json), [indeks19 raportów /68 plików](../../output/reference-evidence-index.md), [236 nazwanych wpisów statycznych](../../output/reference-facts-reset8.md).
