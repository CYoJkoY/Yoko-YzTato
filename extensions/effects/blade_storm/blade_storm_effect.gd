extends Effect

const SWORD_COMBAT = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/sword_combat.gd")
const STAT_PANEL = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/effect_stat_panel.gd")

# ══════════════════════════════════════════ Extension ══════════════════════════════════════════ #
static func get_id() -> String:
    return "yztato_blade_storm"

func get_args(player_index: int) -> Array:
    var weapon_count: int = RunData.get_player_weapons_ref(player_index).size()
    return [
        str(SWORD_COMBAT.storm_radius(weapon_count)),
        STAT_PANEL.format_seconds("%s–%s" % [SWORD_COMBAT.STORM_MIN_PERIOD, SWORD_COMBAT.STORM_MAX_MOVING_PERIOD]),
        STAT_PANEL.format_seconds("%s–%s" % [SWORD_COMBAT.STORM_MIN_PERIOD, SWORD_COMBAT.STORM_MAX_STANDING_PERIOD]),
    ]

func get_text(player_index: int, colored: bool = true) -> String:
    return STAT_PANEL.format_panel(text_key.to_upper(), [
        "YZTATO_STORM_ORBIT_RADIUS", "YZTATO_STORM_MOVING_PERIOD", "YZTATO_STORM_STANDING_PERIOD",
    ], get_args(player_index), colored)
