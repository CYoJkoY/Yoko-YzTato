extends "res://singletons/run_data.gd"

var _yztato_stat_check_elapsed: float = 0.0

func _physics_process(delta: float) -> void:
    _yztato_stat_check_elapsed += delta
    if _yztato_stat_check_elapsed < 0.5:
        return
    _yztato_stat_check_elapsed = 0.0
    for player_index in range(players_data.size()):
        yztato_update_stat_subeffects(player_index)

func yztato_update_stat_subeffects(player_index: int) -> void:
    var triggers: Array = get_player_effect(Utils.yztato_trigger_subeffect_on_specific_stat_over_hash, player_index)
    if triggers.empty():
        return
    for trigger in triggers.duplicate():
        trigger.update_subeffects(player_index)

# ══════════════════════════════════════════ Extension ══════════════════════════════════════════ #
func manage_life_steal(weapon_stats: WeaponStats, player_index: int) -> void:
    if _yztato_life_steal(weapon_stats, player_index):
        return

    .manage_life_steal(weapon_stats, player_index)

func update_item_related_effects(player_index: int) -> void:
    _yztato_update_specific_tag_item_bonuses(player_index)
    .update_item_related_effects(player_index)
    yztato_update_stat_subeffects(player_index)

# ══════════════════════════════════════════ Custom ══════════════════════════════════════════ #
func _yztato_life_steal(weapon_stats: WeaponStats, player_index: int) -> bool:
    var life_steal: int = RunData.get_player_effect(Utils.yztato_life_steal_hash, player_index)
    if life_steal == 0:
        return false

    var true_lifesteal: float = max(weapon_stats.damage * (life_steal / 100.0), 1.0)
    if Utils.get_chance_success(weapon_stats.lifesteal):
        emit_signal("lifesteal_effect", true_lifesteal, player_index)

    return true

func _yztato_update_specific_tag_item_bonuses(player_index: int) -> void:
    var effects: Dictionary = get_player_effects(player_index)
    var old_specific_tag_item_bonus: Dictionary = effects[Utils.yztato_old_specific_tag_item_bonus_hash]

    for stat_hash in old_specific_tag_item_bonus:
        assert(stat_hash is int)
        effects[stat_hash] -= old_specific_tag_item_bonus[stat_hash]

    old_specific_tag_item_bonus.clear()

    var specific_tag_effects: Array = effects[Utils.yztato_specific_tag_item_bonus_hash]
    if specific_tag_effects.empty():
        return

    # One pass over the inventory, counting only the tags some effect asks for,
    # instead of building a dictionary of every tag the player owns.
    var specific_tag_item_bonuses: Dictionary = {}
    for effect in specific_tag_effects:
        specific_tag_item_bonuses[effect[2]] = 0
    var items: Array = get_player_items_ref(player_index)
    for item in items:
        for tag in item.tags:
            if specific_tag_item_bonuses.has(tag):
                specific_tag_item_bonuses[tag] += 1

    for effect in specific_tag_effects:
        var tag: String = effect[2]
        var tag_count: int = specific_tag_item_bonuses.get(tag, 0)
        if tag_count == 0:
            continue

        var stat: int = effect[0]
        var stat_value: int = effect[1]
        var nb_scaled: int = effect[3]
        if nb_scaled <= 0:
            continue
        var bonus: int = stat_value * tag_count / nb_scaled
        if bonus == 0:
            continue

        old_specific_tag_item_bonus[stat] = old_specific_tag_item_bonus.get(stat, 0) + bonus
        effects[stat] += bonus
