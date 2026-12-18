shader_type canvas_item;
render_mode unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 damage_color : source_color = vec4(0.78, 0.015, 0.035, 1.0);

void fragment() {
	// Normalized coordinates keep the center clear in portrait and landscape.
	float edge = smoothstep(0.35, 1.0, length((UV - vec2(0.5)) * 1.65));
	COLOR = vec4(damage_color.rgb, edge * intensity * damage_color.a);
}
