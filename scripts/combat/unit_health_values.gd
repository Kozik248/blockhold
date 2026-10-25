extends RefCounted
## Finite fractional health arithmetic. No combat timing, actor references or rounding.
const VERSION := 1
static func save_number(value: float) -> Variant:
	if is_finite(value) and value == floorf(value): return int(value)
	return value
static func valid_amount(amount: float) -> bool:
	return is_finite(amount) and amount > 0.0
static func damage(current: float, amount: float) -> float:
	if not valid_amount(amount) or not is_finite(current) or current <= 0.0: return current
	return maxf(0.0,current-amount)
static func healed(current: float, maximum: float, amount: float) -> float:
	if not valid_amount(amount) or not is_finite(current) or not is_finite(maximum) or current <= 0.0 or maximum < current: return current
	return minf(maximum,current+amount)
static func label(value: float) -> String:
	if is_finite(value) and value == floorf(value): return str(int(value))
	if value > 0.0 and value < 0.001: return "<0.001"
	return String.num(value,3).trim_suffix(".0")

static func changed_maximum(current: float, old_maximum: float, new_maximum: float) -> float:
	if not is_finite(current) or current <= 0.0 or not is_finite(old_maximum) or not is_finite(new_maximum) or new_maximum < 1.0 or old_maximum < 1.0 or current > old_maximum or new_maximum == old_maximum: return current
	return clampf(current+new_maximum-old_maximum,1.0,new_maximum)
