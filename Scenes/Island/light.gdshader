shader_type spatial;

render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 beam_color : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float glow_strength = 4.0;
uniform float beam_speed = 2.0;
uniform float beam_softness = 2.5;

void fragment() {

	// UV
	vec2 uv = UV;

	// Center glow falloff
	float center = abs(uv.x - 0.5);
	float beam = 1.0 - smoothstep(0.0, 0.5, center * beam_softness);

	// Moving energy effect
	float pulse = sin((uv.y * 20.0) - TIME * beam_speed) * 0.15 + 0.85;

	// Edge fade
	float fade_top = smoothstep(0.0, 0.15, uv.y);
	float fade_bottom = smoothstep(1.0, 0.7, uv.y);

	float alpha = beam * pulse * fade_top * fade_bottom;

	// Final color
	vec3 final_color = beam_color.rgb * glow_strength * alpha;

	ALBEDO = final_color;
	EMISSION = final_color;
	ALPHA = alpha;
}