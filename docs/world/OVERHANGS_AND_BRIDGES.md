# Nawisy i mosty z Dużego Klocka

Duży Klocek 2×1×1 można zaplanować i zbudować, gdy **co najmniej jedna dolna komórka** ma podporę. Druga połowa może wystawać nad powietrzem. Podgląd PlayerController korzysta z tej samej walidacji świata, więc poprawny nawis otrzymuje prawidłowy kolor podglądu.

## Zaktualizowana walidacja

Pełny kod znajduje się w [VoxelWorldManager.gd](../../scripts/world/voxel_world_manager.gd). Reguła podparcia ANY jest wspólna dla stawiania, gotowości do budowy i usuwania osieroconych projektów. Weryfikacja zajętości pozostaje ALL.

```gdscript
func can_place_blueprint(cell: Vector3i, block_id: int = 2, rotation: int = 0) -> bool:
    if not can_issue_orders() or not Blocks.is_buildable(block_id):
        return false
    var cells := _footprint(cell, block_id, rotation)
    # Każda komórka obrysu musi być wolna i mieścić się w świecie.
    for occupied in cells:
        if not Integrity.contains(occupied) or get_voxel_material(occupied) != 0 \
                or has_blueprint(occupied) or _sample(pending_voxels, occupied) != 0 \
                or _crystal_occupies(occupied) or _rack_occupies(occupied) \
                or _tree_occupies(occupied) or _cell_contains_worker(occupied):
            return false
        if preset == 7 and occupied.y == 0:
            return false # Na latającej wyspie nie ma podłogi na y=0.
    # Wystarczy jedna podparta dolna komórka całego obiektu.
    return not _supported_bottom_cells(cells, true).is_empty()


func _supported_bottom_cells(cells: Array[Vector3i], allow_blueprints: bool) -> Array[Vector3i]:
    var footprint: Dictionary = {}
    for occupied in cells:
        footprint[occupied] = true
    var supported: Array[Vector3i] = []
    for occupied in cells:
        var below := occupied + Vector3i.DOWN
        if footprint.has(below):
            continue # Liczymy wyłącznie zewnętrzne podparcie spodu.
        if occupied.y == 0:
            if preset != 7:
                supported.append(occupied)
        elif get_voxel_material(below) > 0 or (allow_blueprints and has_blueprint(below)):
            supported.append(occupied)
    return supported
```

Podpora oznacza rzeczywisty blok lub już zaakceptowany projekt bezpośrednio pod dolną komórką. Kontakt samych bocznych ścian nie zastępuje tej reguły stawiania. Pole poza mapą, gruz oczekujący na zawalenie albo przeszkoda w którejkolwiek połowie nadal odrzucają cały projekt.

## Bottom-up i stanowisko pracy

`is_build_ready()` używa tego samego spodu, ale **bez blueprintów jako podpór**. Można więc zaplanować przęsło nad dolnym projektem, natomiast jego BUILD pozostaje PENDING do ukończenia rzeczywistej podpory. Pusta przestrzeń pod drugą połową nie blokuje budowy ani pobrania zadania.

`get_blueprint_support_cells(anchor)` zwraca dolne komórki z rzeczywistym podparciem. [WorkerAI.gd](../../scripts/ai/worker_ai.gd) szuka punktu pracy obok dowolnej z nich; nie ogranicza się do kotwicy obiektu. Działa to także wtedy, gdy po obrocie podparty koniec jest przeciwległy do kotwicy. Nadal sprawdza drogę, sąsiedztwo XZ, poziom od −1 do 0 względem budowanej komórki, zasięg ręki i widoczność.

Stanowisko pracy nie może przecinać obrysu przyszłego klocka kapsułką pracownika. Dzięki temu agent nie rozpoczyna pracy pod drugą połową własnego mostu, gdzie finalizacja zostałaby odrzucona z powodu kolizji.

`_prune_blueprints()` ocenia całe obiekty. Utrata jednej podpory pozostawia projekt, jeśli istnieje druga. Dopiero utrata ostatniej usuwa obie połowy, anuluje BUILD i kolejno usuwa projekty pozbawione podparcia na wyższych poziomach.

## Integralność po zbudowaniu

[StructuralIntegrityManager.gd](../../scripts/world/structural_integrity_manager.gd) zachowuje dotychczasowy BFS. Sześciu sąsiadów obejmuje ±X, ±Y i ±Z, więc dwie komórki cegły przekazują sobie połączenie z podłożem albo kotwicą wyspy przez wspólną ścianę. Jedna podparta połowa utrzymuje całe przęsło. Po odłączeniu wszystkich połączeń rzeczywisty most zostaje wykryty jako odłączony i przechodzi przez istniejący system zawalenia.

Komentarz potwierdzający tę zasadę znajduje się przy `find_detached()`. Jednopolowy pomocnik `find_unsupported_blueprints()` nie jest używany do przycinania wielopolowych obiektów; ten etap realizuje świat z metadanymi właścicieli.

## Próba w edytorze

1. Uruchom F5 → **Nowa Gra** i przygotuj kamień przez wydobycie. Duży Klocek nadal kosztuje jeden kamień.
2. Znajdź krawędź wyspy lub wykop w ziemi. Pozostaw dojście dla cywila z boku podpartego końca.
3. Wybierz **Buduj → Duży Klocek**. Obróć go klawiszem **R** albo rolką, tak by jedna połowa leżała nad solidną podporą, a druga wystawała nad pustą kolumną. Kliknij **LPM**.
4. Pracownik pobierze materiał i zbuduje cały klocek od dostępnego podpartego końca. Sprawdź wszystkie cztery obroty oraz przypadek podparcia przeciwległego do kotwicy.
5. Aby sprawdzić kolejność, zaplanuj najpierw pojedynczą podporę, a na jej górze Duży Klocek. Górny projekt zaczeka na ukończenie dolnego.
6. Przy projekcie podpartym z obu stron usuń jedną podporę: cały blueprint pozostanie. Usuń ostatnią: znikną obie połowy i zależne projekty nad nimi. W ukończonej konstrukcji usuń wszystkie połączenia z resztą wyspy, aby uruchomić zawalenie przez BFS.

## Testy

**1380 sprawdzeń PASS w 9 zestawach** w Godot 4.7.2. Nowy zestaw nawisu ma 206 sprawdzeń; pozostałe obejmują budowanie, meshing/BFS/Jolt, nawigację, schody, magazyny, rzemiosło i auto-crafting.

Nowy zestaw integracyjny: `tests/overhang_building_test.gd`.

```text
godot --headless --path . --script res://tests/overhang_building_test.gd
```

Sprawdza oba końce w czterech obrotach, podparcie ghost/solid, zajętość pełnego obrysu, atomowe usuwanie projektów i zleceń, dostęp pracownika do przeciwległego końca oraz połączenie i odłączenie rzeczywistego mostu przez BFS.
