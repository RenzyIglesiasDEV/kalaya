shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float grayscale_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec4 spirit_tint : source_color = vec4(0.78, 0.84, 0.88, 1.0);

void fragment() {
	vec4 source = texture(screen_texture, SCREEN_UV);
	float luminance = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	vec3 gray = vec3(luminance) * spirit_tint.rgb;
	COLOR = vec4(mix(source.rgb, gray, grayscale_strength), source.a);
}
