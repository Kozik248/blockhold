# Opcjonalny profil Trening — kandydat, nie część wydania592

Standard Blockhold nadal ma300s przygotowania,60s przerwy oraz fale2,4,6. Trening jest autorskim opcjonalnym scenariuszem900s/90s/1,2,3. Parametry nie są pomiarami Castle Story.

Prywatny prototyp z globalnym nadpisaniem parametrów wygrał świeżą partię siege.v1/12345:179 kontroli bez błędów,6 rzeczywiście wydanych i pokonanych wrogów,3 fale,1345.35s czasu gry, kryształ100HP. Czterech oryginalnych obrońców normalnie wydobyło, wyprodukowało i pobrało miecze; rzeczywiste Hold osiągnęło4 jednostki. Wykonano odczyt po pierwszym obrońcy i końcowym wyniku. To dowód wykonalności strategii, nie odbiór zarejestrowanego profilu ani zwycięstwa standardowej Invasion. Dowody: output/reset25-training-prototype-result.json i evidence.zip.

W odizolowanym kandydacie595 profil jest rejestrowany po stałym ID. Dawny domyślny zapis pozostaje Sessionv2 sześć pól i Directorv1 dziewięć pól; legacySessionv1 nadal bez faz fal. Nowy profil używa Sessionv3 siedem pól i Directorv2 dziesięć pól. Nie przyjmujemy dowolnych czasów ani liczebności z zapisu. Walidator wiąże oba ID przed odtworzeniem świata; niezgodność/nieznany profil/900s przekroczone są odrzucane. Odczyt starego świata czyści poprzedni Trening. Sandbox normalizuje Standard.

Nowy wybór pojawia się w menu tylko dla Invasion; Start przekazuje profil, Restart zachowuje profil/mapę/ziarno, szczegóły zweryfikowanego zapisu i wynik jawnie pokazują Trening. Wcześniejszy kandydat ma6CPU PASS i26 rzeczywistych kontroli GPU przy czterech obsługiwanych skalach0.75/1/1.25/1.5. Pierwotne błędy kompilacji fixture'a i wstrzykiwania klawiatury zachowano, nie policzono ich jako poprawny feature-red. Poprawiony UI-red-v3 kończy się jednym oczekiwanym brakiem selektora, bez błędów skryptu.

Końcowy kandydat z etykietami pozostaje prywatny. Trwają właściwe powiązane CPU/GPU oraz pełne naturalne partie CPU/GPU z rzeczywiście wybranym zarejestrowanym profilem i niezmienionymi globalnymi parametrami Standard. Ich wyniki trzeba sprawdzić przed integracją. Aktualny kod główny592 oraz pakiet Windows592V2 pozostają niezmienione.

Manifest/root/archiwum i warunki odbioru: output/reset25-training-wip-checkpoint.json. Brak zamknięcia M1/M5 ani całego planu.

Końcowy kandydat595:7 rzeczywiście wykonanych zestawów CPU i1 GPU PASS (27 kontroli UI, w tym widoczne szczegóły zapisu). Pierwotna lista CPU zatrzymała się po2 poprawnych testach na nieistniejącej nazwie testu; oryginalny błąd runnera zachowano, pozostałe5 rzeczywistych zestawów sprawdzono osobno. Odbiór funkcjonalny kandydata: output/reset25-training-ready-functional-acceptance.json; NIE jest integracją do głównego592. Wciąż trwają dwie naturalne partie zarejestrowanego profilu.

Najnowszy prywatny wariant ready-hud595 dopisuje Trening również do bieżącego HUDu gry. Testy CPU/GPU oraz obraz świata są uruchomione, lecz pozostają nieodebrane przy progu9% okna25. Dokładny manifest, archiwum i procesy: output/window25-final-checkpoint.json. Poprzedni odbiór funkcjonalny nie jest automatycznie odbiorem tego obrazu.


## Integracja do aktualnej struktury katalogów — bez testów

Profil Trening przeniesiono do bieżącego kodu z katalogami system/combat/ui/world. Zachowano wydzielone WorldSaveSerializer i WorldCommandExecutor. Odtwarzanie profilu znajduje się teraz w serializerze; odczyt świata bez sesji resetuje wybór do Standard. Menu, HUD, szczegóły zapisu i wynik rozróżniają Trening. Domyślny Standard nadal300/60/2,4,6.

Na wyraźne polecenie użytkownika nie uruchomiono testów ani silnika. Wcześniejsze wyniki prywatnych kandydatów nie potwierdzają bieżącej integracji po refaktoryzacji. Odbiór bieżącego kodu i wydanie pozostają otwarte. Kopia poprzednich plików i dokładny zakres: output/training-current-integration-no-tests.json.
