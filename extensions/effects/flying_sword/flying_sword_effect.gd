extends Effect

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
    var limit: String = str(value) if value > 0 else "-"
    var sword_count: int = int(clamp(RunData.get_player_level(player_index) / 2, 0, 16)) + 1

    return [str(sword_count), limit]

func serialize() -> Dictionary:
    var serialized =.serialize()
    serialized.mode_type = mode_type

    return serialized

func deserialize_and_merge(serialized: Dictionary) -> void:
    .deserialize_and_merge(serialized)
    mode_type = serialized.mode_type as int
