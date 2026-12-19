extends "res://entities/units/player/weapons_container.gd"

# ══════════════════════════════════════════ Constants & Variables ══════════════════════════════════════════ #

const _LAYOUT_CONFIG: Dictionary = {
    1: {
        "plus_angle": 0.5 * PI,
        "reindex": {}
    },

    2: {
        "plus_angle": 0.0 * PI,
        "reindex": {}
    },

    3: {
        "plus_angle": 0.166666 * PI,
        "reindex": {}
    },

    4: {
        "plus_angle": 0.25 * PI,
        "reindex": {}
    },

    5: {
        "plus_angle": 0.0,
        "reindex": {3: 4, 4: 3}
    },

    6: {
        "plus_angle": 0.3333333 * PI,
        "reindex": {3: 5, 4: 3, 5: 4}
    },
}

const _LAYOUT_NODE_PATHS: Dictionary = {
    1: ["One/Attach1"],
    2: ["Two/Attach1", "Two/Attach2"],
    3: ["Three/Attach1", "Three/Attach2", "Three/Attach3"],
    4: ["Four/Attach1", "Four/Attach2", "Four/Attach3", "Four/Attach4"],
    5: ["Five/Attach1", "Five/Attach2", "Five/Attach3", "Five/Attach4", "Five/Attach5"],
    6: ["Six/Attach1", "Six/Attach2", "Six/Attach3", "Six/Attach4", "Six/Attach5", "Six/Attach6"],
}

# Layout nodes are resolved once per container instead of by path string on
# every weapon-position update.
var _yztato_layout_nodes: Dictionary = {}

# ══════════════════════════════════════════ Extension ══════════════════════════════════════════ #

func update_weapons_positions(weapons: Array) -> void:
    if _yztato_blade_storm_positions(weapons):
        return

    .update_weapons_positions(weapons)

# ══════════════════════════════════════════ Custom ══════════════════════════════════════════ #

func _yztato_blade_storm_positions(weapons: Array) -> bool:
    if weapons.empty() or not RunData.get_player_effect_bool(Utils.yztato_blade_storm_hash, weapons[0].player_index):
        return false

    var count: int = weapons.size()
    if count == 0:
        return false

    var total_range: float = 0.0
    for weapon in weapons:
        total_range += weapon.current_stats.max_range
    var attack_range: float = max(total_range / (count * 100.0), 0.5)

    if count <= 6:
        var layout: Dictionary = _LAYOUT_CONFIG.get(count)
        if layout == null:
            return false

        var plus_angle: float = layout["plus_angle"]
        var reindex: Dictionary = layout["reindex"]
        var angle_step: float = TAU / count
        var nodes: Array = _yztato_layout_nodes.get(count, [])
        if nodes.empty():
            for node_path in _LAYOUT_NODE_PATHS[count]:
                nodes.append(get_node_or_null(node_path))
            _yztato_layout_nodes[count] = nodes

        for i in count:
            var node: Node = nodes[i]
            if node == null:
                continue

            var pos: Vector2 = node.position
            if count == 2:
                pos.y = 0

            var real_idx: int = reindex.get(i, i)
            weapons[i].attach(pos * attack_range, real_idx * angle_step + plus_angle)
            weapons[i].enable_hitbox()
        return true

    else:
        var radius: int = 50 + (count - 6) * 5
        var angle_step: float = TAU / count
        for i in count:
            var angle: float = i * angle_step
            var pos: Vector2 = Vector2(
                radius * cos(angle) * attack_range,
                radius * sin(angle) * attack_range
            )
            weapons[i].attach(pos, angle)
            weapons[i].enable_hitbox()
        return true
