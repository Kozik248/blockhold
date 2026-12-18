# Audio przestrzenne w Blockhold

`AudioManager` jest już dodany w `project.godot` jako Autoload sceny
`scenes/audio_manager.tscn`. Jej korzeń `Node3D` używa
`scripts/system/audio_manager.gd`. Scena udostępnia pola próbek w Inspectorze.

## Pula, ton i ochrona miksu

- W `_ready()` powstają 32 `AudioStreamPlayer3D`; każdy ma `max_polyphony = 1`.
- Wywołanie `play_sound_3d(sound_type: String, position: Vector3) -> bool`
  korzysta z wolnego głosu, ustawia pozycję globalną i losuje `pitch_scale`
  w zakresie **0.9–1.1**. Zwraca `false`, jeżeli kosmetyczna emisja została pominięta.
- Limit zawalenia: **3 zaakceptowane dźwięki w dowolnych 50 ms**.
  Wszystkie kategorie razem mają limit **8 w dowolnych 50 ms**.
  To okna przesuwne zegara monotonicznego, niezależne od FPS i przyspieszenia symulacji.
- Brak wolnych głosów oznacza pominięcie nowego efektu. Nie ma kolejki zaległych
  trzasków, przerywania trwających uderzeń ani rozrastania puli.
- Głos ma bazowo −18 dB, a szyna `WorldSFX` −3 dB. Menedżer dodaje
  `AudioEffectHardLimiter` na `WorldSFX` (sufit −1 dB) oraz na `Master` (−0.3 dB),
  bez powielania już istniejącego hard limitera. Ochronę miksu zapewniają efekty
  audio, a limit zdarzeń ogranicza gęstość i koszt odtwarzania.
- `finished` zwalnia głos. Awaryjna kontrola długości próbki, tonu i czasu
  rzeczywistego odzyskuje głosy również bez aktywnego listenera lub poza zasięgiem.
  Stała pętla slotów zastępuje osobny Timer dla każdego dźwięku.
- Pauza zatrzymuje odtwarzacze i zegar awaryjny oraz odrzuca nowe emisje.
  Restart, odczyt i opuszczenie świata wywołują `stop_all()`.

Odtwarzanie nie tworzy nowych węzłów ani nie generuje próbek PCM. Sam silnik nadal
obsługuje wewnętrzne obiekty odtwarzania i dekodowanie zasobów audio.

## Integracja z grą

1. `UnitVisualFeedback.work_stroke` jest emitowany w maksimum pochylenia
   istniejącego Tweenu pracy, raz na cykl (domyślnie 0.5 s).
   `WorkerAI._on_work_stroke()` wybiera `MINE_STONE` dla MINE i `CHOP_WOOD`
   dla CHOP_TREE. Pozycją źródła jest środek docelowej komórki świata.
   Anulowanie pracy, spadanie i śmierć zatrzymują Tween i następne uderzenia.
2. `VoxelWorldManager.commit_build()` emituje `BUILD_BLOCK` raz na zbudowaną
   konstrukcję, dopiero po poprawnej walidacji, płatności i zatwierdzeniu siatki.
   Podgląd, blueprint, błędna płatność i ponowne zatwierdzenie są ciche.
3. `VoxelWorldManager._spawn_wave()` emituje `COLLAPSE_DEBRIS` przy uwolnieniu
   każdego oczekującego woksela, razem z punktem emisji pyłu. Dźwięk jest
   niezależny od budżetu cząsteczek oraz opóźnionej aktywacji DebrisPool.
   Odrzucony efekt audio nie zmienia ilości gruzu ani surowców.
   Zgodnie z wariantem integracji przez pył zawalenia, nie potrzeba callbacków
   lądowania w `DebrisBlock` ani dodatkowych wywołań z solvera Jolt.
4. `play_world_sound()` respektuje `audio_feedback_enabled` i barierę odczytu.
   Wszystkie emisje odbywają się na głównym wątku. WorkerThreadPool i callbacki
   solvera nie dotykają odtwarzaczy.

Przykład wywołania z kodu gry:

```gdscript
AudioManager.play_sound_3d(AudioManager.MINE_STONE, global_position)
```

W skryptach ładowanych przed Autoloadem stałe są pobierane przez
`preload("res://scripts/system/audio_manager.gd")`, a instancja przez
`get_node_or_null("/root/AudioManager")`. Dzięki temu nie powstaje zależność
kompilacji od kolejności inicjalizacji singletonów.

## Próba bez plików oraz podmiana dźwięków

1. Otwórz projekt, uruchom F5 i wybierz Nową Grę. Niczego nie trzeba przypisywać:
   puste pola automatycznie otrzymują cztery krótkie, różne placeholdery mono.
   `_make_placeholder()` tworzy je raz jako bufor PCM `AudioStreamWAV`.
   Kopanie daje metaliczny stuk, rąbanie niższy drewniany stuk, budowa krótki
   dźwięk zatwierdzenia, a zawalenie szum z niskim uderzeniem.
2. Zleć kopanie/rąbanie, zbuduj blok i zburz podporę konstrukcji. Przesuwaj kamerę,
   aby usłyszeć zmianę panoramy oraz głośności. ESC zawiesza dźwięki razem z grą.
3. Dla własnych próbek przeciągnij krótkie pliki `.ogg` lub `.wav` do projektu.
   Zalecane są próbki **mono** z wyłączoną pętlą i bez przesteru w źródle.
4. Otwórz `scenes/audio_manager.tscn`, zaznacz korzeń i przypisz zasoby do
   `Mine Stone`, `Chop Wood`, `Build Block`, `Collapse Debris`. Zapisz scenę i
   uruchom grę ponownie. `Use Placeholders = false` pozwala pozostawić brakujące
   kategorie całkowicie ciche.
5. `Voice Volume Db`, `Unit Size` i `Max Distance` są w Inspectorze. Domyślne
   16 m/120 m uwzględniają odsuniętą kamerę RTS. Aktywna `Camera3D` jest domyślnym
   listenerem; studio ikon ma własny SubViewport i nie przejmuje nasłuchu świata.

Samo przypisanie `AudioStreamGenerator` nie wytwarza dźwięku: wymaga zasilania
bufora `AudioStreamGeneratorPlayback`. Tutaj jednorazowa synteza gotowych WAV
eliminuje konieczność generowania próbek w klatkach rozgrywki.

## Weryfikacja

```text
godot --headless --path . --script res://tests/spatial_audio_test.gd
godot --headless --audio-driver Dummy --path . --script res://tests/spatial_audio_mix_test.gd
```

Pierwsza próba sprawdza pulę, rolling limiter, losowanie tonu, brak zasobu,
anulowanie rytmu pracy, udane i odrzucone budowanie, 50-klockowe zawalenie,
zachowanie surowców oraz cichy odczyt świata.
Druga używa rzeczywistego miksera Godota i `AudioEffectCapture`: mierzy
panoramowanie na oba kanały, szczyt miksu ośmiu celowo głośnych głosów po
limiterze oraz zatrzymanie i wznowienie głosu podczas pauzy. Sterownik Dummy
miksuje do bufora bez odtwarzania testowych głośnych próbek na głośnikach.

W Godot 4.7.2 przeszło **61 nowych sprawdzeń** (54 integracji + 7 DSP) oraz
**372 sprawdzenia regresji**: pula gruzu 30, praca przy flagach 45, budowanie 102,
przepływ gry 42, zapis/odczyt 108 i efekty wizualne 45.

Dokumentacja silnika: [AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html)
oraz [AudioEffectHardLimiter](https://docs.godotengine.org/en/stable/classes/class_audioeffecthardlimiter.html).
