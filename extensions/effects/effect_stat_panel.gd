extends Reference

static func format_panel(summary_key: String, label_keys: Array, values: Array, colored: bool) -> String:
    var lines := PoolStringArray()
    lines.append(TranslationServer.translate(summary_key))
    for row_index in range(label_keys.size()):
        var label := TranslationServer.translate(label_keys[row_index])
        if colored:
            label = "[color=#eae2b0]" + label + "[/color]"
        lines.append(Text.text("STAT_FORMATTED", [label, values[row_index]]))
    return lines.join("\n")

static func format_seconds(value: String) -> String:
    return Text.text("YZTATO_SECONDS", [value])
