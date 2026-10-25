extends RefCounted
## Exact authored convex mesh contact for trunks/crystal parts, not click areas.
const Geometry = preload("res://scripts/world/segment_geometry.gd")
static func entry(start: Vector3, finish: Vector3, visual: MeshInstance3D) -> float:
	if not is_instance_valid(visual) or not visual.is_inside_tree() or not visual.is_visible_in_tree() or visual.mesh == null or not visual.global_transform.is_finite() or visual.global_basis.determinant() == 0.0: return -1.0
	var inverse := visual.global_transform.affine_inverse()
	var a := inverse*start
	var b := inverse*finish
	if Geometry.box_entry(a,b,visual.mesh.get_aabb()) < 0.0: return -1.0
	var faces := visual.mesh.get_faces()
	var nearest := INF
	var positive := true
	var negative := true
	var planes := 0
	var delta := b-a
	var axis := delta.abs().max_axis_index()
	for index in range(0,faces.size(),3):
		var x: Vector3 = faces[index]
		var y: Vector3 = faces[index+1]
		var z: Vector3 = faces[index+2]
		var normal := (y-x).cross(z-x)
		if normal.length_squared() == 0.0: continue
		planes += 1
		var side := normal.dot(a-x)
		positive = positive and side >= 0.0
		negative = negative and side <= 0.0
		var point: Variant = Geometry3D.segment_intersects_triangle(a,b,x,y,z)
		if point != null and delta[axis] != 0.0:
			var t: float = (point[axis]-a[axis])/delta[axis]
			if t >= 0.0 and t <= 1.0: nearest = minf(nearest,t)
	if planes >= 4 and (positive or negative): return 0.0
	return nearest if is_finite(nearest) else -1.0
