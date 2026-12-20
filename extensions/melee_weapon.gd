extends "res://weapons/melee/melee_weapon.gd"

const YZTATO_IMMORTAL_SWORD_SCENE: PackedScene = preload("res://mods-unpacked/Yoko-YzTato/content/projectiles/player/immortal_sword/immortal_sword.tscn")
const YZTATO_SWORD_COMBAT = preload("res://mods-unpacked/Yoko-YzTato/extensions/effects/sword_combat.gd")
const YZTATO_HUE_SHIFT_SHADER: ShaderMaterial = preload("res://resources/shaders/hue_shift_shadermat.tres")
# Loaded lazily: these resources hold a RangedWeaponStats, whose _init reads the
# Utils autoload. A script-level preload can run before autoloads exist, which
# made Utils resolve to null ("convert_to_hash_array in base 'Nil'").
const YZTATO_BOUNCED_PROJECTILE_STATS_PATH: String = "res://mods-unpacked/Yoko-YzTato/content/projectiles/player/default_stats.tres"
const YZTATO_BOUNCED_PROJECTILE_SCENE_PATH: String = "res://mods-unpacked/Yoko-YzTato/content/projectiles/player/default_projectile.tscn"

# ══════════════════════════════════════════ Variables ══════════════════════════════════════════ #
var _yztato_blade_storm_enabled: bool = false
var _yztato_flying_sword_enabled: bool = false
var _yztato_has_attacked_target: bool = false
var _yztato_idle_angle: float = 0.0
var _yztato_locked_target: Node = null
var _yztato_bounced_projectile_stats: RangedWeaponStats = null
var _yztato_bounced_projectile_scene: PackedScene = null
var _yztato_bounce_args: WeaponServiceSpawnProjectileArgs = null
var _yztato_bounced_projectile_shader: ShaderMaterial = null
var _yztato_kill_count_scaling: Dictionary = {}

# Built once per weapon and reused for every summon: spawn_projectile only
# reads the stats, so no per-sword RangedWeaponStats has to be allocated.
var _yztato_immortal_sword_stats: RangedWeaponStats = null
var _yztato_immortal_sword_properties: Array = []
var _yztato_immortal_sword_args: WeaponServiceSpawnProjectileArgs = null
var _yztato_flying_sword_refresh_timer: float = 0.0
var _yztato_qi_value: float = -1.0
var _yztato_immortal_sword_value: float = -1.0

# Reused every frame by the flying sword, so no array is allocated per tick.
var _yztato_flying_sword_buffer: Array = []
var _yztato_idle_weapon_count: int = -1
var _yztato_idle_radius: int = 100
var _yztato_idle_angle_step: float = TAU

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #
func _ready() -> void:
    _yztato_setup_melee_effects()
    _yztato_setup_flying_sword()
    _yztato_setup_blade_storm()

func _physics_process(_delta: float) -> void:
    _yztato_flying_sword_refresh_timer -= _delta
    if _yztato_flying_sword_refresh_timer <= 0.0:
        _yztato_flying_sword_refresh_timer = 0.25
        _yztato_refresh_flying_sword_values()
    if _yztato_flying_sword_enabled:
        _yztato_process_flying_sword(player_index)

func _on_Hitbox_hit_something(thing_hit: Node, damage_dealt: int) -> void:
    ._on_Hitbox_hit_something(thing_hit, damage_dealt)
    _yztato_flying_sword_on_hit(thing_hit)

func on_weapon_hit_something(thing_hit: Node, damage_dealt: int, hitbox: Hitbox) -> void:
    .on_weapon_hit_something(thing_hit, damage_dealt, hitbox)
    if thing_hit._burning != null:
        WeaponService.yz_leave_fire(effects, thing_hit, player_index)
    WeaponService.yz_multi_hit(effects, weapon_pos, thing_hit, damage_dealt, player_index)
    WeaponService.yz_vine_trap(effects, weapon_pos, thing_hit, player_index)
    WeaponService.yz_summon_lightning(effects, weapon_pos, thing_hit, player_index)

func on_killed_something(_thing_killed: Node, hitbox: Hitbox) -> void:
    .on_killed_something(_thing_killed, hitbox)
    WeaponService.yz_gain_stat_when_killed_scaling_single(
        effects,
        _yztato_kill_count_scaling,
        _parent,
        player_index
    )
    WeaponService.yz_upgrade_when_killed_enemies(
        effects,
        _enemies_killed_this_wave_count,
        weapon_pos,
        player_index
    )

func update_sprite_flipv() -> void:
    if _yztato_blade_storm_enabled:
        return

    .update_sprite_flipv()

func update_idle_angle() -> void:
    if _yztato_blade_storm_enabled:
        _current_idle_angle = _yztato_idle_angle
        return

    .update_idle_angle()

func get_direction() -> float:
    if _yztato_blade_storm_enabled:
        return _current_idle_angle

    return.get_direction()

func get_direction_and_calculate_target() -> float:
    if _yztato_blade_storm_enabled:
        return _current_idle_angle

    return.get_direction_and_calculate_target()

func enable_hitbox() -> void:
    .enable_hitbox()
    if _yztato_blade_storm_enabled and _hitbox is Hitbox:
        _hitbox.active = true

func shoot() -> void:
    if _yztato_blade_storm_enabled:
        return

    if _yztato_flying_sword_enabled:
        var current_damage = current_stats.damage
        var can_attack: bool = _yztato_qi_value >= 0 and _yztato_qi_value < current_damage
        var can_summon: bool = _yztato_immortal_sword_value >= 0 and _yztato_immortal_sword_value < current_damage
        if can_summon:
            _yztato_summon_immortal_swords()
            return
        if can_attack:
            _is_shooting = false
            return

    .shoot()

func should_shoot() -> bool:
    var should_shoot: bool =.should_shoot()
    should_shoot = WeaponService.yz_cant_attack_while_moving(effects, _parent, should_shoot)

    return should_shoot

# ══════════════════════════════════════════ Custom ══════════════════════════════════════════ #
func _yztato_setup_melee_effects() -> void:
    var effect_types: Array = ["erase", "bounce"]
    for effect_type in effect_types:
        var found: bool = false

        # Check player effects
        if RunData.get_player_effect(Keys.generate_hash("yztato_melee_" + effect_type + "_bullets"), player_index):
            found = true

        # Check weapon effects
        if not found:
            for effect in effects:
                if effect.get_id() == "yztato_melee_" + effect_type:
                    found = true
                    break

        if found:
            _yztato_connect_melee_signals(effect_type)
            if effect_type == "bounce":
                _yztato_init_bounce_resources()

func _yztato_setup_flying_sword() -> void:
    _yztato_refresh_flying_sword_values()

func _yztato_refresh_flying_sword_values() -> void:
    var flying_sword_dict: Dictionary = RunData.get_player_effect(
        Utils.yztato_flying_sword_hash,
        player_index
    )
    _yztato_qi_value = flying_sword_dict.get(0, -1.0)
    _yztato_immortal_sword_value = flying_sword_dict.get(1, -1.0)
    _yztato_flying_sword_enabled = _yztato_qi_value >= 0.0 or _yztato_immortal_sword_value >= 0.0

func _yztato_set_blade_storm_angle(angle: float) -> void:
    _yztato_idle_angle = angle
    _current_idle_angle = angle

func _yztato_setup_blade_storm() -> void:
    _yztato_blade_storm_enabled = RunData.get_player_effect_bool(
        Utils.yztato_blade_storm_hash,
        player_index
    )
    if not _yztato_blade_storm_enabled:
        return

    var node_hit_box: Hitbox = _hitbox as Hitbox
    if not is_instance_valid(node_hit_box):
        return

    _yztato_adjust_blade_storm_collision(node_hit_box._collision)
    node_hit_box.monitoring = true
    node_hit_box.collision_mask = Utils.ENEMY_PROJECTILES_BIT
    if not node_hit_box.is_connected("area_entered", self, "_yztato_on_Hitbox_area_entered_erase"):
        node_hit_box.connect("area_entered", self, "_yztato_on_Hitbox_area_entered_erase")

    var original_max_range: float = stats.max_range
    var current_max_range: float = current_stats.max_range
    var max_range_ratio: float = current_max_range / original_max_range
    max_range_ratio = clamp(max_range_ratio, 0.25, 2.5)
    scale = Vector2(max_range_ratio, max_range_ratio)

func _yztato_process_flying_sword(_player_index: int) -> void:
    var qi_value: float = _yztato_get_qi_value()
    var can_attack: bool = qi_value >= 0.0 and qi_value < current_stats.damage

    if can_attack:
        _yztato_process_attack_mode()

func _yztato_flying_sword_on_hit(thing_hit: Node) -> void:
    var qi_value: float = _yztato_get_qi_value()
    if qi_value >= 0.0 and qi_value < current_stats.damage:
        _yztato_has_attacked_target = true
        _hitbox.ignored_objects.erase(thing_hit)

func _yztato_get_qi_value() -> float:
    return _yztato_qi_value

func _yztato_init_bounce_resources() -> void:
    if _yztato_bounced_projectile_stats != null:
        return

    var bounced_projectile_stats: Resource = load(YZTATO_BOUNCED_PROJECTILE_STATS_PATH)
    var bounced_projectile_scene: PackedScene = load(YZTATO_BOUNCED_PROJECTILE_SCENE_PATH)
    _yztato_bounced_projectile_stats = bounced_projectile_stats.duplicate()
    _yztato_bounced_projectile_scene = bounced_projectile_scene.duplicate()
    _yztato_bounced_projectile_stats.can_bounce = false
    _yztato_bounced_projectile_stats.piercing = 99
    _yztato_bounced_projectile_stats.max_range = Utils.LARGE_NUMBER
    _yztato_bounced_projectile_stats.projectile_speed = 2000
    _yztato_bounced_projectile_stats.projectile_scene = bounced_projectile_scene
    _yztato_bounce_args = WeaponServiceSpawnProjectileArgs.new()
    _yztato_bounce_args.from_player_index = player_index
    _yztato_bounce_args.deferred = true
    _yztato_bounced_projectile_shader = YZTATO_HUE_SHIFT_SHADER.duplicate()
    _yztato_bounced_projectile_shader.set_shader_param("hue", 0.55)
    _yztato_bounced_projectile_shader.set_shader_param("desaturation", 0.0)

func _yztato_process_attack_mode() -> void:
    var target: Node = _yztato_select_target()
    var speed: float = 0.05
    _yztato_idle_angle = fmod(_yztato_idle_angle + speed, TAU)

    match [is_instance_valid(target), _yztato_has_attacked_target]:
        [false, _]:
            _hitbox.disable()
            global_position = _yztato_get_idle_position()
            rotation = _current_idle_angle
        [true, true]:
            _hitbox.disable()
            _yztato_return_to_player()
        [true, false]:
            _hitbox.enable()
            _yztato_move_to_target(target)

func _yztato_summon_immortal_swords() -> void:
    var targets: Array = _yztato_flying_sword_buffer
    targets.clear()
    for target in _targets_in_range:
        if is_instance_valid(target) and target is Unit and not target._pending_die:
            targets.append(target)
    if targets.empty():
        _is_shooting = false
        return
    targets.shuffle()
    _nb_shots_taken += 1
    var attack_id: int = _shooting_behavior._get_next_attack_id()
    _hitbox.player_attack_id = attack_id
    var sword_count: int = YZTATO_SWORD_COMBAT.sword_count(RunData.get_player_level(player_index))
    var projectile_stats: RangedWeaponStats = _yztato_get_immortal_sword_stats()
    for sword_index in sword_count:
        _yztato_create_immortal_sword(targets[sword_index % targets.size()],
            sword_index, sword_count, projectile_stats)
    _current_cooldown = YZTATO_SWORD_COMBAT.sword_cooldown(get_next_cooldown())
    _is_shooting = false
    targets.clear()

func _yztato_select_target() -> Node:
    if is_instance_valid(_yztato_locked_target) and _targets_in_range.has(_yztato_locked_target):
        return _yztato_locked_target

    if not _targets_in_range.empty():
        return Utils.get_nearest_no_max_no_dist(_targets_in_range, _parent.global_position, 100)

    _yztato_locked_target = null
    return null

func _yztato_get_immortal_sword_stats() -> RangedWeaponStats:
    if _yztato_immortal_sword_stats == null:
        _yztato_immortal_sword_stats = RangedWeaponStats.new()

    # The property list is identical for every instance, so resolve the stored
    # fields once and copy only those values afterwards.
    if _yztato_immortal_sword_properties.empty():
        for property in _yztato_immortal_sword_stats.get_property_list():
            if property.usage & PROPERTY_USAGE_STORAGE:
                _yztato_immortal_sword_properties.append(property.name)
    var projectile_stats: RangedWeaponStats = _yztato_immortal_sword_stats
    for property_name in _yztato_immortal_sword_properties:
        if property_name == "script" or property_name == "projectile_scene":
            continue
        projectile_stats.set(property_name, current_stats.get(property_name))
    projectile_stats.max_range = YZTATO_SWORD_COMBAT.sword_range(current_stats.max_range)
    projectile_stats.projectile_speed = 1500
    projectile_stats.piercing = YZTATO_SWORD_COMBAT.SWORD_PIERCING
    projectile_stats.piercing_dmg_reduction = YZTATO_SWORD_COMBAT.SWORD_PIERCING_DAMAGE_REDUCTION
    projectile_stats.bounce = 0
    projectile_stats.can_bounce = false
    projectile_stats.projectile_scene = YZTATO_IMMORTAL_SWORD_SCENE
    return projectile_stats

func _yztato_create_immortal_sword(
    target: Node,
    sword_index: int,
    sword_count: int,
    projectile_stats: RangedWeaponStats
) -> void:
    var orbit_angle: float = TAU * float(sword_index) / float(sword_count) - PI * 0.5
    var project_position: Vector2 = _parent.global_position + Vector2(0, -32)
    project_position += Vector2(cos(orbit_angle) * 85.0, sin(orbit_angle) * 50.0)
    var direction_to_target: float = (target.global_position - project_position).angle()
    var launch_side: float = -1.0 if sword_index % 2 == 0 else 1.0
    var launch_angle: float = direction_to_target + launch_side * 0.24
    if _yztato_immortal_sword_args == null:
        _yztato_immortal_sword_args = WeaponServiceSpawnProjectileArgs.new()
    var args: WeaponServiceSpawnProjectileArgs = _yztato_immortal_sword_args
    args.from_player_index = player_index
    args.effects = effects
    args.knockback_direction = Vector2.RIGHT.rotated(direction_to_target)
    args.damage_tracking_key_hash = _hitbox.damage_tracking_key_hash
    var projectile: Node = WeaponService.spawn_projectile(
        project_position,
        projectile_stats,
        launch_angle,
        self,
        args
    )
    if is_instance_valid(projectile) and projectile is PlayerProjectile:
        projectile._hitbox.player_attack_id = _hitbox.player_attack_id
        projectile.set_homing_target(target)

func _yztato_move_to_target(target: Node) -> void:
    var dist_to_player: float = global_position.distance_squared_to(target.global_position)
    var direction: float = global_position.direction_to(target.global_position).angle()
    var max_range_sq: float = current_stats.max_range * current_stats.max_range * 4
    if dist_to_player > max_range_sq:
        _yztato_has_attacked_target = true
        return

    global_position = global_position.move_toward(target.global_position, 10.0)
    rotation = lerp(rotation, direction, 0.2)

func _yztato_return_to_player() -> void:
    var target_idle_pos: Vector2 = _yztato_get_idle_position()
    var dist_to_orbit: float = global_position.distance_squared_to(target_idle_pos)
    var direction: float = global_position.direction_to(_parent.global_position).angle()
    if dist_to_orbit > 10000:
        global_position = global_position.move_toward(target_idle_pos, 20.0)
        rotation = lerp(rotation, direction, 0.2)
        return

    _yztato_has_attacked_target = false

func _yztato_get_idle_position() -> Vector2:
    var weapon_count: int = int(max(1, _parent.get_nb_weapons()))
    if weapon_count != _yztato_idle_weapon_count:
        _yztato_idle_weapon_count = weapon_count
        _yztato_idle_radius = 100 if weapon_count <= 6 else 100 + (weapon_count - 6) * 10
        _yztato_idle_angle_step = TAU / weapon_count
    var weapon_offset_angle: float = weapon_pos * _yztato_idle_angle_step
    var offset_x: float = cos(_yztato_idle_angle + weapon_offset_angle) * _yztato_idle_radius
    var offset_y: float = sin(_yztato_idle_angle + weapon_offset_angle) * _yztato_idle_radius

    return Vector2(_parent.global_position.x + offset_x, _parent.global_position.y + offset_y - 24)

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func _yztato_adjust_blade_storm_collision(collision: CollisionShape2D) -> void:
    if not is_instance_valid(collision) or not collision.shape is RectangleShape2D:
        return

    var rectangle: RectangleShape2D = collision.shape.duplicate()
    var offset: float = rectangle.extents.x * 0.5
    rectangle.extents.x = offset
    collision.shape = rectangle
    collision.position.x = collision.position.x * 0.5 + offset

func _yztato_connect_melee_signals(effect_type: String) -> void:
    var node_range: Area2D = $Range
    node_range.collision_mask |= Utils.ENEMY_PROJECTILES_BIT
    if not node_range.is_connected("area_entered", self, "_yztato_on_Range_area_entered"):
        node_range.connect("area_entered", self, "_yztato_on_Range_area_entered")
    if not node_range.is_connected("area_exited", self, "_yztato_on_Range_area_exited"):
        node_range.connect("area_exited", self, "_yztato_on_Range_area_exited")

    var node_hit_box: Hitbox = $Sprite/Hitbox
    node_hit_box.monitoring = true
    node_hit_box.collision_mask |= Utils.ENEMY_PROJECTILES_BIT

    match effect_type:
        "erase":
            if not node_hit_box.is_connected("area_entered", self, "_yztato_on_Hitbox_area_entered_erase"):
                node_hit_box.connect("area_entered", self, "_yztato_on_Hitbox_area_entered_erase")
        "bounce":
            var tracking_key_hashes: Array = []
            var bounce_values: Array = []
            var melee_bounces: Array = RunData.get_player_effect(
                Utils.yztato_melee_bounce_bullets_hash,
                player_index
            )
            for melee_bounce in melee_bounces:
                tracking_key_hashes.append(melee_bounce[0])
                bounce_values.append(melee_bounce[1])
            for effect in effects:
                if effect.get_id() == "yztato_melee_bounce":
                    tracking_key_hashes.append(effect.key_hash)
                    bounce_values.append(effect.value)
            if not node_hit_box.is_connected("area_entered", self, "_yztato_on_Hitbox_area_entered_bounce"):
                node_hit_box.connect(
                    "area_entered",
                    self,
                    "_yztato_on_Hitbox_area_entered_bounce",
                    [tracking_key_hashes, bounce_values, node_hit_box]
                )

# ══════════════════════════════════════════ Signals ══════════════════════════════════════════ #
func _yztato_on_Range_area_entered(area: Area2D) -> void:
    if area.get_parent() is EnemyProjectile:
        _targets_in_range.append(area)

func _yztato_on_Range_area_exited(area: Area2D) -> void:
    if area.get_parent() is EnemyProjectile:
        _targets_in_range.erase(area)

func _yztato_on_Hitbox_area_entered_erase(area: Area2D) -> void:
    if area.get_parent() is EnemyProjectile:
        area.hit_something(self, 0)

func _yztato_on_Hitbox_area_entered_bounce(
    area: Area2D,
    tracking_key_hashes: Array,
    bounce_values: Array,
    hitbox: Hitbox
) -> void:
    if not (area.get_parent() is EnemyProjectile):
        return

    var enemy_projectile: Projectile = area.get_parent()
    var original_angle: float = enemy_projectile.velocity.angle()
    var original_position: Vector2 = enemy_projectile.global_position
    var original_texture: Texture = enemy_projectile._sprite.texture
    var base_damage: float = area.damage + current_stats.damage / 2.0
    var num: int = bounce_values.size()

    if _yztato_bounced_projectile_stats == null:
        _yztato_init_bounce_resources()
    _yztato_bounced_projectile_scene._bundled["variants"][2] = original_texture
    _yztato_bounced_projectile_stats.projectile_scene = _yztato_bounced_projectile_scene

    area.hit_something(self, 0)

    var new_projectiles: Array = []
    for i in num:
        var stats_copy = _yztato_bounced_projectile_stats.duplicate()
        stats_copy.damage = base_damage * bounce_values[i] / 100.0
        _yztato_bounce_args.damage_tracking_key_hash = tracking_key_hashes[i]
        var direction: float = original_angle + PI + cos(i * PI) * i * (PI / 12.0)
        var new_projectile: Node = WeaponService.spawn_projectile(
            original_position,
            stats_copy,
            direction,
            self,
            _yztato_bounce_args
        )
        new_projectiles.append(new_projectile)

    for projectile in new_projectiles:
        projectile.call_deferred("set_sprite_material", _yztato_bounced_projectile_shader)
        if not projectile.is_connected("hit_something", self, "on_weapon_hit_something"):
            projectile.connect(
                "hit_something",
                self,
                "on_weapon_hit_something",
                [projectile._hitbox]
            )

    if hitbox == null:
        return

    var attack_id := hitbox.player_attack_id
    if attack_id < 0:
        return

    var attack_hit_count = _hit_count_by_attack_id.get(attack_id, 0) + 1
    _hit_count_by_attack_id[attack_id] = attack_hit_count
    ChallengeService.try_complete_challenge(Utils.chal_counterattack_hash, attack_hit_count)
