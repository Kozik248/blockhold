# M0: statyczny cykl blueprintu

Czytnik `tools/read_reference_blueprint_lifecycle.py` sprawdza pięć metod w nazwanej instalacji, ich pełne oczekiwane przepływy oraz cele skoków. Wybiera jawnie bezargumentowe przeciążenie `Boolean IsFull()`. Ogólny czytnik metadanych porównuje teraz SHA-256 biblioteki przed i po odczycie. Nie uruchamia kodu gry ani delegatów.

`OnRequested` podłącza `Recepteur.InventoryChanged` do `OnReceivedNewItem`. Handler wymaga aktywnego serwera, niewydanego blueprintu i pełnego odbiornika, po czym wywołuje morph pary, jeśli istnieje, i własny morph. Bezargumentowe `IsFull` sprawdza `currentCapacity.NoneOrZeros`. `AddTo` rejestruje deskryptor, dodaje jego opis do zawartości i odejmuje opis od aktualnej pojemności; tryb pojedynczego zasobu wcześniej przecina pojemność. `OnDestroy` odbiornika wywołuje Wipe przed czyszczeniem sygnałów.

Nie potwierdza to mapowania deskryptora na jedną fizyczną sztukę ani faktycznego kosztu zużytych materiałów. Brak timera w jednym handlerze nie jest pomiarem czasu całej budowy i nie wyklucza zegara w innym miejscu. Te pola pozostają null w `output/m0-installed-blueprint-lifecycle.json`. Dotychczasowe liczby pojemności nie zostały uznane za koszty gry.


## Static disposal path — 17.10.2026

The reader now checks nine methods. `Wipe` first maps stored descriptors to their
GameObjects into a pooled list, invokes the checked `SafeNetworkDestroy` delegate
for each and clears the stored set. The mapping and destroy delegates are checked
separately. This path does not return stored resources into the world.

The checked normal morph prefix spawns `BlueprintResult` using the blueprint's
faction, position and rotation. Its checked final tail calls `SafeNetworkDestroy`
on the blueprint. Incoming branches cannot enter the middle of that disposal tail.
Only those closed regions are interpreted; the middle geometry/rope-bridge logic
is deliberately left uninterpreted. This static chain supports understanding of
material disposal, but it does not establish runtime delivery quantities, actual
construction costs or elapsed build duration. Those fields remain null.

Bounded decoding now handles type operands for `box`/`constrained.` and local/
argument indexes, with malformed-token tests. All228 reader/index tests PASS;
30 source fingerprints are recorded in `output/m0-blueprint-disposal-tests.json`.
The old five-method report and preceding index are preserved with `-before-reset7`.
No gameplay costs, timing or default catalog data were changed.
