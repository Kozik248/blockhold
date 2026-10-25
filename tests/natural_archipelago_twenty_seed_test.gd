extends "res://tests/natural_economy_twenty_seed_test.gd"
## Identical ordinary paid first-economy flow on the authored archipelago.
func exercise(seed_value:int,map_layout:String="archipelago.v1") -> bool:
 return await super.exercise(seed_value,map_layout)
