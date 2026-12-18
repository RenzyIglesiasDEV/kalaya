shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 mist_color : source_color = vec4(0.7, 0.75, 0.85, 1.0);
uniform float density : hint_range(0.0, 5.0) = 1.5;
uniform float speed : hint_range(0.0, 2.0) = 0.2;
uniform float opacity : hint_range(0.0, 1.0) = 0.8;
uniform float noise_scale : hint_range(0.1, 10.0) = 2.5;

// Simple noise function for web/mobile performance
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	
	// mix(a, b, weight) is the shader version of lerp(a, b, weight)
	return mix(mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), f.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Layered noise to make it look "Cloudy"
float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 3; i++) {
		value += amplitude * noise(p);
		p *= 2.0;
		amplitude *= 0.5;
	}
	return value;
}

void fragment() {
	// Animate two layers of noise in different directions for a swirling effect
	vec2 uv_move1 = UV * noise_scale + vec2(TIME * speed, TIME * speed * 0.5);
	vec2 uv_move2 = UV * noise_scale - vec2(TIME * speed * 0.3, TIME * speed * 0.8);
	
	float n1 = fbm(uv_move1);
	float n2 = fbm(uv_move2);
	
	// Combine layers
	float final_noise = (n1 + n2) * 0.5;
	
	// Soften the edges based on UV (Alpha fades at top/bottom)
	float edge_fade = sin(UV.y * PI);
	
	ALBEDO = mist_color.rgb;
	// Use density to push the "thickness" of the fog
	ALPHA = clamp(final_noise * density * edge_fade * opacity, 0.0, 1.0);
	
	// Make it look a bit soft
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}