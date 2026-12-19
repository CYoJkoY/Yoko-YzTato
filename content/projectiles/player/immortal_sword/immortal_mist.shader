shader_type canvas_item;
render_mode unshaded;

// Sprite-local UV keeps the mist centered on the sword whatever its scale is.
// The shader runs only while the sword is visible, and its cost is a handful of
// exp() calls per pixel, so no extra render pass or viewport is needed.

float cloud(vec2 point, vec2 center, vec2 size) {
    return exp(-dot((point - center) / size, (point - center) / size) * 2.8);
}

void fragment() {
    vec2 point = UV * 2.0 - 1.0;
    float mist = 0.0;
    float ink = 0.0;
    for (int index = 0; index < 6; index++) {
        float phase = float(index) * 1.0472 + TIME * 1.7;
        vec2 center = vec2(cos(phase) * 0.58, sin(phase) * 0.43);
        float curl = sin(point.x * 11.0 + phase * 2.0) * 0.08;
        float puff = cloud(point + vec2(0.0, curl), center, vec2(0.38, 0.24));
        mist += puff;
        ink += puff * (0.5 + 0.5 * cos(phase));
    }
    float ribbon = exp(-pow((point.y - sin(point.x * 7.0 - TIME * 2.5) * 0.25) / 0.085, 2.0));
    ribbon *= smoothstep(1.0, 0.35, abs(point.x));
    float shade = mix(0.95, 0.28, clamp(ink * 0.42, 0.0, 0.65));
    COLOR = vec4(vec3(shade), clamp(mist * 0.28 + ribbon * 0.2, 0.0, 0.5));
}
