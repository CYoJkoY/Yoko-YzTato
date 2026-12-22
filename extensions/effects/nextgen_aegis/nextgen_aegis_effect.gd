extends Effect

export(float, 0.1, 120.0, 0.1) var charge_seconds: float = 10.0
export(float, 0.01, 1.0, 0.01) var low_damage_threshold: float = 0.2

static func get_id() -> String:
    return "yztato_nextgen_aegis"

func apply(player_index: int) -> void:
    if custom_key_hash == Keys.empty_hash:
        return
    .apply(player_index)
    var effects: Dictionary = RunData.get_player_effects(player_index)
    effects[custom_key_hash].append([value, charge_seconds, low_damage_threshold])

func unapply(player_index: int) -> void:
    if custom_key_hash == Keys.empty_hash:
        return
    .unapply(player_index)
    var effects: Dictionary = RunData.get_player_effects(player_index)
    effects[custom_key_hash].erase([value, charge_seconds, low_damage_threshold])

func get_args(_player_index: int) -> Array:
    return [str(value), _format_charge_seconds(), str(int(round(low_damage_threshold * 100.0)))]

func get_args_tool() -> Array:
    return [str(value), _format_charge_seconds(), str(int(round(low_damage_threshold * 100.0)))]

func _format_charge_seconds() -> String:
    var formatted: String = str(stepify(charge_seconds, 0.1))
    return formatted if formatted.find(".") >= 0 else formatted + ".0"

func serialize() -> Dictionary:
    var serialized: Dictionary = .serialize()
    serialized.charge_seconds = charge_seconds
    serialized.low_damage_threshold = low_damage_threshold
    return serialized

func deserialize_and_merge(serialized: Dictionary) -> void:
    .deserialize_and_merge(serialized)
    charge_seconds = float(serialized.get("charge_seconds", 10.0))
    low_damage_threshold = float(serialized.get("low_damage_threshold", 0.2))
