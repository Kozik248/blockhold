extends RefCounted
## Closed finite segments. Parameters are fractions [0,1], independent of scale.
## No physics masks, actor ownership, damage, or reference-game parameters here.

static func box_entry(start: Vector3, finish: Vector3, box: AABB) -> float:
	if not start.is_finite() or not finish.is_finite() or not box.position.is_finite() or not box.size.is_finite() or not box.end.is_finite() or box.size.x < 0.0 or box.size.y < 0.0 or box.size.z < 0.0: return -1.0
	var near := 0.0
	var far := 1.0
	for axis in range(3):
		var direction := float(finish[axis])-float(start[axis])
		var low := float(box.position[axis])
		var high := float(box.end[axis]) # Match Godot AABB real_t endpoint rounding.
		if direction == 0.0:
			if start[axis] < low or start[axis] > high: return -1.0
			continue
		var a := (low-float(start[axis]))/direction
		var b := (high-float(start[axis]))/direction
		near = maxf(near,minf(a,b))
		far = minf(far,maxf(a,b))
		if near > far: return -1.0
	return near

static func _roots(a: float, b: float, c: float) -> Array[float]:
	# a*t*t + 2*b*t + c. Stable pair avoids subtracting nearly equal roots.
	var result: Array[float] = []
	if a <= 0.0: return result
	var discriminant := b*b-a*c
	if discriminant < 0.0: return result
	var q := -b-(sqrt(discriminant) if b >= 0.0 else -sqrt(discriminant))
	if q == 0.0:
		result.append(-b/a)
	else:
		result.append(q/a)
		result.append(c/q)
	return result

static func capsule_entry(start: Vector3, finish: Vector3, radius: float, height: float) -> float:
	if not start.is_finite() or not finish.is_finite() or not is_finite(radius) or not is_finite(height) or radius <= 0.0 or height < radius*2.0: return -1.0
	var half_segment := height*0.5-radius
	var sx := float(start.x)
	var sy := float(start.y)
	var sz := float(start.z)
	var dx := float(finish.x)-sx
	var dy := float(finish.y)-sy
	var dz := float(finish.z)-sz
	var vertical := sy-clampf(sy,-half_segment,half_segment)
	if sx*sx+sz*sz+vertical*vertical <= radius*radius: return 0.0
	var nearest := INF
	for t: float in _roots(dx*dx+dz*dz,sx*dx+sz*dz,sx*sx+sz*sz-radius*radius):
		if t >= 0.0 and t <= 1.0 and absf(sy+dy*t) <= half_segment: nearest = minf(nearest,t)
	for y: float in [-half_segment,half_segment]:
		var relative_y := sy-y
		for t: float in _roots(dx*dx+dy*dy+dz*dz,sx*dx+relative_y*dy+sz*dz,sx*sx+relative_y*relative_y+sz*sz-radius*radius):
			if t >= 0.0 and t <= 1.0: nearest = minf(nearest,t)
	return nearest if is_finite(nearest) else -1.0

static func transformed_capsule_entry(start: Vector3, finish: Vector3, shape: CapsuleShape3D, placement: Transform3D) -> float:
	if shape == null or not start.is_finite() or not finish.is_finite() or not placement.is_finite() or placement.basis.determinant() == 0.0: return -1.0
	var inverse := placement.affine_inverse()
	if not inverse.is_finite(): return -1.0
	return capsule_entry(inverse*start,inverse*finish,shape.radius,shape.height)
