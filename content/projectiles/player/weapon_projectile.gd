extends "res://projectiles/player_projectile.gd"

var _yztato_source_weapon: Weapon = null
var _yztato_source_hitbox: Hitbox = null

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #
func _ready() -> void:
    for signal_name in ["killed_something", "one_shot_something", "added_gold_on_crit"]:
        _hitbox.connect(signal_name, self, "yz_on_weapon_event", [signal_name])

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
    _hitbox.player_attack_id = -1
    if is_instance_valid(_yztato_source_weapon):
        _hitbox.player_attack_id = _yztato_source_weapon._hitbox.player_attack_id
    if not _hitbox.is_connected("killed_something", self, "yz_on_weapon_event"):
        _hitbox.connect("killed_something", self, "yz_on_weapon_event", ["killed_something"])

func _on_Hitbox_hit_something(thing_hit: Node, damage_dealt: int) -> void:
    yz_dispatch_weapon_event("hit_something", [thing_hit, damage_dealt])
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
    yz_dispatch_weapon_event("critically_hit_something", [thing_hit, damage_dealt])

func _return_to_pool() -> void:
    _yztato_source_weapon = null
    _yztato_source_hitbox = null
    ._return_to_pool()

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func yz_dispatch_weapon_event(signal_name: String, arguments: Array) -> void:
    if not is_instance_valid(_yztato_source_weapon) or not is_instance_valid(_yztato_source_hitbox):
        return
    var weapon: Weapon = _yztato_source_weapon
    var original_hitbox: Hitbox = weapon._hitbox
    weapon._hitbox = _hitbox
    var source_connections: Array = _yztato_source_hitbox.get_signal_connection_list(signal_name)
    for connection in source_connections:
        var target: Object = connection.target
        if not is_instance_valid(target):
            continue
        var forwarded_arguments: Array = arguments.duplicate()
        for bound_argument in connection.binds:
            forwarded_arguments.append(_hitbox if bound_argument == _yztato_source_hitbox else bound_argument)
        target.callv(connection.method, forwarded_arguments)
    if is_instance_valid(weapon):
        weapon._hitbox = original_hitbox

# ══════════════════════════════════════════ Signals ══════════════════════════════════════════ #
func yz_on_weapon_event(value, signal_name: String) -> void:
    yz_dispatch_weapon_event(signal_name, [value])
