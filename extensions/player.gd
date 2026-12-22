extends "res://entities/units/player/player.gd"

const YZTATO_SWORD_COMBAT = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/sword_combat.gd")
const YZTATO_AEGIS_CHARGE = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/aegis_charge.gd")

var yztato_aegis = YZTATO_AEGIS_CHARGE.new()
var _yztato_aegis_eligible: bool = false
var _yztato_aegis_wave_in_progress: bool = false

# ══════════════════════════════════════════ Variables ══════════════════════════════════════════ #
var blood_rage_effects: Array = []
var blood_rage_timeout: int = 0
onready var _blood_rage_screen: ColorRect = null
onready var _blood_rage_particles: CPUParticles2D = null

var _last_damage_taken: int = 0

var consumables_picked_up_last_wave: int = 0
var consumables_picked_up_this_wave: int = 0

var _is_dying: bool = false
var _death_delay: float = 0.0
var _death_delay_duration: float = 0.0
var _pending_die_args: Entity.DieArgs = null
var _death_blink_phase: float = 0.0

var _yztato_blade_storm_initialized: bool = false
var _yztato_blade_storm_angle_offset: float = 0.0
var _yztato_blade_storm_enabled: bool = false
var _yztato_blade_storm_attack_speed: float = 0.0
var _yztato_blade_storm_refresh_timer: float = 0.0
var _yztato_blade_storm_weapon_count: int = -1
var _yztato_blade_storm_duration: float = 0.0
var _yztato_blade_storm_radius: float = YZTATO_SWORD_COMBAT.STORM_BASE_RADIUS
var _yztato_blade_storm_angle_step: float = TAU
var _yztato_blade_storm_standing: bool = false
# Each entry is [remaining_seconds, stats_change]. Several blood rage triggers
# can overlap, so every one keeps its own expiry instead of sharing a timer.
var _yztato_blood_rage_timeouts: Array = []

# ══════════════════════════════════════════ Extension ══════════════════════════════════════════ #
func _ready() -> void:
    _yztato_blood_rage_ready()
    _yztato_chal_ready()
    _yztato_aegis_configure(true)
    _yztato_aegis_wave_in_progress = RunData.wave_in_progress

func _process(delta: float) -> void:
    _yztato_delayed_death_process(delta)
    _yztato_update_blood_rage_timeouts(delta)

func _physics_process(delta: float) -> void:
    _yztato_calculate_blade_storm_attack_speed(delta)
    _yztato_aegis_charge(delta)

func get_damage_value(dmg_value: int, from_player_index: int, armor_applied: bool = true, dodgeable: bool = true, is_crit: bool = false, hitbox: Hitbox = null, is_burning: bool = false) -> Unit.GetDamageValueResult:
    var result = .get_damage_value(dmg_value, from_player_index, armor_applied, dodgeable, is_crit, hitbox, is_burning)
    return _yztato_aegis_damage(result)

func on_lifesteal_effect(value: int) -> void:
    var life_steal: int = RunData.get_player_effect(Utils.yztato_life_steal_hash, player_index)
    if life_steal != 0:
        on_healing_effect(value)
        return

    .on_lifesteal_effect(value)

func take_damage(value: int, args: TakeDamageArgs) -> Array:
    var previous_eligible: bool = _yztato_aegis_eligible
    _yztato_aegis_eligible = args.dodgeable and args.from != self and not args.is_burning and (args.from_player_index < 0 or args.from_player_index == RunData.DUMMY_PLAYER_INDEX)
    var result: Array =.take_damage(value, args)
    _yztato_aegis_eligible = previous_eligible
    if result.size() < 2 or result[1] <= 0:
        return result

    _yztato_heal_on_damage_taken(result)
    _yztato_temp_stats_per_interval_reset_on_hit(result)
    _yztato_projectiles_on_hurt(result)

    return result

func die(args := Utils.default_die_args) -> void:
    if _is_dying:
        return

    var delay: int = _yztato_delayed_death()
    if delay >= 0:
        _yztato_start_delayed_death(delay, args)
        return

    .die(args)

func heal(value: int, is_from_torture: bool = false) -> int:
    var healed: int =.heal(value, is_from_torture)
    if _is_dying and current_stats.health > 0 and not dead:
        _yztato_cancel_delayed_death()

    return healed

func _on_LoseHealthTimer_timeout() -> void:
    if _yztato_lose_hp_per_second_min_hp():
        return

    ._on_LoseHealthTimer_timeout()

func _on_OneSecondTimer_timeout() -> void:
    ._on_OneSecondTimer_timeout()
    _yztato_temp_stats_per_interval()

func on_consumable_picked_up(consumable_data: ConsumableData) -> void:
    .on_consumable_picked_up(consumable_data)
    _yztato_chal_on_consumable_picked_up()

# ══════════════════════════════════════════ Custom ══════════════════════════════════════════ #
func _yztato_aegis_charge(delta: float) -> void:
    var has_aegis: bool = RunData.get_player_effect_bool(Utils.yztato_nextgen_aegis_hash, player_index)
    _yztato_aegis_configure(false)
    if has_aegis != yztato_aegis.enabled:
        yztato_aegis.reset(has_aegis)
    if RunData.wave_in_progress and not _yztato_aegis_wave_in_progress:
        yztato_aegis.reset(has_aegis)
    _yztato_aegis_wave_in_progress = RunData.wave_in_progress
    if RunData.wave_in_progress and not dead and not cleaning_up:
        yztato_aegis.advance(delta)

func _yztato_aegis_damage(result: Unit.GetDamageValueResult) -> Unit.GetDamageValueResult:
    if result.value <= 0 or not yztato_aegis.enabled or not _yztato_aegis_eligible:
        return result

    var lethal_health: int = RunData.get_player_gold(player_index) if uses_materials_as_health() else current_stats.health
    var lethal_override: bool = (
        result.value >= lethal_health
        or RunData.get_player_effect_bool(Keys.die_in_one_hit_hash, player_index)
    )
    if yztato_aegis.try_block(result.value, max_stats.health, _yztato_aegis_eligible, lethal_override):
        result.value = 0
        result.protected = true
    return result

func _yztato_aegis_configure(reset_charges: bool) -> void:
    var configurations: Array = RunData.get_player_effect(Utils.yztato_nextgen_aegis_config_hash, player_index)
    if configurations.empty():
        yztato_aegis.configure(
            RunData.get_player_effect_bool(Utils.yztato_nextgen_aegis_hash, player_index),
            1,
            10.0,
            0.2,
            reset_charges
        )
        return

    var configuration: Array = configurations[configurations.size() - 1]
    yztato_aegis.configure(
        RunData.get_player_effect_bool(Utils.yztato_nextgen_aegis_hash, player_index),
        int(configuration[0]),
        float(configuration[1]),
        float(configuration[2]),
        reset_charges
    )

func _yztato_calculate_blade_storm_attack_speed(delta: float) -> void:
    if dead:
        return

    var weapon_count: int = current_weapons.size()
    var is_standing: bool = _current_movement == Vector2.ZERO
    _yztato_blade_storm_refresh_timer -= delta
    if (
        _yztato_blade_storm_refresh_timer <= 0.0
        or weapon_count != _yztato_blade_storm_weapon_count
        or is_standing != _yztato_blade_storm_standing
    ):
        _yztato_blade_storm_refresh_timer = 0.25
        _yztato_blade_storm_weapon_count = weapon_count
        _yztato_blade_storm_standing = is_standing
        _yztato_blade_storm_enabled = RunData.get_player_effect_bool(
            Utils.yztato_blade_storm_hash,
            player_index
        )
        if _yztato_blade_storm_enabled:
            _yztato_blade_storm_attack_speed = Utils.get_stat(
                Keys.stat_attack_speed_hash,
                player_index
            )
            _yztato_blade_storm_angle_step = TAU / float(max(1, weapon_count))
            _yztato_blade_storm_radius = YZTATO_SWORD_COMBAT.storm_radius(weapon_count)
            _yztato_blade_storm_duration = _yztato_get_blade_storm_duration(weapon_count)

    if not _yztato_blade_storm_enabled:
        return

    if weapon_count <= 0:
        return

    # Health, weapon count and attack speed only change the spin speed, which is
    # recomputed every 0.25 s above instead of on every physics frame.
    var angle_delta: float = delta / _yztato_blade_storm_duration * TAU
    _yztato_blade_storm_angle_offset += angle_delta
    if _yztato_blade_storm_angle_offset >= TAU:
        _yztato_blade_storm_angle_offset = fmod(_yztato_blade_storm_angle_offset, TAU)
    var just_wrapped: bool = _yztato_blade_storm_angle_offset < angle_delta
    var angle_step: float = _yztato_blade_storm_angle_step
    var radius: float = _yztato_blade_storm_radius
    for i in range(weapon_count):
        var weapon: Weapon = current_weapons[i]
        if not is_instance_valid(weapon):
            continue
        var weapon_angle: float = _yztato_blade_storm_angle_offset + i * angle_step
        var outward: Vector2 = Vector2(cos(weapon_angle), sin(weapon_angle))
        var outward_angle: float = outward.angle()
        weapon.call("_yztato_set_blade_storm_angle", outward_angle)
        weapon.global_position = global_position + outward * radius
        weapon.global_rotation = outward_angle
        if weapon.sprite:
            weapon.sprite.global_rotation = outward_angle
            weapon.sprite.flip_v = abs(outward_angle) > PI * 0.5
        if just_wrapped and weapon._hitbox:
            weapon.disable_hitbox()
            weapon.enable_hitbox()
            weapon._hitbox.set_knockback(
                outward,
                weapon.current_stats.knockback,
                player_index
            )

func _yztato_get_blade_storm_duration(weapon_count: int) -> float:
    if weapon_count <= 0:
        return 3.0

    var BASE_STORM_DURATION: float = 3.0

    # Weapon Count Factor
    var weapon_multiplier: float = 6.0 / float(weapon_count)
    weapon_multiplier = clamp(weapon_multiplier, 0.25, 4.0)

    # Current Health Factor
    var health_ratio: float = clamp(
        float(current_stats.health) / float(max(1, max_stats.health)),
        0.0,
        1.0
    )
    var health_multiplier: float = pow(health_ratio, -0.35)

    # Attack Speed Factor
    var attack_speed_multiplier: float = max(0.5, 1.0 + _yztato_blade_storm_attack_speed / 100.0)
    attack_speed_multiplier = clamp(attack_speed_multiplier, 0.5, 5.0)

    # Final Calculation
    var speed_rpm: float = (
        (1.0 / BASE_STORM_DURATION)
        * health_multiplier
        * weapon_multiplier
        * attack_speed_multiplier
    )
    var storm_duration: float = 1.0 / speed_rpm

    var is_standing: bool = (_current_movement == Vector2.ZERO)
    var max_period: float = YZTATO_SWORD_COMBAT.STORM_MAX_STANDING_PERIOD if is_standing else YZTATO_SWORD_COMBAT.STORM_MAX_MOVING_PERIOD
    return clamp(storm_duration, YZTATO_SWORD_COMBAT.STORM_MIN_PERIOD, max_period)

func _yztato_blood_rage_ready() -> void:
    blood_rage_effects = RunData.get_player_effect(Utils.yztato_blood_rage_hash, player_index)

    if not has_node("BloodRageScreen"):
        _blood_rage_screen = ColorRect.new()
        _blood_rage_screen.name = "BloodRageScreen"
        _blood_rage_screen.set_script(preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/blood_rage/blood_rage_screen.gd"))
        add_child(_blood_rage_screen)
    else:
        _blood_rage_screen = $BloodRageScreen

    if not has_node("BloodRageParticles"):
        var particles_scene = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/blood_rage/blood_rage_particles.tscn")
        _blood_rage_particles = particles_scene.instance()
        _blood_rage_particles.name = "BloodRageParticles"
        add_child(_blood_rage_particles)
    else:
        _blood_rage_particles = $BloodRageParticles

    if _blood_rage_screen:
        _blood_rage_screen.visible = false
    if _blood_rage_particles:
        _blood_rage_particles.emitting = false

    if not blood_rage_effects.empty():
        for i in blood_rage_effects.size():
            var effect = blood_rage_effects[i]
            var blood_rage_timer: Timer = Timer.new()
            blood_rage_timer.one_shot = false
            blood_rage_timer.autostart = false
            add_child(blood_rage_timer)
            blood_rage_timer.connect("timeout", self, "yz_on_blood_rage_timer_timeout")
            blood_rage_timer.wait_time = effect[0]
            blood_rage_timer.start()

func _yztato_temp_stats_per_interval() -> void:
    var effect: Array = RunData.get_player_effect(Keys.temp_stats_per_interval_hash, player_index)
    for sub_effect in effect:
        var stat_key_hash: int = sub_effect[0]
        if stat_key_hash != Keys.hit_protection_hash:
            continue

        var interval: int = sub_effect[2]
        if interval <= 0 or _one_second_timeouts % interval != 0:
            continue

        var stat_value: int = sub_effect[1]
        _hit_protection += stat_value

func _yztato_temp_stats_per_interval_reset_on_hit(result: Array) -> void:
    var damage_taken_bool: bool = result[1] > 0
    if not damage_taken_bool:
        return

    for stat in _remove_temp_stats_on_hit:
        if stat != Keys.hit_protection_hash:
            continue
        _hit_protection -= _remove_temp_stats_on_hit[stat]

func _yztato_heal_on_damage_taken(result: Array) -> void:
    var heal_on_damage_taken: Array = RunData.get_player_effect(
        Utils.yztato_heal_on_damage_taken_hash,
        player_index
    )
    _last_damage_taken = result[1]
    for effect in heal_on_damage_taken:
        var tracking_key_hash: int = effect[0]
        var chance: float = effect[1] / 100.0
        var percent: float = effect[2] / 100.0
        if Utils.get_chance_success(chance):
            var last_damage: int = _last_damage_taken
            var heal_amount: int = int(max(1, last_damage * percent))
            if heal_amount > 0:
                on_healing_effect(heal_amount, tracking_key_hash)

func _yztato_projectiles_on_hurt(result: Array) -> void:
    var hurt_bool: bool = result[1] > 0
    if not hurt_bool:
        return

    var projs_on_hurt: Array = RunData.get_player_effect(
        Utils.yztato_projectiles_on_hurt_hash,
        player_index
    )
    var entity_spawner: EntitySpawner = Utils.get_scene_node()._entity_spawner
    for proj in projs_on_hurt:
        var stats_caches: RangedWeaponStats = null
        var auto_target_enemy: bool = proj[3]
        var from: Node = self
        var _spawn_projectile_args: WeaponServiceSpawnProjectileArgs = WeaponServiceSpawnProjectileArgs.new()
        _spawn_projectile_args.damage_tracking_key_hash = proj[4]
        _spawn_projectile_args.from_player_index = player_index
        for _i in range(proj[1]):
            var stats: RangedWeaponStats = null
            if stats_caches != null:
                stats = stats_caches
            else:
                stats = WeaponService.init_ranged_stats(proj[2], player_index, true)
                stats_caches = stats
            WeaponService.manage_special_spawn_projectile(
                self,
                stats,
                rand_range(-PI, PI),
                auto_target_enemy,
                entity_spawner,
                from,
                _spawn_projectile_args
            )

func _yztato_chal_ready() -> void:
    var player_data = RunData.players_data[player_index]
    consumables_picked_up_last_wave = player_data.consumables_picked_up_this_run

    if RunData.current_wave >= 20 and \
    RunData.get_player_character(player_index).my_id == "character_multitasker":
        ChallengeService.try_complete_challenge(
            Utils.chal_more_than_enough_hash,
            RunData.get_free_weapon_slots(player_index)
        )

func _yztato_chal_on_consumable_picked_up() -> void:
    var player_data = RunData.players_data[player_index]
    consumables_picked_up_this_wave = (
        player_data.consumables_picked_up_this_run
        - consumables_picked_up_last_wave
    )
    ChallengeService.try_complete_challenge(
        Utils.chal_only_in_hash,
        consumables_picked_up_this_wave
    )

func _yztato_lose_hp_per_second_min_hp() -> bool:
    var lose_hp_per_second_min_hp: int = RunData.get_player_effect(
        Utils.yztato_lose_hp_per_second_min_hp_hash,
        player_index
    )
    if lose_hp_per_second_min_hp <= 0:
        return false

    _take_damage_args.dodgeable = false
    _take_damage_args.armor_applied = false
    _take_damage_args.bypass_invincibility = true
    _take_damage_args.from = self

    var lose_hp_per_second: int = RunData.get_player_effect(
        Keys.lose_hp_per_second_hash,
        player_index
    )
    if current_stats.health - lose_hp_per_second <= lose_hp_per_second_min_hp:
        lose_hp_per_second = current_stats.health - lose_hp_per_second_min_hp

    if lose_hp_per_second > 0:
        take_damage(lose_hp_per_second, _take_damage_args)
    elif lose_hp_per_second < 0:
        on_healing_effect(-lose_hp_per_second)

    return true

func _yztato_delayed_death() -> int:
    if dead:
        return -1

    var delay: int = RunData.get_player_effect(Utils.yztato_delayed_death_hash, player_index)
    if delay <= 0:
        delay = -1

    return delay

func _yztato_start_delayed_death(delay: int, args: Entity.DieArgs) -> void:
    _is_dying = true
    _death_delay = 0.0
    _death_delay_duration = delay
    _pending_die_args = args
    set_process(true)

func _yztato_delayed_death_process(delta: float) -> void:
    if _death_delay_duration <= 0.0:
        return

    _death_delay += delta
    _death_blink_phase += delta

    var progress: float = clamp(_death_delay / _death_delay_duration, 0.0, 1.0)
    var frequency: float = lerp(4.0, 12.0, progress)
    var blink: float = sin(_death_blink_phase * frequency * TAU)
    if blink > 0.0:
        var intensity: float = lerp(0.2, 0.6, progress) * blink
        modulate = Color(1.0 + intensity, 1.0 - intensity * 0.7, 1.0 - intensity * 0.7, 1.0)
    else:
        modulate = Color(1, 1, 1, 1)

    if _death_delay < _death_delay_duration:
        return

    _yztato_finish_delayed_death()

func _yztato_finish_delayed_death() -> void:
    _is_dying = false
    _death_delay = 0.0
    _death_delay_duration = 0.0
    set_process(false)
    modulate = Color(1, 1, 1, 1)
    if is_queued_for_deletion() or cleaning_up or dead:
        return

    if current_stats.health > 0:
        return

    var args: Entity.DieArgs = _pending_die_args
    _pending_die_args = null
    .die(args)

func _yztato_cancel_delayed_death() -> void:
    _is_dying = false
    _death_delay = 0.0
    _death_delay_duration = 0.0
    _pending_die_args = null
    set_process(false)
    modulate = Color(1, 1, 1, 1)

# ══════════════════════════════════════════ Method ══════════════════════════════════════════ #
func yz_on_enemy_killed_reset_blood_rage() -> void:
    if blood_rage_effects.empty():
        return

    for effect in blood_rage_effects:
        yz_trigger_blood_rage(effect[2], effect[1])

func yz_trigger_blood_rage(stats_change: Array, duration: float) -> void:
    if _blood_rage_screen:
        _blood_rage_screen.start_blood_rage(0.4)
    if _blood_rage_particles:
        _blood_rage_particles.global_position = global_position
        _blood_rage_particles.restart()

    for stat_change in stats_change:
        if stat_change[1] != 0:
            TempStats.add_stat(stat_change[0], stat_change[1], player_index)

    # No timer node and no signal connection per trigger: the existing player
    # process loop drains the due entries.
    _yztato_blood_rage_timeouts.append([duration, stats_change])

func _yztato_update_blood_rage_timeouts(delta: float) -> void:
    var index: int = _yztato_blood_rage_timeouts.size() - 1
    while index >= 0:
        var timeout: Array = _yztato_blood_rage_timeouts[index]
        timeout[0] -= delta
        if timeout[0] <= 0.0:
            _yztato_blood_rage_timeouts.remove(index)
            yz_on_blood_rage_timeout(timeout[1])
        index -= 1

func yz_on_blood_rage_timeout(stats_change: Array) -> void:
    if is_queued_for_deletion() or dead:
        return

    for stat_change in stats_change:
        if stat_change[1] != 0:
            TempStats.remove_stat(stat_change[0], stat_change[1], player_index)

    if _blood_rage_screen:
        _blood_rage_screen.stop_blood_rage()

func yz_on_blood_rage_timer_timeout() -> void:
    if is_queued_for_deletion() or dead:
        return

    if blood_rage_effects.empty():
        return

    for effect in blood_rage_effects:
        yz_trigger_blood_rage(effect[2], effect[1])
