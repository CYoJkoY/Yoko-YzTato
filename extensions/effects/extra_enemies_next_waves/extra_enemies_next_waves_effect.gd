extends Effect

export(String) var name: String = ""
export(Resource) var extra_group_data: Resource = null
export(int) var waves: int = 0
export(String) var tracking_key = ""
var tracking_key_hash: int = Keys.empty_hash

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #

func duplicate(subresources := false) -> Resource:
    var duplication =.duplicate(subresources)
    if tracking_key_hash == Keys.empty_hash and tracking_key != "":
        tracking_key_hash = Keys.generate_hash(tracking_key)

    duplication.tracking_key_hash = tracking_key_hash

    return duplication

static func get_id() -> String:
    return "yztato_extra_enemies_next_waves"

func _generate_hashes() -> void:
    ._generate_hashes()
    tracking_key_hash = Keys.generate_hash(tracking_key)

func apply(player_index: int) -> void:
    if key_hash == Keys.empty_hash:
        return

    var effects: Dictionary = RunData.get_player_effects(player_index)
    effects[key_hash].append([
        extra_group_data.resource_path, value, waves, tracking_key_hash, waves, added_by_mutation
    ])

func unapply(player_index: int) -> void:
    if key_hash == Keys.empty_hash:
        return

    var effects: Dictionary = RunData.get_player_effects(player_index)
    var scheduled_effects: Array = effects[key_hash]
    var group_path: String = extra_group_data.resource_path
    var matching_index: int = -1
    for index in scheduled_effects.size():
        var entry: Array = scheduled_effects[index]
        if entry[0] != group_path or entry[1] != value or entry[3] != tracking_key_hash:
            continue
        if entry.size() == 4:
            if matching_index == -1 and entry[2] <= waves:
                matching_index = index
        elif entry[4] == waves and entry[5] == added_by_mutation:
            matching_index = index
            break

    if matching_index == -1:
        return

    scheduled_effects.remove(matching_index)
    var remaining_waves: int = 0
    for entry in scheduled_effects:
        if entry[3] == tracking_key_hash:
            remaining_waves = max(remaining_waves, int(entry[2]))
    RunData.ncl_set_effect_tracking_value(tracking_key_hash, remaining_waves, player_index)

func get_args(_player_index: int) -> Array:
    var args: Array =.get_args(_player_index)
    var str_waves: String = "∞" if waves >= 999 else str(waves)
    var enemy_name: String = tr(name.to_upper())
    var remaining_waves: int = RunData.ncl_get_effect_tracking_value(
        tracking_key_hash,
        _player_index
    )
    var tracking: String = Utils.ncl_create_tracking("TRACKING_REMAINING", remaining_waves, true)

    args.append(str_waves)
    args.append(enemy_name)
    args.append(tracking)

    return args

func serialize() -> Dictionary:
    var serialized =.serialize()
    serialized.name = name
    serialized.extra_group_data = extra_group_data.resource_path
    serialized.waves = waves
    serialized.tracking_key = tracking_key

    return serialized

func deserialize_and_merge(serialized: Dictionary) -> void:
    .deserialize_and_merge(serialized)
    name = serialized.name as String
    extra_group_data = load(serialized.extra_group_data) as Resource
    waves = serialized.waves as int
    tracking_key = serialized.tracking_key as String
    tracking_key_hash = Keys.generate_hash(serialized.tracking_key) as int
