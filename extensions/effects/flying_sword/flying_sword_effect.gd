extends Effect

const SWORD_COMBAT = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/sword_combat.gd")
const STAT_PANEL = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/effect_stat_panel.gd")

enum ModeType {
    Qi,
    ImmortalSword,
}

export(ModeType) var mode_type = ModeType.Qi

# ══════════════════════════════════════════ Extension ══════════════════════════════════════════ #
static func get_id() -> String:
    return "yztato_flying_sword"

func apply(player_index: int) -> void:
    if key_hash == Keys.empty_hash:
        return

    var effects: Dictionary = RunData.get_player_effects(player_index)
    effects[key_hash][mode_type] = value

func unapply(player_index: int) -> void:
    if key_hash == Keys.empty_hash:
        return

    var effects: Dictionary = RunData.get_player_effects(player_index)
    effects[key_hash][mode_type] = -1

func get_args(player_index: int) -> Array:
    if mode_type == ModeType.Qi:
        var limit: String = tr("YZTATO_WEAPON_DAMAGE_LIMIT").format([str(value)]) if value > 0 else ""
        return [limit]

    var sword_count: int = SWORD_COMBAT.sword_count(RunData.get_player_level(player_index))
    var flight_range: String = "≥" + str(SWORD_COMBAT.SWORD_MIN_RANGE)
    var cooldown: String = "—"
    for weapon in RunData.get_player_weapons_ref(player_index):
        if weapon is WeaponData and weapon.type == WeaponData.Type.MELEE:
            var weapon_stats: WeaponStats = weapon.get_current_stats(player_index)
            if weapon_stats.damage <= value:
                continue
            flight_range = str(SWORD_COMBAT.sword_range(weapon_stats.max_range))
            var seconds: float = SWORD_COMBAT.sword_cooldown(weapon_stats.cooldown) / 60.0
            cooldown = STAT_PANEL.format_seconds(str(stepify(seconds, 0.001 if seconds < 0.2 else 0.01)))
            break

    var piercing: String = str(SWORD_COMBAT.SWORD_PIERCING)
    if SWORD_COMBAT.SWORD_PIERCING_DAMAGE_REDUCTION == 0.0:
        piercing = Text.text("YZTATO_SWORD_PIERCING_VALUE", [piercing])
    var args: Array = [
        "%s / %s" % [sword_count, SWORD_COMBAT.SWORD_MAX_COUNT],
        cooldown,
        flight_range,
        piercing,
    ]
    if value > 0:
        args.append("> " + str(value))
    return args

func get_text(player_index: int, colored: bool = true) -> String:
    if mode_type == ModeType.Qi:
        return .get_text(player_index, colored)

    var label_keys: Array = ["YZTATO_SWORDS_PER_VOLLEY", "COOLDOWN", "STAT_RANGE", "PIERCING"]
    if value > 0:
        label_keys.append("YZTATO_SWORD_DAMAGE_REQUIRED")
    return STAT_PANEL.format_panel(text_key.to_upper(), label_keys, get_args(player_index), colored)

func serialize() -> Dictionary:
    var serialized =.serialize()
    serialized.mode_type = mode_type

    return serialized

func deserialize_and_merge(serialized: Dictionary) -> void:
    .deserialize_and_merge(serialized)
    mode_type = serialized.mode_type as int
