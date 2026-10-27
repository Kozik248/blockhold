# Płaski profil przejścia prefabu

BlockDefinition udostępnia `walk_surface_height`: wysokość płaskiego pomostu
w jego zarezerwowanej warstwie, od 0.05 do 1 metra. Domyślna wartość 1
zachowuje dotychczasowe kostki. Magazyn zachowuje historyczny profil 0.15 m,
a schody kierunkowy profil dwóch stopni.

Niższy pomost wymaga pojedynczej warstwy obrysu, `nav_obstacle=false`,
`greedy_cube=false` oraz kolidera obejmującego cały obrys od podstawy do
deklarowanej wysokości. Pozostałe kolidery muszą pozostawiać wolny cały
korytarz kapsuły, włącznie z przestrzenią pomiędzy kotwicami siatki. Słupek
na granicy dwóch pól jest odrzucany. Poręcz poza korytarzem jest dozwolona.
Walidacja nie zmienia obrysu ani kosztu autora.

Wysokość działa przy pełnym, lokalnym oraz porcjowanym budowaniu grafu,
w zwykłej nawigacji i oblężniczej. Istniejący motor Jolt wykonuje ruch
do rzeczywistej powierzchni kolizji. Save/Load odtwarza ten sam prefab
i pierwotny rozkaz po stabilnym ID, bez dodatkowego stanu rezerwacji.

Testowy prefab 3×1×1 z podłogą 15 cm przechodzi cztery obroty, marsz w obie
strony, zapis w trakcie ruchu, blokadę stropem i naprawę grafu. Fizyczny
test wyłącza podłogę demonstratora i sprawdza wysokość stóp na pomoście.
Końcowa próba: 76 asercji CPU / 77 GPU PASS. Sprawdzono również dotychczasowe
schody, magazyny, bramę, prefabowe kolizje, oblężenia i generację świata.

To fundament dalszej implementacji mostu linowego. Nie dodaje gotowego
mostu do katalogu gracza ani nie potwierdza jego długości, kosztu lub HP
w Castle Story. Reguła podparcia obu końców jest rozwijana w
[wymaganych stykach](REQUIRED_SUPPORTS.md); materiały, narzędzie planowania
i pełny stan mostu pozostają do wdrożenia.

[Raport](../../output/m4-flat-profile-acceptance.json) · [Obraz](../../output/flat-deck.png)
