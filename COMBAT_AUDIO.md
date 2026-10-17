# Dźwięk trafień i zmiany wyposażenia

Dwie osobne kategorie `UNIT_HIT` i `EQUIP_ARMOR` dołączają do stałej puli
32 głosów WorldSFX. To krótkie autorskie placeholdery mono PCM, o odmiennym
brzmieniu; można podmienić eksportowane pola na docelowe próbki. Nie są
nagraniami Castle Story ani ukończeniem oprawy dźwiękowej M8.

Poprawne dodatnie obrażenia pracownika/wroga emitują impact w tym samym
ticku co zmiana HP, z faktycznej pozycji trafionego. Wyposażenie brzmi
po poprawnym zużyciu oryginalnego przedmiotu w stojaku i po jego odłożeniu.
Rezerwacja, odmowa, ponowny powrót cywila i samo ustawienie pozy są ciche.
Load nie odtwarza dawnych dźwięków. Wspólne ustawienie audio, pauza,
limiter i pełna pula mogą pominąć emisję, ale nie obrażenia ani wyposażenie.
Nie ma nowej kolejki zaległych ciosów lub nowych odtwarzaczy per jednostka.

Akceptacja: `output/m8-combat-audio-acceptance.json`, 6 profili PASS,
0 FAIL. Nowy profil ma 15 kontroli, w tym 20 rzeczywistych obrażeń i
wspólny limit 8 emisji w oknie. Istniejące testy przestrzennego miksu,
limiterów i ustawień zachowano.
