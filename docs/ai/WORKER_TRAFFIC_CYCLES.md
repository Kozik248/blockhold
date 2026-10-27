# Zajęte cele i pętle ruchu

Pracownicy zachowują własne cele oraz zadania podczas lokalnego omijania.
Siatka uwzględnia komórkę bieżącą i już rozpoczęty odcinek każdego aktora.
Nowy krok nie wchodzi w zarezerwowaną komórkę. W zwykłym spotkaniu
naprzeciw siebie pierwszeństwo szukania obejścia rozstrzyga stabilne ID.

Wyjątki zapewniają postęp bez porzucania ładunków: aktor zajmujący końcowy
cel partnera może zwolnić ten cel; jeżeli strona z pierwszeństwem nie ma
obejścia przez otaczających cywilów, próbuje je znaleźć druga strona.
Normalny marsz za poruszającym się liderem zachowuje odstęp. Gdy lider
sam stoi i czeka na ruch, łańcuch może zawierać zamkniętą pętlę: dopuszczone
jest szukanie wyjścia z cyklu. Pozostaje istniejący interwał ponowień i A*,
bez callbacków lub await podczas tymczasowej modyfikacji grafu.

`worker_traffic_cycle_physics_test` ustawia cztery natywne kapsuły na
sąsiednich komórkach kwadratu. Każda dostaje indywidualny rozkaz do miejsca
zajmowanego przez następną. Pierwsza próba odtworzyła trwałą blokadę.
Po poprawce Save/Load zachowuje wszystkie cele, cykl otwiera się i każdy
aktor dociera na właściwe miejsce. Minimalny zaobserwowany odstęp wynosi
co najmniej 0,55 m. Rozkaz Stop nie jest nadpisywany; testy omijania
sprawdzają go osobno razem z parami, transportem i schodami.

To reguła lokalnej koordynacji jednostek. Nie gwarantuje rozwiązania
każdego ciasnego tunelu bez fizycznego miejsca na minięcie. Test nie dodaje
teleportowania ani przechodzenia kapsuł przez siebie. Rezerwacje ruchu
są przejściowe i nie są kopiowane do checkpointu.

[Odbiór CPU/GPU](../../output/m2-traffic-cycle-acceptance.json),
[wszystkie próby](../../output/m2-traffic-cycle-logs.zip).
