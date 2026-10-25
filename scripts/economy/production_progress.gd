extends RefCounted
## Read-only presentation of an already-paid heat ledger. Never plans or burns fuel.
const Heat = preload("res://scripts/economy/heat_process.gd")
const Dependency = preload("res://scripts/economy/heat_dependency.gd")
static func describe(task: Dictionary) -> Dictionary:
 var dependent := task.has("heat_dependency")
 var detail := ""
 if dependent:
  var owner:Dictionary = task.get("heat_dependency",{})
  match int(owner.get("kind",-1)):
   Dependency.INTENT:detail = "Składnik innego zlecenia produkcji. Wstrzymuj lub anuluj zlecenie, które go zamawia."
   Dependency.POLICY:detail = "Składnik automatycznej produkcji. Steruj zapotrzebowaniem w widoku Automatyzacja."
   Dependency.BLUEPRINT:detail = "Materiał do budowy. Zmień lub anuluj plan budowli, aby zmienić zapotrzebowanie."
   Dependency.RACK:detail = "Zaopatrzenie stojaka na broń. Steruj zapotrzebowaniem przy stojaku."
   _:detail = "Partia zależy od innego zlecenia. Steruj zadaniem, które zamawia jej wynik."
 var state:Variant = task.get("heat_state",task.get("policy",{}).get("heat_state",{}))
 if not Heat.valid(state):return {"short":"","detail":detail,"dependent":dependent}
 var short := "ciepło %d/%d"%[state.completed_units,state.units]
 var burning:bool = state.burning_fuel_id > 0
 if burning:short += " · %d%%"%clampi(floori(100.0*state.burn_elapsed/state.seconds_per_unit),0,99)
 var heat_text := "Zakończone etapy wypalania: %d z %d. Zużyte paliwo: %d."%[state.completed_units,state.units,state.spent_fuel_ids.size()]
 if burning:heat_text += " Bieżący etap: %d%%."%clampi(floori(100.0*state.burn_elapsed/state.seconds_per_unit),0,99)
 heat_text += " Postęp jest zachowany przy pauzie; wypalanie wymaga pracy cywila przy piecu."
 return {"short":short,"detail":heat_text+("\n"+detail if not detail.is_empty() else ""),"dependent":dependent}
