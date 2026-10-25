extends RefCounted
## Optional original world-camera preview; no UI capture or external image paths.
const SIZE := Vector2i(320,180)
const MAX_PNG_BYTES := 256 * 1024
const SIGNATURE := [137,80,78,71,13,10,26,10]
static func _u32(bytes:PackedByteArray, offset:int) -> int:
 return (int(bytes[offset])<<24)|(int(bytes[offset+1])<<16)|(int(bytes[offset+2])<<8)|int(bytes[offset+3])
static func decode(value:Variant) -> Image:
 if not value is PackedByteArray or value.size() < 45 or value.size() > MAX_PNG_BYTES:return null
 for index in range(8):
  if value[index] != SIGNATURE[index]:return null
 if _u32(value,8) != 13 or value.slice(12,16).get_string_from_ascii() != "IHDR" or _u32(value,16) != SIZE.x or _u32(value,20) != SIZE.y:return null
 if value[24] != 8 or value[25] not in [2,6] or value[26] != 0 or value[27] != 0 or value[28] != 0:return null
 if value.slice(value.size()-8,value.size()-4).get_string_from_ascii() != "IEND":return null
 var image := Image.new()
 if image.load_png_from_buffer(value) != OK or image.get_size() != SIZE:return null
 return image
static func capture(world:Node3D) -> PackedByteArray:
 if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or not world.is_inside_tree():return PackedByteArray()
 var source := world.get_viewport().get_camera_3d()
 if source == null:return PackedByteArray()
 var viewport := SubViewport.new()
 viewport.name = "SavePreviewViewport"
 viewport.size = SIZE
 viewport.process_mode = Node.PROCESS_MODE_ALWAYS
 viewport.world_3d = world.get_world_3d()
 viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
 viewport.transparent_bg = false
 world.get_tree().root.add_child(viewport)
 var camera := Camera3D.new()
 camera.projection = source.projection
 camera.fov = source.fov
 camera.size = source.size
 camera.near = source.near
 camera.far = source.far
 camera.keep_aspect = source.keep_aspect
 camera.cull_mask = source.cull_mask
 camera.environment = source.environment
 viewport.add_child(camera)
 camera.global_transform = source.global_transform
 camera.current = true
 await RenderingServer.frame_post_draw
 var image:Image = null
 if is_instance_valid(viewport) and is_instance_valid(world) and world.is_inside_tree():image = viewport.get_texture().get_image()
 if is_instance_valid(viewport):viewport.queue_free()
 if image == null or image.is_empty():return PackedByteArray()
 image.convert(Image.FORMAT_RGB8)
 var png := image.save_png_to_buffer()
 return png if decode(png) != null else PackedByteArray()
