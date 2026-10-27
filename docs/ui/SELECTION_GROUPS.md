# Grupy zaznaczenia i wybór klasy

W narzędziu Zaznacz przyciski Cywile/Rycerze wybierają wszystkie własne żywe
jednostki danej klasy. Shift dodaje je do obecnego zaznaczenia. Nie zmieniają
roli, wyposażenia, przydziałów ani rozkazów.

Ctrl + 1–9 zapamiętuje obecne zaznaczenie. 1–9 wywołuje grupę, zastępując
wybór; Shift + 1–9 dodaje grupę. Selektor Gr. 1–9 oraz Zapisz/Wybierz dają
te same działania myszą, także bez wybranej jednostki. Zapis pustego wyboru
usuwa dany slot. Skróty nie przejmują wpisywania w polu tekstowym ani pauzy.
W trybie deweloperskim zwykłe cyfry zachowują wybór demonstratora; Ctrl + cyfra
dalej zapisuje grupę. W normalnej grze cyfry wybierają grupy.

Zapis przechowuje opcjonalną listę `selection_groups`: DTO v1 zawiera wersję,
slot 1–9 i listę stabilnych ID. Odczyt wiąże je z nowymi węzłami jednostek.
Nieznany, martwy lub cudzy członek, zły slot/typ albo zduplikowany slot odrzuca
checkpoint przed usunięciem świata. Jedna osoba może należeć do kilku grup.
Śmierć/zmiana właściciela usuwa członka z przywołania i kolejnego zapisu;
nowy aktor nie odziedziczy jego numeru. Nowa mapa/reset czyści grupy,
starszy zapis bez listy zaczyna bez nich.

Próby obejmują ID, własność, migrację, odczyt świata, rzeczywisty plik ZSTD
i prawdziwe przyciski/klawisze. GPU sprawdza dodawanie Shift, menu pauzy,
fokus tekstu, recall po odczycie oraz układ przy wysokości 720 pikseli.
[Podgląd](../../output/selection-groups.png).
