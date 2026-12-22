extends Control

const ICON = preload("res://mods-unpacked/Yoko-YzTato/content/items/nextgen_aegis/nextgen_aegis_icon.webp")
const FONT = preload("res://resources/fonts/actual/base/font_22.tres")
const INK: Color = Color("090c12")
const EMPTY: Color = Color("273340")
const CHARGED: Color = Color("62c9d5")
const CHARGING: Color = Color("337b99")

var player: Node = null
var _charge_label: Label
var _status_label: Label
var _last_charges: int = -1
var _last_second: int = -1

# ══════════════════════════════════════════ Extensions ══════════════════════════════════════════ #
func _ready() -> void:
    rect_min_size = Vector2(320, 80)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var icon := TextureRect.new()
    icon.texture = ICON
    icon.expand = true
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.rect_position = Vector2(0, 7)
    icon.rect_size = Vector2(52, 52)
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(icon)
    _charge_label = _make_label(Vector2(60, 0), Vector2(250, 30))
    _status_label = _make_label(Vector2(60, 51), Vector2(250, 28))
    _status_label.add_color_override("font_color", Color("a4bac7"))
    _refresh()

func _process(_delta: float) -> void:
    _refresh()

func _draw() -> void:
    if not is_instance_valid(player):
        return
    var state = player.yztato_aegis
    if state.max_charges <= 0:
        return
    var cell_width: float = 250.0 / state.max_charges
    for cell_index in range(state.max_charges):
        var cell := Rect2(60 + cell_index * cell_width, 32, cell_width - 4, 18)
        draw_rect(cell, INK)
        var inner := cell.grow(-3)
        draw_rect(inner, EMPTY)
        if cell_index < state.charges:
            draw_rect(inner, CHARGED)
        elif cell_index == state.charges:
            inner.size.x *= clamp(state.elapsed / state.charge_seconds, 0.0, 1.0)
            draw_rect(inner, CHARGING)

# ══════════════════════════════════════════ Methods ══════════════════════════════════════════ #
func _make_label(position: Vector2, size: Vector2) -> Label:
    var label := Label.new()
    label.rect_position = position
    label.rect_size = size
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.set_message_translation(false)
    label.add_font_override("font", FONT)
    add_child(label)
    return label

func _refresh() -> void:
    visible = is_instance_valid(player) and not player.dead and not player.cleaning_up
    if not visible:
        return
    var state = player.yztato_aegis
    visible = state.enabled
    if not visible:
        return
    var remaining: int = int(ceil(state.charge_seconds - state.elapsed))
    if state.charges != _last_charges or remaining != _last_second:
        _last_charges = state.charges
        _last_second = remaining
        var prefix: String = "P%d · " % (player.player_index + 1) if RunData.is_coop_run else ""
        _charge_label.text = prefix + tr("YZTATO_AEGIS_FIELD") + "  %d / %d" % [state.charges, state.max_charges]
        _status_label.text = tr("YZTATO_AEGIS_FULL") if state.charges == state.max_charges else tr("YZTATO_AEGIS_RECHARGE").format([remaining])
    update()
