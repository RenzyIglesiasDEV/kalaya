shader_type canvas_item;
render_mode unshaded;
uniform float impact : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float edge = smoothstep(0.18, 0.72, length((UV - 0.5) * vec2(1.15, 1.0)));
	COLOR = vec4(0.075, 0.045, 0.08, edge * impact * 0.42);
}
