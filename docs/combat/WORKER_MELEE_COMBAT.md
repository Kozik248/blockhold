# Wydzielone wykonywanie walki wręcz

`worker_melee_combat.gd` prowadzi przechwycenie, istniejący zegar ciosu,
sprawdzenie kontaktu i zatrzymanie trasy. `worker_targeting.gd` osobno
kwalifikuje i wybiera cele. WorkerAI nadal posiada fizyczny motor, stan,
rozkaz, wyposażenie i zapis oraz delegujące `_tick_knight` /
`_stop_combat_route`, z których korzystają wcześniejsze testy.

Wydzielenie wykonano razem z synchronizacją oprawy M8: model dostaje postęp
zweryfikowanego kontaktu, a sygnał potwierdzający trafienie dopiero po
wywołaniu obrażeń. Moduł nie rezerwuje prac, nie tworzy ID, nie zmienia
wartości obrażeń ani czasu ataku. Zachowuje dokończenie bezpiecznego kroku,
wybór dojścia, przerwanie zamachu po utracie zasięgu i pojedynczy cios
na tick. Nie implementuje nowych klas lub statystyk referencji.

Pierwszy check-only wykrył mieszane wcięcia; poprawiono je i dodano jawny
typ Vector3i przed uruchomieniem regresji. Oba moduły przeszły check-only.
