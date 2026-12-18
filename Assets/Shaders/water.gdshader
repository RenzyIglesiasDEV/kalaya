shader_type spatial;
render_mode blend_mix, depth_draw_always, diffuse_lambert, specular_schlick_ggx;

uniform vec4 water_color : source_color = vec4(0.1, 0.4, 0.6, 0.8);
uniform vec4 deep_water_color : source_color = vec4(0.05, 0.15, 0.3, 1.0);
uniform float wave_speed : hint_range(0.0, 2.0) = 0.2;
uniform float wave_scale : hint_range(0.1, 10.0) = 0.5;
uniform float distortion_strength : hint_range(0.0, 1.0) = 0.2;

uniform float foam_level : hint_range(0.0, 2.0) = 0.15;
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform sampler2D wave_noise; // Re-use this for both ripples
uniform sampler2D depth_texture : hint_depth_texture;

// Kalaya ripple controls. The Island script updates ripple_position and
// ripple_activity at runtime; the remaining values are artist-adjustable.
uniform vec3 ripple_position = vec3(0.0);
uniform float ripple_activity : hint_range(0.0, 1.0) = 0.0;
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.65;
uniform float ripple_radius : hint_range(0.25, 10.0) = 3.0;
uniform float ripple_frequency : hint_range(1.0, 30.0) = 10.0;
uniform float ripple_speed : hint_range(0.0, 15.0) = 5.0;
uniform float ripple_sharpness : hint_range(1.0, 12.0) = 4.0;
uniform vec4 ripple_color : source_color = vec4(0.75, 0.9, 1.0, 1.0);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 1. Double Scrolling Noise (creates the organic "water" look)
	vec2 uv_1 = UV * wave_scale + (TIME * wave_speed * vec2(0.1, 0.1));
	vec2 uv_2 = UV * wave_scale + (TIME * wave_speed * vec2(-0.1, 0.05));
	
	float noise1 = texture(wave_noise, uv_1).r;
	float noise2 = texture(wave_noise, uv_2).r;
	float combined_noise = (noise1 + noise2) / 2.0;

	// Expanding concentric waves around Kalaya in world space. This keeps the
	// ripple centered correctly even though the water mesh is heavily scaled.
	vec2 ripple_offset = world_position.xz - ripple_position.xz;
	float ripple_distance = length(ripple_offset);
	float ripple_falloff = 1.0 - smoothstep(ripple_radius * 0.55, ripple_radius, ripple_distance);
	float ripple_center_fade = smoothstep(0.08, 0.35, ripple_distance);
	float ripple_phase = ripple_distance * ripple_frequency - TIME * ripple_speed;
	float ripple_wave = pow(max(sin(ripple_phase) * 0.5 + 0.5, 0.0), ripple_sharpness);
	float player_ripple = ripple_wave * ripple_falloff * ripple_center_fade * ripple_activity;
	
	// 2. Depth Logic (for Shoreline)
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	float linear_depth = -view.z;
	float water_depth = linear_depth + VERTEX.z; // Depth relative to water surface
	
	// 3. Color & Transparency
	vec4 final_color = mix(deep_water_color, water_color, clamp(water_depth * 0.5, 0.0, 1.0));
	
	// 4. Foam Logic (Shoreline white edge)
	float foam_mask = clamp(water_depth / foam_level, 0.0, 1.0);
	final_color = mix(foam_color, final_color, foam_mask);
	
	// 5. Normal/Roughness (The "Sparkle")
	// We use the noise to fake surface ripples
	NORMAL_MAP = texture(wave_noise, uv_1).rgb * distortion_strength;
	ROUGHNESS = 0.1;
	SPECULAR = 0.5;
	
	ALBEDO = final_color.rgb + (combined_noise * 0.1);
	ALBEDO += ripple_color.rgb * player_ripple * ripple_strength;
	ROUGHNESS = mix(ROUGHNESS, 0.02, clamp(player_ripple * ripple_strength, 0.0, 1.0));
	ALPHA = final_color.a;
}
