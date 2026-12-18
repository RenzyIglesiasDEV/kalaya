shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform sampler2D mask_texture : source_color;
uniform vec4 glow_color : source_color = vec4(0.5, 0.85, 1.0, 1.0);
uniform float glow_energy : hint_range(0.0, 12.0) = 7.0;
void fragment() {
	// The authored slash is black; preserve its silhouette and replace its ink.
	float mask = texture(mask_texture, UV).a;
	ALBEDO = glow_color.rgb;
	EMISSION = glow_color.rgb * glow_energy;
	ALPHA = mask * glow_color.a;
}
