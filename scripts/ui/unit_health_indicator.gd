extends MeshInstance3D
## Derived HP feedback: shared immutable geometry/material/texture for equal bar pixels.
const SIZE := Vector2i(64,8)
const MAX_CACHED_TEXTURES := 122 # 61 possible widths x 2 palettes.
static var _cache: Dictionary = {}
static var _quad: QuadMesh
var display_seconds := 4.0
var texture_changes := 0
var texture: Texture2D
var _current := -1.0
var _maximum := -1.0
var _selected := false
var _recent := false
var _hostile := false
var _expiry: Tween
var _image: Image
static func cached_texture_count() -> int: return _cache.size()
static func cached_texture_bytes() -> int: return _cache.size()*SIZE.x*SIZE.y*4
static func _pixels(width: int, red: bool) -> Dictionary:
 width = clampi(width,0,SIZE.x-4)
 var key := width*2+int(red)
 if not _cache.has(key):
  var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
  image.fill(Color(0.025,0.035,0.045,1.0))
  if width > 0: image.fill_rect(Rect2i(2,2,width,SIZE.y-4),Color(0.95,0.23,0.2) if red else Color(0.25,0.85,0.35))
  var tex := ImageTexture.create_from_image(image)
  var material := StandardMaterial3D.new()
  material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
  material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
  material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
  material.cull_mode = BaseMaterial3D.CULL_DISABLED
  material.albedo_texture = tex
  _cache[key] = {"texture":tex,"image":image,"material":material}
 return _cache[key]
func configure(hostile: bool) -> void:
 name = "HealthIndicator"
 _hostile = hostile
 position = Vector3(0,2.05,0)
 if _quad == null:
  _quad = QuadMesh.new()
  _quad.size = Vector2(SIZE)*0.014
 mesh = _quad
 extra_cull_margin = 0.5
 cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 hide()
func update_health(current: float, maximum: float, recent := false) -> void:
 maximum = maxf(1.0,maximum)
 current = clampf(current,0.0,maximum)
 if current != _current or maximum != _maximum:
  _current = current
  _maximum = maximum
  var ratio := float(current)/maximum
  var width := maxi(1,roundi(float(SIZE.x-4)*ratio)) if current > 0 else 0
  var cached := _pixels(width,_hostile or ratio <= 0.25)
  if texture != cached.texture:
   texture = cached.texture
   _image = cached.image
   material_override = cached.material
   texture_changes += 1
 if recent and current > 0:
  _recent = true
  if _expiry != null: _expiry.kill()
  _expiry = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
  _expiry.tween_interval(display_seconds)
  _expiry.tween_callback(_expire)
 _refresh_visibility()
func set_selected(selected: bool) -> void:
 _selected = selected
 _refresh_visibility()
func _expire() -> void:
 _recent = false
 _expiry = null
 _refresh_visibility()
func _refresh_visibility() -> void:
 visible = _current > 0 and (_selected or _recent)
func reset(current: float, maximum: float, selected := false) -> void:
 if _expiry != null: _expiry.kill()
 _expiry = null
 _recent = false
 _selected = selected
 update_health(current,maximum)
