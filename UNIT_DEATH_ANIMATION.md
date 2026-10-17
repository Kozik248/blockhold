# Kosmetyczna animacja śmierci

Logiczna śmierć pozostaje natychmiastowa: jednostka przestaje być żywa,
oddaje zadanie i oryginalne wyposażenie, znika z liczenia sił oraz emituje
te same sygnały wyniku/łupu. Osobny lekki model przechyla się i kurczy
przez 0.68 s; jest to autorski efekt, nie parametr referencji.

`unit_death_visual.gd` kopiuje wyłącznie widoczne meshe tułowia, broni,
tarczy oraz rotacje sześciu kości. Współdzieli geometrię, ma własny
Skeleton3D i nie przechowuje odwołania do źródłowego aktora. Nie posiada
kolizji, AI, członkostwa grupy jednostek ani trwałego ID. Uwolnienie wroga
może więc nastąpić od razu. Kosmetyczna kopia nie jest zasobem do zebrania.

Świat sprawdza tożsamość właściciela i przynależność w hierarchii,
health=0, ustawienie visual_feedback_enabled, wspólny budżet emisji na
tick oraz globalną granicę aktywnych efektów. Brak budżetu pomija wyłącznie
animację. Reset/Load usuwa efekty starego świata; pauza zatrzymuje tween.
Debugowe despawn wroga i upadek w pustkę nie tworzą modeli śmierci.

Weryfikacja obejmuje opłacony miecz, pojedynczy drop tego samego ID,
brak kolizji i alokacji ID kopii, natychmiastowy wynik walki, zwolnienie
wroga niezależnie od animacji, pauzę, automatyczne usunięcie, Load i limity.
Wariant GPU zapisuje `output/unit-death-animation.png`.

Pierwszy fixture błędnie oczekiwał martwego pracownika w zapisie: istniejący
format pomija martwe jednostki. Następny przebieg wykrył rzeczywistą wadę
kwalifikacji: dodatkowi pracownicy i wrogowie mają kontenery Workers/Enemies,
więc sprawdzanie bezpośredniego rodzica świata odrzucało ich modele.
Poprawiono przynależność do hierarchii wraz z `_world`, bez zmiany zasad
śmierci i zapisu; pierwotne raporty/logi zachowano.
