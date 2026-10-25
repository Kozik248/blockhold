extends RefCounted
## Simulation-owned contact clock. A hit occurs at the peak of each work cycle.
static func advance(phase: float, delta: float, cycle_seconds: float) -> Dictionary:
	if not is_finite(phase) or phase < 0.0 or phase >= 1.0 or not is_finite(delta) or delta <= 0.0 or not is_finite(cycle_seconds) or cycle_seconds < 0.1: return {"phase":phase,"contacts":0}
	var end := phase+delta/cycle_seconds
	if not is_finite(end): return {"phase":phase,"contacts":0}
	return {"phase":fposmod(end,1.0),"contacts":int(clampf(floorf(end+0.5)-floorf(phase+0.5),0.0,10000.0))}
