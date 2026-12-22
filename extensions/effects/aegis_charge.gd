extends Reference

var charges: int = 0
var elapsed: float = 0.0
var enabled: bool = false
var max_charges: int = 0
var charge_seconds: float = 10.0
var low_damage_threshold: float = 0.2

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func configure(is_enabled: bool, configured_max_charges: int, configured_charge_seconds: float, configured_low_damage_threshold: float, reset_charges: bool = true) -> void:
    max_charges = max(1, configured_max_charges)
    charge_seconds = max(0.1, configured_charge_seconds)
    low_damage_threshold = clamp(configured_low_damage_threshold, 0.0, 1.0)
    var was_enabled: bool = enabled
    enabled = is_enabled
    if reset_charges or was_enabled != enabled:
        charges = 1 if enabled else 0
        elapsed = 0.0
    else:
        charges = min(charges, max_charges)

func reset(is_enabled: bool) -> void:
    configure(is_enabled, max_charges, charge_seconds, low_damage_threshold, true)

func advance(delta: float) -> void:
    if not enabled or charges >= max_charges:
        return
    elapsed += max(0.0, delta)
    while elapsed >= charge_seconds and charges < max_charges:
        elapsed -= charge_seconds
        charges += 1
    if charges == max_charges:
        elapsed = 0.0

func try_block(damage: int, max_health: int, eligible: bool, lethal_override: bool = false) -> bool:
    if not enabled or charges <= 0 or damage <= 0 or not eligible:
        return false
    if not lethal_override and damage > max_health * low_damage_threshold:
        return false
    charges -= 1
    return true
