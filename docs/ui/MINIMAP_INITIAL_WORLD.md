# Minimapka po zmianie świata

Po nowej grze lub wczytaniu minimapa usuwa poprzedni teren i odświeża rzeczywiste znaczniki jednostek/kryształu. Najpierw skanuje 81 kolumn kwadratu9×9 wraz z kolumną kryształu, a potem kończy cały teren rzędami. Nie czeka z pokazaniem startu, aż skan dotrze do jego współrzędnych. Podczas uzupełniania tła tytuł Mapa… sygnalizuje nieukończony odczyt.

Dotychczasowy limit64 kolumn i budżet1ms na porcję pozostają zachowane. Mała lista startowa ma stały rozmiar, a aktualizacje geometrii nadal przechodzą przez istniejącą kolejkę. To własna kolejność prezentacji Blockhold, nie parametr zmierzony w referencji. Nie zmienia danych terenu, kamery, zadań ani ID jednostek.

[Odbiór728v2](../../output/reset44-minimap-initial-acceptance-v2.json):5CPU3GPU,6 bezpośrednio obejrzanych rzeczywistych obrazów. Niezmieniony scenariusz przed poprawką:9 kontroli i3 błędy starego terenu, starych znaczników i opóźnionej kolumny startu. Po poprawce CPU9/0,GPU10/0. Pełny skan, odległy rzeczywisty materiał, edycje, klikanie, Save/Load, brak zmian symulacji i kadrowanie własnej mapy przy75/100/125/150% sprawdzone. Obrazy własnego startu pokazują okolicę i znaczniki już przy wciąż trwającym skanie.

W pierwszym inwentarzu odbioru omyłkowo powtórzono stare nazwy testów i użyto ścieżki726. Oryginał zachowano,726 odtworzono byte-for-byte ze sprawdzonego archiwum, a poprawny728 ma515 unikalnych scenariuszy:356CPU154GPU5długich. [Naprawa metadanych](../../output/reset44-minimap-initial-inventory-repair.json). Wersjav2 ma osobny ZIP o sprawdzonych CRC i SHA każdego wpisu. Źródła728 i rzeczywiste wyniki testów nie zostały zmienione przez tę naprawę. Inwentarz515 nie jest wynikiem515PASS; cały plan pozostaje otwarty.
