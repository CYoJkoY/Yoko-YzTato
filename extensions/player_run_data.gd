extends "res://singletons/player_run_data.gd"

static func init_stats(all_null_values: bool = false) -> Dictionary:
    if (Utils != null):
        var vanilla_stats =.init_stats(all_null_values)

        var new_stats := {
            Keys.trees_hash: 0, # Debug : Only For Assert
            Utils.stat_yztato_suture_hash: 0,
            Utils.stat_yztato_monster_yarn_hash: 0,

        }

        new_stats.merge(vanilla_stats)

        return new_stats;
    else:
        return {}

static func init_effects() -> Dictionary:
    if (Utils != null):
        var vanilla_effects =.init_effects()

        var new_effects := {
            Utils.yztato_destory_weapons_hash: [],
            Utils.yztato_set_stat_hash: [],
            Utils.yztato_life_steal_hash: 0,
            Utils.yztato_melee_erase_bullets_hash: 0,
            Utils.yztato_melee_bounce_bullets_hash: [],
            Utils.yztato_flying_sword_hash: {
                0: - 1,
                1: - 1
            },
            Utils.yztato_blade_storm_hash: 0,
            Utils.yztato_leave_fire_hash: [],
            Utils.yztato_chimera_weapon_hash: [],
            Utils.yztato_explosion_erase_bullets_hash: 0,
            Utils.yztato_upgrade_when_killed_enemies_hash: [],
            Utils.yztato_gain_stat_when_killed_single_scaling_hash: [],
            Utils.yztato_special_picked_up_change_stat_hash: [],
            Utils.yztato_pickup_consumable_spawn_pet_hash: [],
            Utils.yztato_weapon_set_filter_hash: [],
            Utils.yztato_weapon_set_delete_hash: [],
            Utils.yztato_boomerang_weapon_hash: [],
            Utils.yztato_one_shot_loot_hash: 0,
            Utils.yztato_extra_upgrade_hash: [],
            Utils.yztato_blood_rage_hash: [],
            Utils.yztato_multi_hit_hash: [],
            Utils.yztato_vine_trap_hash: [],
            Utils.yztato_stats_chance_on_level_up_hash: [],
            Utils.yztato_heal_on_damage_taken_hash: [],
            Utils.yztato_temp_stats_per_interval_hash: [],
            Utils.yztato_extra_enemies_next_waves_hash: [],
            Utils.yztato_damage_scaling_hash: [],
            Utils.yztato_random_curse_on_reroll_hash: [],
            Utils.yztato_extrusion_attack_hash: 0,
            Utils.yztato_lose_hp_per_second_min_hp_hash: 0,
            Utils.yztato_summon_lightning_hash: [],
            Utils.yztato_old_specific_tag_item_bonus_hash: {},
            Utils.yztato_specific_tag_item_bonus_hash: [],
            Utils.yztato_triggered_subeffects: [],
            Utils.yztato_trigger_subeffect_on_specific_stat_over_hash: [],
            Utils.yztato_projectiles_on_hurt_hash: [],
            Utils.yztato_delayed_death_hash: 0,
            Utils.yztato_bounce_dmg_multiplier_hash: 0,
            Utils.yztato_nextgen_aegis_hash: 0,
            Utils.yztato_nextgen_aegis_config_hash: [],

        }

        new_effects.merge(vanilla_effects)

        return new_effects;
    else:
        return {}
