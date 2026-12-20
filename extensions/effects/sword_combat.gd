extends Reference

const SWORD_MAX_COUNT: int = 17
const SWORD_MIN_RANGE: int = 300
const SWORD_RANGE_BONUS: int = 150
const SWORD_COOLDOWN_MULTIPLIER: float = 2.5
const SWORD_PIERCING: int = 99
const SWORD_PIERCING_DAMAGE_REDUCTION: float = 0.0

const STORM_MIN_PERIOD: float = 0.1
const STORM_MAX_MOVING_PERIOD: float = 6.0
const STORM_MAX_STANDING_PERIOD: float = 0.3
const STORM_BASE_RADIUS: int = 100

static func sword_count(player_level: int) -> int:
    return int(clamp(player_level / 2, 0, SWORD_MAX_COUNT - 1)) + 1

static func sword_range(weapon_range: int) -> int:
    return int(max(SWORD_MIN_RANGE, weapon_range + SWORD_RANGE_BONUS))

static func sword_cooldown(weapon_cooldown: float) -> float:
    return weapon_cooldown * SWORD_COOLDOWN_MULTIPLIER

static func storm_radius(weapon_count: int) -> int:
    return STORM_BASE_RADIUS + int(max(0, weapon_count - 6)) * 10
