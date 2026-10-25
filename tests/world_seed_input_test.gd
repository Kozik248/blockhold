extends SceneTree
const Seed = preload("res://scripts/ui/world_seed_input.gd")
var checks := 0
var failures := 0
func check(value:bool,text:String) -> void:
 checks += 1
 if not value:failures += 1;printerr("FAIL: "+text)
func _initialize() -> void:
 for text in [""," ","\t\n"]:check(Seed.parse(text) == {"valid":true,"seed":0},"blank selects the existing random map path")
 for pair in [["1",1],["12345",12345],["0000000001",1],["2147483647",2147483647],[" 42 ",42]]:
  check(Seed.parse(pair[0]) == {"valid":true,"seed":pair[1]},"decimal map seed accepts supported range without changing value")
 for text in ["0","0000000000","-1","+1","2147483648","9999999999","12345678901","00000000001","1.0","1e3","0x10","1_000","1 2","1\n2","NaN","Inf","１２３","١٢٣","1a","a1"]:
  check(not Seed.parse(text).valid,"invalid input cannot silently produce a different island: "+text)
 print("%s: world seed input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
