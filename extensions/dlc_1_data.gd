extends "res://dlcs/dlc_1/dlc_1_data.gd"

var YZTATO_EFFECT_RULES: Dictionary = {
    "id": {
        "yztato_gain_stat_when_killed_single_scaling": {
            "before_curse": Sign.NEGATIVE,
            "after_curse": Sign.POSITIVE,
            "curse": {
                "scaling_percent": {"is_negative": true, "min_num": 1}
            }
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
        },
        "yztato_boomerang_weapon": {
            "curse": {
                "min_damage_mul": {},
                "max_damage_mul": {}
            }
        },
        "yztato_damage_scaling": {"custom_curse": "damage_scaling"},
        "yztato_multi_hit": {
            "curse": {
                "damage_percent": {"process_negative": false}
            }
        },
        "yztato_vine_trap": {
            "curse": {
                "trap_count": {"process_negative": false},
                "chance": {"process_negative": false}
            }
        },
        "yztato_chimera_weapon": {"custom_curse": "chimera_weapon"},
        "yztato_blood_rage": {
            "curse": {
                "interval": {"is_negative": true},
                "duration": {"process_negative": false}
            },
            "custom_curse": "blood_rage"
        },
        "yztato_nextgen_aegis": {
            "before_curse": Sign.NEGATIVE,
            "after_curse": Sign.POSITIVE,
            "curse": {
                "charge_seconds": {"step": 0.1, "min_num": 1.0},
                "low_damage_threshold": {"is_negative": true, "step": 0.01, "min_num": 0.01, "max_num": 1.0}
            }
        },
        "yztato_leave_fire": {
            "curse": {
                "duration": {"process_negative": false},
                "scale": {"process_negative": false}
            },
            "custom_curse": "leave_fire"
        },
        "yztato_trigger_subeffect_on_specific_stat_over": {"custom_curse": "stat_thresholds"}
    },
    "key_hash": {
        Utils.yztato_heal_on_damage_taken_hash: {
            "curse": {
                "value2": {"step": 1, "process_negative": false}
            }
        },
        Utils.yztato_random_curse_on_reroll_hash: {
            "curse": {
                "value2": {"step": 1, "process_negative": false}
            }
        },
        Utils.yztato_one_shot_loot_hash: {"custom_curse": "one_shot_loot"}
    },
    "custom_key_hash": {
        Utils.yztato_stats_chance_on_level_up_hash: {
            "curse": {
                "value2": {"step": 1, "process_negative": false}
            }
        }
    }
}

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #
func curse_item(
    item_data: ItemParentData,
    player_index: int,
    turn_randomization_off: bool = false,
    min_modifier: float = 0.0
) -> ItemParentData:
    var can_be_cursed: bool = ItemService.can_item_be_cursed(item_data)
    if not can_be_cursed:
        return .curse_item(item_data, player_index, turn_randomization_off, min_modifier)

    var has_yztato_effect: bool = has_effect_yztato(item_data.effects)
    var item_data_to_curse: ItemParentData = item_data
    if has_yztato_effect:
        item_data_to_curse = item_data.duplicate()
        item_data_to_curse.effects = _yztato_set_effect_sign(item_data.effects, "before_curse")

    var cursed_item_data: ItemParentData = .curse_item(
        item_data_to_curse,
        player_index,
        turn_randomization_off,
        min_modifier
    )
    if not has_yztato_effect:
        return cursed_item_data

    cursed_item_data.effects = _yztato_set_effect_sign(cursed_item_data.effects, "after_curse")
    return _yztato_curse_item(cursed_item_data, player_index, turn_randomization_off, min_modifier)

# ══════════════════════════════════════════ Custom ══════════════════════════════════════════ #
func _yztato_set_effect_sign(effects: Array, stage: String) -> Array:
    var updated_effects: Array = []
    for effect in effects:
        var effect_sign: int = get_effect_sign_yztato(effect, stage, effect.effect_sign)
        if effect_sign == effect.effect_sign:
            updated_effects.append(effect)
            continue

        var updated_effect: Effect = effect.duplicate()
        updated_effect.effect_sign = effect_sign
        updated_effects.append(updated_effect)

    return updated_effects

func _yztato_curse_item(
    cursed_item_data: ItemParentData,
    player_index: int,
    turn_randomization_off: bool,
    min_modifier: float
) -> ItemParentData:
    var updated_item_data: ItemParentData = cursed_item_data.duplicate()
    var updated_effects: Array = []

    for effect in cursed_item_data.effects:
        if not is_effect_yztato(effect):
            updated_effects.append(effect)
            continue

        var effect_modifier: float = _get_cursed_item_effect_modifier(
            turn_randomization_off,
            min_modifier
        )
        var updated_effect: Effect = effect.duplicate()
        var effect_rules: Dictionary = get_effect_rule_yztato(effect)
        _apply_yztato_curse_rules(
            updated_effect,
            effect_rules.get("curse", {}),
            effect_modifier
        )
        _apply_yztato_custom_curse(
            updated_effect,
            effect_rules.get("custom_curse", ""),
            effect_modifier,
            updated_effects,
            player_index,
            turn_randomization_off,
            min_modifier
        )
        updated_effects.append(updated_effect)

    updated_item_data.effects = updated_effects
    return updated_item_data

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func _apply_yztato_curse_rules(
    effect: Effect,
    curse_rules: Dictionary,
    effect_modifier: float
) -> void:
    for field in curse_rules:
        var current_value = effect.get(field)
        var cursed_value: float = Utils.ncl_curse_effect_value(
            float(current_value),
            effect_modifier,
            curse_rules[field]
        )
        if typeof(current_value) == TYPE_INT:
            effect.set(field, int(cursed_value))
        else:
            effect.set(field, cursed_value)

func _apply_yztato_custom_curse(
    effect: Effect,
    custom_curse: String,
    effect_modifier: float,
    updated_effects: Array,
    player_index: int,
    turn_randomization_off: bool,
    min_modifier: float
) -> void:
    match custom_curse:
        "damage_scaling":
            effect.scaling_stats = _yztato_curse_scaling_stats(
                effect.scaling_stats,
                effect_modifier,
                {"process_negative": false}
            )

        "chimera_weapon":
            effect.chimera_projectile_stats = _yztato_curse_chimera_stats(
                effect.chimera_projectile_stats,
                effect_modifier
            )

        "blood_rage":
            effect.stats_change = _yztato_curse_stats_change(effect.stats_change, effect_modifier)
            effect.stats_change_hashes = Utils.convert_to_hash_array(effect.stats_change)

        "leave_fire":
            effect.text_key += "_CURSED"

        "stat_thresholds":
            _yztato_curse_stat_thresholds(
                effect,
                effect_modifier,
                player_index,
                turn_randomization_off,
                min_modifier
            )

        "one_shot_loot":
            var extra_effect: Effect = Effect.new()
            extra_effect.key = "loot_alien_chance"
            extra_effect.key_hash = Keys.loot_alien_chance_hash
            extra_effect.text_key = "effect_loot_alien_chance"
            extra_effect.value = 50
            updated_effects.append(extra_effect)

func _yztato_curse_scaling_stats(scaling_stats: Array, effect_modifier: float, options: Dictionary) -> Array:
    var updated_scaling_stats: Array = scaling_stats.duplicate(true)
    for scaling in updated_scaling_stats:
        scaling[1] = Utils.ncl_curse_effect_value(scaling[1], effect_modifier, options)
    return updated_scaling_stats

func _yztato_curse_chimera_stats(projectile_stats: Array, effect_modifier: float) -> Array:
    var updated_projectile_stats: Array = projectile_stats.duplicate()
    for index in range(updated_projectile_stats.size()):
        var projectile_stat = updated_projectile_stats[index].duplicate()
        projectile_stat.scaling_stats = _yztato_curse_scaling_stats(
            projectile_stat.scaling_stats,
            effect_modifier,
            {"process_negative": false}
        )
        updated_projectile_stats[index] = projectile_stat
    return updated_projectile_stats

func _yztato_curse_stats_change(stats_change: Array, effect_modifier: float) -> Array:
    var updated_stats_change: Array = stats_change.duplicate(true)
    for stat in updated_stats_change:
        stat[1] = Utils.ncl_curse_effect_value(stat[1], effect_modifier, {"step": 1})
    return updated_stats_change

func _yztato_curse_stat_thresholds(
    effect: Effect,
    effect_modifier: float,
    player_index: int,
    turn_randomization_off: bool,
    min_modifier: float
) -> void:
    effect.stat_over_values = effect.stat_over_values.duplicate()
    effect.sub_effects = effect.sub_effects.duplicate()
    for index in range(effect.stat_over_values.size()):
        match effect.over_types[index]:
            0, 5: # Equal / Equal Multiplier: rare unconditional trigger while cursed.
                if Utils.get_chance_success(0.95):
                    continue
                effect.stat_over_values[index] = Utils.LARGE_NUMBER
            1, 3: # Up / Up Equal
                effect.stat_over_values[index] = Utils.ncl_curse_effect_value(
                    effect.stat_over_values[index],
                    effect_modifier,
                    {"is_negative": true}
                )
            2, 4: # Down / Down Equal
                effect.stat_over_values[index] = Utils.ncl_curse_effect_value(
                    effect.stat_over_values[index],
                    effect_modifier,
                    {"process_negative": false}
                )

        var temporary_item_data: ItemData = ItemData.new()
        temporary_item_data.effects = [effect.sub_effects[index]]

        # Add stat curse first so the nested effect itself avoids stat curse processing.
        var stat_curse_effect: Effect = Effect.new()
        stat_curse_effect.key = "stat_curse"
        stat_curse_effect.key_hash = Keys.stat_curse_hash
        temporary_item_data.effects.push_front(stat_curse_effect)
        temporary_item_data = curse_item(
            temporary_item_data,
            player_index,
            turn_randomization_off,
            min_modifier
        )
        effect.sub_effects[index] = temporary_item_data.effects[1]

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

func get_effect_rule_yztato(effect: Effect) -> Dictionary:
    var effect_id: String = effect.get_id()
    var rules_by_id: Dictionary = YZTATO_EFFECT_RULES["id"]
    if rules_by_id.has(effect_id):
        return rules_by_id[effect_id]

    var rules_by_key_hash: Dictionary = YZTATO_EFFECT_RULES["key_hash"]
    if rules_by_key_hash.has(effect.key_hash):
        return rules_by_key_hash[effect.key_hash]

    var rules_by_custom_key_hash: Dictionary = YZTATO_EFFECT_RULES["custom_key_hash"]
    if rules_by_custom_key_hash.has(effect.custom_key_hash):
        return rules_by_custom_key_hash[effect.custom_key_hash]

    return {}

func get_effect_sign_yztato(effect: Effect, stage: String, default_sign: int) -> int:
    return get_effect_rule_yztato(effect).get(stage, default_sign)
