extends RefCounted
## Original Blockhold prototype palettes. No reference pixel/color claim.
## Only exposed upper Dirt faces change; terrain IDs and physics are unchanged.
const Blocks=preload("res://scripts/economy/block_catalog.gd")
const DEFAULT="summer.v1"
const DESERT="desert.v1"
const WINTER="winter.v1"
const IDS=[DEFAULT,DESERT,WINTER]
const TITLES=["Lato","Pustynia","Zima"]
static func valid(value:Variant)->bool:return value is String and value in IDS
static func top_color(value:Variant)->Color:
 if value==DESERT:return Color("c6ad72")
 if value==WINTER:return Color("d9e5e8")
 return Blocks.GREEN_LIGHT
static func render_snapshot(value:String)->Dictionary:return {} if value==DEFAULT else {"__biome":value}
