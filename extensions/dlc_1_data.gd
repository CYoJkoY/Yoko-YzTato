extends "res://dlcs/dlc_1/dlc_1_data.gd"

const YZTATO_EFFECT_SIGN_RULES: Dictionary = {
    "id": {
        "yztato_gain_stat_when_killed_single_scaling": {
            "before_curse": Sign.NEGATIVE,
            "after_curse": Sign.POSITIVE
        },
        "yztato_upgrade_when_killed_enemies": {
            "before_curse": Sign.NEGATIVE,
            "after_curse": Sign.POSITIVE
        },
        "yztato_special_picked_up_change_stat": {
            "before_curse": Sign.NEGATIVE,
            "after_curse": Sign.POSITIVE
        },
        "yztato_flying_sword": {
            "before_curse": Sign.NEGATIVE,
            "after_curse": Sign.POSITIVE
        }
    },
    "key_hash": {},
    "custom_key_hash": {}
}

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #
func curse_item(
    item_data: ItemParentData,
    player_index: int,
    turn_randomization_off: bool = false,
    min_modifier: float = 0.0
) -> ItemParentData:
    var can_be_cursed: bool = ItemService.can_item_be_cursed(item_data)
    var item_data_to_curse: ItemParentData = item_data

    if can_be_cursed and has_effect_yztato(item_data.effects):
        item_data_to_curse = item_data.duplicate()
        item_data_to_curse.effects = _yztato_set_effect_sign(item_data.effects, "before_curse")

    var cursed_item_data: ItemParentData =.curse_item(
        item_data_to_curse,
        player_index,
        turn_randomization_off,
        min_modifier
    )
    if not can_be_cursed:
        return cursed_item_data

    cursed_item_data.effects = _yztato_set_effect_sign(cursed_item_data.effects, "after_curse")

    return _yztato_curse_item(cursed_item_data, player_index, turn_randomization_off, min_modifier)

# ══════════════════════════════════════════ Custom ══════════════════════════════════════════ #
func _yztato_set_effect_sign(effects: Array, stage: String) -> Array:
    var new_effects: Array = []
    for effect in effects:
        var effect_sign: int = get_effect_sign_yztato(effect, stage, effect.effect_sign)
        if effect_sign == effect.effect_sign:
            new_effects.append(effect)
            continue

        var new_effect: Effect = effect.duplicate()
        new_effect.effect_sign = effect_sign
        new_effects.append(new_effect)

    return new_effects

func _yztato_curse_item(
    cursed_item_data: ItemParentData,
    _player_index: int,
    turn_randomization_off: bool,
    min_modifier: float
) -> ItemParentData:
    if not has_effect_yztato(cursed_item_data.effects):
        return cursed_item_data

    var new_item_data: ItemParentData = cursed_item_data.duplicate()
    var new_effects: Array = []

    for effect in new_item_data.effects:
        if not is_effect_yztato(effect):
            new_effects.append(effect)
            continue

        var effect_modifier: float = _get_cursed_item_effect_modifier(
            turn_randomization_off,
            min_modifier
        )

        var new_effect: Effect = effect.duplicate()

        var id: String = new_effect.get_id()
        var key: int = new_effect.key_hash
        var cskey: int = new_effect.custom_key_hash

        match [id, key, cskey]:
            ["yztato_boomerang_weapon", _, _]:
                new_effect.min_damage_mul = Utils.ncl_curse_effect_value(
                    new_effect.min_damage_mul,
                    effect_modifier
                )
                new_effect.max_damage_mul = Utils.ncl_curse_effect_value(
                    new_effect.max_damage_mul,
                    effect_modifier
                )

            ["yztato_damage_scaling", _, _]:
                var new_scaling_stats: Array = new_effect.scaling_stats.duplicate(true)
                for scaling in new_scaling_stats:
                    scaling[1] = Utils.ncl_curse_effect_value(
                        scaling[1],
                        effect_modifier,
                        {"process_negative": false}
                    )
                new_effect.scaling_stats = new_scaling_stats

            ["yztato_gain_stat_when_killed_single_scaling", _, _]:
                new_effect.scaling_percent = Utils.ncl_curse_effect_value(
                    new_effect.scaling_percent,
                    effect_modifier,
                    {"is_negative": true, "min_num": 1}
                )

            ["yztato_multi_hit", _, _]:
                new_effect.damage_percent = Utils.ncl_curse_effect_value(
                    new_effect.damage_percent,
                    effect_modifier,
                    {"process_negative": false}
                )

            ["yztato_vine_trap", _, _]:
                new_effect.trap_count = Utils.ncl_curse_effect_value(
                    new_effect.trap_count,
                    effect_modifier,
                    {"process_negative": false}
                )
                new_effect.chance = Utils.ncl_curse_effect_value(
                    new_effect.chance,
                    effect_modifier,
                    {"process_negative": false}
                )

            ["yztato_chimera_weapon", _, _]:
                var new_chimera_projectile_stats: Array = new_effect.chimera_projectile_stats.duplicate()
                for i in range(new_chimera_projectile_stats.size()):
                    var stats = new_chimera_projectile_stats[i].duplicate()
                    stats.scaling_stats = stats.scaling_stats.duplicate(true)
                    for scaling in stats.scaling_stats:
                        scaling[1] = Utils.ncl_curse_effect_value(
                            scaling[1],
                            effect_modifier,
                            {"process_negative": false}
                        )
                    new_chimera_projectile_stats[i] = stats
                new_effect.chimera_projectile_stats = new_chimera_projectile_stats

            ["yztato_blood_rage", _, _]:
                new_effect.interval = Utils.ncl_curse_effect_value(
                    new_effect.interval,
                    effect_modifier,
                    {"is_negative": true}
                )
                new_effect.duration = Utils.ncl_curse_effect_value(
                    new_effect.duration,
                    effect_modifier,
                    {"process_negative": false}
                )
                var new_stats_change: Array = new_effect.stats_change.duplicate(true)
                for stat in new_stats_change:
                    stat[1] = Utils.ncl_curse_effect_value(stat[1], effect_modifier, {"step": 1})
                new_effect.stats_change = new_stats_change
                new_effect.stats_change_hashes = Utils.convert_to_hash_array(new_stats_change)

            ["yztato_leave_fire", _, _]:
                new_effect.duration = Utils.ncl_curse_effect_value(
                    new_effect.duration,
                    effect_modifier,
                    {"process_negative": false}
                )
                new_effect.scale = Utils.ncl_curse_effect_value(
                    new_effect.scale,
                    effect_modifier,
                    {"process_negative": false}
                )
                new_effect.text_key += "_CURSED"

            ["yztato_trigger_subeffect_on_specific_stat_over", _, _]:
                new_effect.stat_over_values = new_effect.stat_over_values.duplicate()
                new_effect.sub_effects = new_effect.sub_effects.duplicate()
                for i in range(new_effect.stat_over_values.size()):
                    match new_effect.over_types[i]:
                        0, 5: # Euqal / Equal Multiplier (Small chance unconditionally triggers on cursed)
                            if Utils.get_chance_success(0.95):
                                continue
                            new_effect.stat_over_values[i] = Utils.LARGE_NUMBER
                        1, 3: # Up / Up Equal
                            new_effect.stat_over_values[i] = Utils.ncl_curse_effect_value(
                                new_effect.stat_over_values[i],
                                effect_modifier,
                                {"is_negative": true}
                            )
                        2, 4: # Down / Down Equal
                            new_effect.stat_over_values[i] = Utils.ncl_curse_effect_value(
                                new_effect.stat_over_values[i],
                                effect_modifier,
                                {"process_negative": false}
                            )

                    var temp_item_data: ItemData = ItemData.new()
                    temp_item_data.effects = [new_effect.sub_effects[i]]

                    # Avoid sub effect's stat curse
                    var curse_effect = Effect.new()
                    curse_effect.key = "stat_curse"
                    curse_effect.key_hash = Keys.stat_curse_hash
                    temp_item_data.effects.push_front(curse_effect)

                    temp_item_data = curse_item(
                        temp_item_data,
                        _player_index,
                        turn_randomization_off,
                        min_modifier
                    )

                    new_effect.sub_effects[i] = temp_item_data.effects[1]

            [_, Utils.yztato_heal_on_damage_taken_hash, _], \
            [_, Utils.yztato_random_curse_on_reroll_hash, _]:
                new_effect.value2 = Utils.ncl_curse_effect_value(
                    new_effect.value2,
                    effect_modifier,
                    {"step": 1, "process_negative": false}
                )

            [_, Utils.yztato_one_shot_loot_hash, _]:
                var extra_effect: Effect = Effect.new()
                extra_effect.key = "loot_alien_chance"
                extra_effect.key_hash = Keys.loot_alien_chance_hash
                extra_effect.text_key = "effect_loot_alien_chance"
                extra_effect.value = 50
                new_effects.append(extra_effect)

            [_, _, Utils.yztato_stats_chance_on_level_up_hash]:
                new_effect.value2 = Utils.ncl_curse_effect_value(
                    new_effect.value2,
                    effect_modifier,
                    {"step": 1, "process_negative": false}
                )

        new_effects.append(new_effect)
    new_item_data.effects = new_effects
    return new_item_data

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func has_effect_yztato(effects: Array) -> bool:
    for effect in effects:
        if is_effect_yztato(effect):
            return true
    return false

func is_effect_yztato(effect: Effect) -> bool:
    return (
        effect.get_id().begins_with("yztato")
        or effect.key.begins_with("yztato")
        or effect.custom_key.begins_with("yztato")
    )

func get_effect_sign_yztato(effect: Effect, stage: String, default_sign: int) -> int:
    var rules_by_id: Dictionary = YZTATO_EFFECT_SIGN_RULES["id"]
    var id: String = effect.get_id()
    if rules_by_id.has(id):
        return rules_by_id[id].get(stage, default_sign)

    var rules_by_key_hash: Dictionary = YZTATO_EFFECT_SIGN_RULES["key_hash"]
    var key_hash: int = effect.key_hash
    if rules_by_key_hash.has(key_hash):
        return rules_by_key_hash[key_hash].get(stage, default_sign)

    var rules_by_custom_key_hash: Dictionary = YZTATO_EFFECT_SIGN_RULES["custom_key_hash"]
    var custom_key_hash: int = effect.custom_key_hash
    if rules_by_custom_key_hash.has(custom_key_hash):
        return rules_by_custom_key_hash[custom_key_hash].get(stage, default_sign)

    return default_sign
