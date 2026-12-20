extends "res://projectiles/player_projectile.gd"

const YZTATO_IMMORTAL_SWORD_MIST: ShaderMaterial = preload("res://mods-unpacked/Yoko-YzTato/content/projectiles/player/immortal_sword/immortal_mist_material.tres")
const YZTATO_IMMORTAL_SWORD_TURN_RATE: float = 5.5

var _yztato_source_weapon: Weapon = null
var _yztato_source_hitbox: Hitbox = null
var _yztato_homing_target: Node2D = null

# Connections are copied onto the real projectile hitbox at spawn time. This
# lets the engine's ordinary hit pipeline deliver the projectile's actual hitbox.
var _yztato_copied_connections: Array = []
var _yztato_mist: Sprite = null

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #
func _ready() -> void:
    _yztato_mist = get_node_or_null("Sprite/Mist") as Sprite
    if _yztato_mist != null:
        # One shared material for every sword: the mist is animated by TIME, so
        # no per-instance material (and no per-instance shader compile) is needed.
        _yztato_mist.material = YZTATO_IMMORTAL_SWORD_MIST
func _physics_process(delta: float) -> void:
    if _yztato_is_immortal_sword():
        _yztato_steer_toward_target(delta)

func _yztato_is_immortal_sword() -> bool:
    return _yztato_homing_target != null

func set_homing_target(target: Node2D) -> void:
    _yztato_homing_target = target

func _yztato_steer_toward_target(delta: float) -> void:
    if velocity == Vector2.ZERO:
        return

    if is_instance_valid(_yztato_homing_target) and not _yztato_homing_target.is_queued_for_deletion():
        var desired_angle: float = ( _yztato_homing_target.global_position - global_position).angle()
        var angle_delta: float = wrapf(desired_angle - velocity.angle(), -PI, PI)
        var max_turn: float = YZTATO_IMMORTAL_SWORD_TURN_RATE * delta * _get_time_factor()
        var turn: float = clamp(angle_delta, -max_turn, max_turn)
        velocity = velocity.rotated(turn)

    # The SVG blade points along local +X; rotating the projectile itself keeps
    # the blade tip and collision capsule aligned with the current flight path.
    rotation = velocity.angle()

func _return_to_pool() -> void:
    _yztato_homing_target = null
    for connection in _yztato_copied_connections:
        var signal_source: Object = connection[0]
        var signal_name: String = connection[1]
        var target: Object = connection[2]
        var method: String = connection[3]
        if is_instance_valid(signal_source) and is_instance_valid(target):
            if signal_source.is_connected(signal_name, target, method):
                signal_source.disconnect(signal_name, target, method)
    _yztato_copied_connections.clear()
    _yztato_source_weapon = null
    _yztato_source_hitbox = null
    ._return_to_pool()

func shoot_ex(
    source: Node,
    spawn_pos: Vector2,
    projectile_velocity: Vector2,
    projectile_rotation: float,
    weapon_stats: WeaponStats,
    tracking_key: int,
    projectile_effects: Array,
    hitbox_args: Hitbox.HitboxArgs,
    knockback_direction: Vector2
) -> void:
    if not is_instance_valid(source) or not source is Weapon:
        .shoot_ex(source, spawn_pos, projectile_velocity, projectile_rotation, weapon_stats,
            tracking_key, projectile_effects, hitbox_args, knockback_direction)
        return
    _yztato_source_weapon = source as Weapon
    _yztato_source_hitbox = source._hitbox if is_instance_valid(_yztato_source_weapon) else null
    player_index = source.player_index
    .shoot_ex(source, spawn_pos, projectile_velocity, projectile_rotation, weapon_stats,
        tracking_key, projectile_effects, hitbox_args, knockback_direction)
    _hitbox.ignored_objects.clear()
    if is_instance_valid(_yztato_source_weapon):
        _hitbox.player_attack_id = _yztato_source_weapon._hitbox.player_attack_id
        _yztato_copy_weapon_hitbox_connections()

func _on_Hitbox_hit_something(thing_hit: Node, damage_dealt: int) -> void:
    if is_instance_valid(_yztato_source_weapon):
        var original_hitbox: Area2D = _yztato_source_weapon._hitbox
        _yztato_source_weapon._hitbox = _hitbox
        _yztato_source_weapon._on_Hitbox_hit_something(thing_hit, damage_dealt)
        _yztato_source_weapon._hitbox = original_hitbox

    emit_signal("hit_something", thing_hit, damage_dealt)
    _hitbox.ignored_objects.append(thing_hit)
    if _bounce > 0:
        bounce(thing_hit)
    elif _piercing <= 0:
        stop()
    else:
        _piercing -= 1
        if _hitbox.damage > 0:
            _hitbox.damage = int(max(1, _hitbox.damage * (1.0 - _weapon_stats.piercing_dmg_reduction)))

func _on_Hitbox_critically_hit_something(thing_hit: Node, damage_dealt: int) -> void:
    ._on_Hitbox_critically_hit_something(thing_hit, damage_dealt)

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func _yztato_copy_weapon_hitbox_connections() -> void:
    if not is_instance_valid(_yztato_source_hitbox):
        return
    for signal_name in [
        "hit_something",
        "critically_hit_something",
        "killed_something",
        "one_shot_something",
        "added_gold_on_crit"
    ]:
        var destination: Object = self if signal_name in ["hit_something", "critically_hit_something"] else _hitbox
        var destination_signal: String = signal_name
        for connection in _yztato_source_hitbox.get_signal_connection_list(signal_name):
            var target: Object = connection.target
            if not is_instance_valid(target):
                continue
            if target == _yztato_source_weapon and connection.method in [
                "_on_Hitbox_hit_something",
                "_on_Hitbox_critically_hit_something",
                "on_weapon_hit_something"
            ]:
                continue
            var binds: Array = []
            for bound_argument in connection.binds:
                binds.append(_hitbox if bound_argument == _yztato_source_hitbox else bound_argument)
            var error: int = destination.connect(
                destination_signal,
                target,
                connection.method,
                binds
            )
            if error == OK:
                _yztato_copied_connections.append([
                    destination,
                    destination_signal,
                    target,
                    connection.method
                ])
