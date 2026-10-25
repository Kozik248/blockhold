# Katalog parametrów — punkt startowy M0

Odczyt konfiguracji Blockhold; nie jest pomiarem zachowania Castle Story. Cel: 1.1.10a.

Pełne dane, receptury, geometria i odciski źródeł: [JSON](reference-catalog.json).

Obrys jest podany w komórkach siatki 1 m; rozmiary kolizji w metrach. Numery materiałów oznaczają trwałe byte_id rekordów BH-RESOURCE.

| ID | Obiekt | Dane Blockhold (JSON) | Pola referencji do pomiaru |
|---|---|---|---|
| BH-BLOCK-2 | Mały Klocek | {"build_cost":[2],"byte_id":2,"dimensions":[1,1,1],"functional":false,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":false,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-BLOCK-9 | Duży Klocek (Cegła) | {"build_cost":[2],"byte_id":9,"dimensions":[2,1,1],"functional":false,"geometry":[{"position":[0.0,0.0,0.0],"size":[2.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":false,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-BLOCK-10 | Magazyn | {"build_cost":[6],"byte_id":10,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,0.150000005960464,1.0]}],"hp_model":null,"navigation_obstacle":false,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-BLOCK-11 | Schody | {"build_cost":[6],"byte_id":11,"dimensions":[1,1,1],"functional":false,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,0.5,1.0]},{"position":[0.0,0.5,0.0],"size":[1.0,0.5,0.5]}],"hp_model":null,"navigation_obstacle":false,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-BLOCK-12 | Stojak na Broń | {"build_cost":[6],"byte_id":12,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":false,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-BLOCK-13 | Pień Cieśli | {"build_cost":[2],"byte_id":13,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-13 | 1 kłoda → 2 deski | {"inputs":[5],"output_byte_id":6,"output_count":2,"recipe_key":"carpentry.planks","seconds":2.0,"station_byte_id":13,"work_units":null} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-14 | Kuźnia | {"build_cost":[2,2],"byte_id":14,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-14 | 1 ruda + 1 deska → 1 miecz | {"inputs":[3,6],"output_byte_id":7,"output_count":1,"recipe_key":"forge.sword","seconds":2.0,"station_byte_id":14,"work_units":null} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-200 | Krosno | {"build_cost":[6,6],"byte_id":200,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-200 | 10 włókna roślinne → 1 tkanina | {"inputs":[208,208,208,208,208,208,208,208,208,208],"output_byte_id":210,"output_count":1,"recipe_key":"loom.fabric","seconds":null,"station_byte_id":200,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-200-loom.rope | 10 włókna roślinne → 1 lina | {"inputs":[208,208,208,208,208,208,208,208,208,208],"output_byte_id":209,"output_count":1,"recipe_key":"loom.rope","seconds":null,"station_byte_id":200,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-201 | Warsztat | {"build_cost":[6,6],"byte_id":201,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-201 | 1 deska + 1 lina → 1 łuk | {"inputs":[6,209],"output_byte_id":211,"output_count":1,"recipe_key":"workbench.bow","seconds":null,"station_byte_id":201,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-201-workbench.quiver | 1 deska → 1 kołczan | {"inputs":[6],"output_byte_id":212,"output_count":1,"recipe_key":"workbench.quiver","seconds":null,"station_byte_id":201,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-201-workbench.cap | 1 tkanina → 1 czapka | {"inputs":[210],"output_byte_id":213,"output_count":1,"recipe_key":"workbench.cap","seconds":null,"station_byte_id":201,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-201-workbench.poleaxe | 1 deska → 1 halabarda | {"inputs":[6],"output_byte_id":217,"output_count":1,"recipe_key":"workbench.poleaxe","seconds":null,"station_byte_id":201,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-201-workbench.kettle_hat | 1 sztabka żelaza → 1 kapalin | {"inputs":[215],"output_byte_id":218,"output_count":1,"recipe_key":"workbench.kettle_hat","seconds":null,"station_byte_id":201,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-202 | Piec | {"build_cost":[2,2,2,2],"byte_id":202,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-202 | 10 ruda + 2 kryształ opałowy → 1 sztabka żelaza | {"inputs":[3,3,3,3,3,3,3,3,3,3,214,214],"output_byte_id":215,"output_count":1,"processing":{"duration_origin":"authored_prototype","fuel_material":214,"kind":"heat","requires_operator":true,"seconds_per_unit":2.0,"units":2},"recipe_key":"furnace.iron_ingot","seconds":4.0,"station_byte_id":202,"work_units":null} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-202-furnace.glass_ingot | 10 kamień + 5 kryształ opałowy → 1 sztabka szkła | {"inputs":[2,2,2,2,2,2,2,2,2,2,214,214,214,214,214],"output_byte_id":216,"output_count":1,"processing":{"duration_origin":"authored_prototype","fuel_material":214,"kind":"heat","requires_operator":true,"seconds_per_unit":2.0,"units":5},"recipe_key":"furnace.glass_ingot","seconds":10.0,"station_byte_id":202,"work_units":null} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-203 | Kowadło | {"build_cost":[2,2,215],"byte_id":203,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-203 | 2 sztabka żelaza → 1 miecz | {"inputs":[215,215],"output_byte_id":7,"output_count":1,"recipe_key":"anvil.sword","seconds":null,"station_byte_id":203,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-203-anvil.shield | 2 sztabka żelaza → 1 tarcza | {"inputs":[215,215],"output_byte_id":219,"output_count":1,"recipe_key":"anvil.shield","seconds":null,"station_byte_id":203,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-203-anvil.helmet | 1 sztabka żelaza → 1 hełm | {"inputs":[215],"output_byte_id":220,"output_count":1,"recipe_key":"anvil.helmet","seconds":null,"station_byte_id":203,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-203-anvil.cog | 1 sztabka żelaza → 1 koło zębate | {"inputs":[215],"output_byte_id":221,"output_count":1,"recipe_key":"anvil.cog","seconds":null,"station_byte_id":203,"work_units":6} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-204 | Warsztat mechaniczny | {"build_cost":[6,6,215,215],"byte_id":204,"dimensions":[1,1,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[1.0,1.0,1.0]}],"hp_model":null,"navigation_obstacle":true,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RECIPE-204 | 2 koło zębate + 1 lina + 1 sztabka żelaza → 1 kusza | {"inputs":[221,221,209,215],"output_byte_id":222,"output_count":1,"recipe_key":"machine_shop.crossbow","seconds":null,"station_byte_id":204,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-204-machine_shop.crossbow_pouch | 1 sztabka żelaza → 1 zasobnik kusznika | {"inputs":[215],"output_byte_id":223,"output_count":1,"recipe_key":"machine_shop.crossbow_pouch","seconds":null,"station_byte_id":204,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-RECIPE-204-machine_shop.crossbow_kepi | 1 tkanina → 1 czapka kusznika | {"inputs":[210],"output_byte_id":224,"output_count":1,"recipe_key":"machine_shop.crossbow_kepi","seconds":null,"station_byte_id":204,"work_units":10} | inputs, outputs, seconds, station, cancellation, production_modes |
| BH-BLOCK-240 | Brama drewniana | {"build_cost":[6,6,6],"byte_id":240,"dimensions":[1,2,1],"functional":true,"geometry":[{"position":[0.0,0.0,0.0],"size":[0.150000005960464,2.0,1.0]},{"position":[0.850000023841858,0.0,0.0],"size":[0.149999976158142,2.0,1.0]},{"position":[0.0,1.79999995231628,0.0],"size":[1.0,0.200000047683716,1.0]},{"position":[0.150000005960464,0.0,0.420000016689301],"size":[0.700000047683716,1.79999995231628,0.159999966621399]}],"hp_model":null,"navigation_obstacle":false,"rotations":4} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| BH-RESOURCE-1 | Ziemia — zgodność dawnych zapisów | {"byte_id":1,"normal_economy":false,"resource_key":"stone","shape_size":[0.400000005960464,0.400000005960464,0.400000005960464],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-2 | Kamień | {"byte_id":2,"normal_economy":true,"resource_key":"stone","shape_size":[0.400000005960464,0.400000005960464,0.400000005960464],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-3 | Ruda | {"byte_id":3,"normal_economy":true,"resource_key":"ore","shape_size":[0.400000005960464,0.400000005960464,0.400000005960464],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-4 | Historyczny złoty blok | {"byte_id":4,"normal_economy":false,"resource_key":"ore","shape_size":[0.400000005960464,0.400000005960464,0.400000005960464],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-5 | Kłoda | {"byte_id":5,"normal_economy":true,"resource_key":"wood_log","shape_size":[0.379999995231628,0.239999994635582,0.379999995231628],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-6 | Deska | {"byte_id":6,"normal_economy":true,"resource_key":"wood_plank","shape_size":[0.379999995231628,0.119999997317791,0.379999995231628],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-7 | Miecz | {"byte_id":7,"normal_economy":true,"resource_key":"sword","shape_size":[0.379999995231628,0.119999997317791,0.379999995231628],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-208 | włókna roślinne | {"byte_id":208,"normal_economy":true,"resource_key":"plant_fiber","shape_size":[0.25,0.180000007152557,0.25],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-209 | lina | {"byte_id":209,"normal_economy":true,"resource_key":"rope","shape_size":[0.300000011920929,0.150000005960464,0.300000011920929],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-210 | tkanina | {"byte_id":210,"normal_economy":true,"resource_key":"fabric","shape_size":[0.340000003576279,0.100000001490116,0.340000003576279],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-211 | łuk | {"byte_id":211,"normal_economy":true,"resource_key":"bow","shape_size":[0.319999992847443,0.0799999982118607,0.550000011920929],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-212 | kołczan | {"byte_id":212,"normal_economy":true,"resource_key":"quiver","shape_size":[0.180000007152557,0.180000007152557,0.400000005960464],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-213 | czapka | {"byte_id":213,"normal_economy":true,"resource_key":"cap","shape_size":[0.280000001192093,0.150000005960464,0.280000001192093],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-214 | kryształ opałowy | {"byte_id":214,"normal_economy":true,"resource_key":"fuel_crystal","shape_size":[0.280000001192093,0.400000005960464,0.239999994635582],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-215 | sztabka żelaza | {"byte_id":215,"normal_economy":true,"resource_key":"iron_ingot","shape_size":[0.400000005960464,0.180000007152557,0.239999994635582],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-216 | sztabka szkła | {"byte_id":216,"normal_economy":true,"resource_key":"glass_ingot","shape_size":[0.400000005960464,0.180000007152557,0.239999994635582],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-217 | halabarda | {"byte_id":217,"normal_economy":true,"resource_key":"poleaxe","shape_size":[0.779999971389771,0.219999998807907,0.259999990463257],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-218 | kapalin | {"byte_id":218,"normal_economy":true,"resource_key":"kettle_hat","shape_size":[0.379999995231628,0.239999994635582,0.379999995231628],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-219 | tarcza | {"byte_id":219,"normal_economy":true,"resource_key":"shield","shape_size":[0.379999995231628,0.140000000596046,0.46000000834465],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-220 | hełm | {"byte_id":220,"normal_economy":true,"resource_key":"helmet","shape_size":[0.379999995231628,0.300000011920929,0.379999995231628],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-221 | koło zębate | {"byte_id":221,"normal_economy":true,"resource_key":"cog","shape_size":[0.340000003576279,0.140000000596046,0.340000003576279],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-222 | kusza | {"byte_id":222,"normal_economy":true,"resource_key":"crossbow","shape_size":[0.419999986886978,0.119999997317791,0.519999980926514],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-223 | zasobnik kusznika | {"byte_id":223,"normal_economy":true,"resource_key":"crossbow_pouch","shape_size":[0.300000011920929,0.239999994635582,0.219999998807907],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-RESOURCE-224 | czapka kusznika | {"byte_id":224,"normal_economy":true,"resource_key":"crossbow_kepi","shape_size":[0.340000003576279,0.259999990463257,0.340000003576279],"stack_count":4} | source, drop_count, carry_count, stack_count, death_return |
| BH-CIVILIAN | Cywil | {"armor_model":null,"attack_seconds":null,"damage":null,"equipment_item":"","equipment_key":"","equipment_quantity":0,"max_health":100.0,"move_speed":1.5,"sense_radius":null} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| BH-KNIGHT | Rycerz | {"armor_model":null,"attack_seconds":1.5,"damage":25,"equipment_item":"sword","equipment_key":"knight.sword","equipment_quantity":1,"max_health":100.0,"move_speed":1.5,"sense_radius":8.0} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| BH-HALBERDIER | Halabardnik prototypu | {"armor_model":null,"attack_seconds":1.5,"balance_origin":"existing_authored_melee_profile","damage":25,"equipment_items":[{"item":"poleaxe","slot":"weapon"},{"item":"kettle_hat","slot":"head"}],"equipment_key":"halberdier.poleaxe","item_health_bonus":0,"max_health":100.0,"move_speed":1.5,"sense_radius":8.0} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| BH-KNIGHT-COMPLETE | Pełny zestaw rycerza prototypu | {"balance_origin":"existing_authored_melee_profile","damage":25,"equipment_items":[{"item":"sword","slot":"weapon"},{"item":"shield","slot":"off_hand"},{"item":"helmet","slot":"head"}],"equipment_key":"knight.complete","item_health_bonus":0,"max_health":100.0} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| BH-ENEMY | Przeciwnik prototypu | {"crystal_damage":10,"crystal_seconds":1.0,"max_health":80.0,"melee_damage":20,"melee_seconds":1.5,"move_speed":1.2,"wall_seconds":2.0} | hp, speed, damage, cadence, building_damage, targeting, loot |
| BH-CRYSTAL | Kryształ prototypu — domyślne ustawienia skryptu | {"emergency_seconds":15.0,"max_health":100,"summon_seconds":3.0} | hp, summon_cost, summon_seconds, energy, population_limit, capture |
| CS-KNIGHT | Knight | {} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| CS-ARCHER | Archer | {} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| CS-HALBERDIER | Halberdier | {} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| CS-ARBALIST | Arbalist | {} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| CS-ARTIFICER | Artificer | {} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| CS-ALCHEMIST | Alchemist | {} | hp, armor, speed, damage, range, cadence, ammo, regeneration |
| CS-BIFTRON | Biftron | {} | hp, speed, damage, cadence, building_damage, targeting, loot |
| CS-WARLOCK | Warlock | {} | hp, speed, damage, cadence, building_damage, targeting, loot |
| CS-RICKETY | Rickety door | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-REINFORCED | Reinforced door | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-FLUTED | Fluted column | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-ROUND | Round column | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-SQUARE | Square column | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-PILLAR | Stone pillar | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-STATUE | Knight Statue | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-WINDOW | Window | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-LONG-WINDOW | Long Window | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-PAINTINGS | Paintings | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-OUTER-STAIR | Outwards corner stair | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-STAIR-FAMILY | Stairs family; individual variants to inventory | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-TOOLRACK | Toolrack | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-CATAPULT | Catapult | {} | dimensions, geometry, build_cost, hp, salvage, support, worker_access |
| CS-SIGHT | Visibility | {} | behavior, parameters, input, save_load |
| CS-LIBRARY | Blueprint Library | {} | behavior, parameters, input, save_load |

## Dowody historyczne

Wartości komunikatów pozostają w historical_facts; nie zatwierdzają parametrów wersji docelowej.

- CS-110: [The 1.1 update is out! :D (And 40% SALE!)](https://store.steampowered.com/news/posts/?appids=227860&enddate=1516389381), 2017-12-15; wersja 1.1.
- CS-117: [The Catapult Update is now live! (Update 1.1.7)](https://store.steampowered.com/news/posts/?appgroupname=Castle+Story&appids=227860&enddate=1537203357), 2018-07-05; wersja 1.1.7.
- CS-119: [Update 1.1.9 - The Blueprint Library!](https://steamcommunity.com/app/227860/announcements/), 2018-09-17; wersja 1.1.9.
- CS-1110: [New Update! Decorations, Doors & WINTER BIOME! 1.1.10](https://steamcommunity.com/app/227860/announcements/), 2018-12-13; wersja 1.1.10.
- CS-1110A: [Hotfix 1.1.10a](https://steamcommunity.com/app/227860/announcements/), 2018-12-21; wersja 1.1.10a.
