shader_type sky;

uniform vec3 sky_color : source_color = vec3(0.22, 0.56, 0.96);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.89, 1.0);
uniform vec3 ground_color : source_color = vec3(0.22, 0.3, 0.23);
uniform vec3 cloud_color : source_color = vec3(0.96, 0.98, 1.0);
uniform float star_density : hint_range(0.0, 1.0) = 0.9995;
uniform float star_intensity : hint_range(0.0, 2.0) = 0.4;
uniform float cloud_scale : hint_range(0.1, 10.0) = 3.0;
uniform float cloud_speed : hint_range(0.0, 0.1) = 0.01;
uniform float cloud_cutoff : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_softness : hint_range(0.01, 1.0) = 0.15;
uniform float storm_amount : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
uniform float dawn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float eclipse_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_direction = vec3(0.35, 0.74, 0.6);
uniform vec3 lightning_direction = vec3(0.0, 0.5, -0.86);

float hash3(vec3 p) {
    p = fract(p * 0.3183099 + 0.1);
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float random(vec2 uv) {
    return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453123);
}

float noise(vec2 uv) {
    vec2 i = floor(uv);
    vec2 f = fract(uv);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(random(i), random(i + vec2(1.0, 0.0)), u.x),
               mix(random(i + vec2(0.0, 1.0)), random(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 uv) {
    float value = 0.0;
    float amplitude = 0.5;
    for (int i = 0; i < 4; i++) {
        value += noise(uv) * amplitude;
        uv *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

void sky() {
    vec3 zenith = mix(sky_color, vec3(0.025, 0.018, 0.055), storm_amount);
    vec3 horizon = mix(horizon_color, vec3(0.16, 0.075, 0.105), storm_amount);
    horizon = mix(horizon, vec3(1.0, 0.69, 0.23), dawn_amount * (1.0 - storm_amount));
    vec3 ground = mix(ground_color, vec3(0.022, 0.013, 0.035), storm_amount);
    vec3 clouds = mix(cloud_color, vec3(0.16, 0.12, 0.205), storm_amount);
    float gradient = smoothstep(0.0, 0.65, max(EYEDIR.y, 0.0));
    vec3 result = mix(horizon, zenith, gradient);

    if (EYEDIR.y > 0.0) {
        float sun_dot = max(dot(EYEDIR, normalize(sun_direction)), 0.0);
        float daylight = pow(1.0 - storm_amount, 2.0);
        float disk = smoothstep(0.9994, 0.9998, sun_dot);
        float halo = pow(sun_dot, 48.0) * 0.3 + pow(sun_dot, 350.0) * 0.5;
        result += vec3(1.0, 0.86, 0.58) * (disk * 2.3 + halo) * daylight;

        vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.14) * cloud_scale;
        uv += TIME * cloud_speed * mix(1.0, 3.0, storm_amount);
        float cloud_noise = fbm(uv);
        float cutoff = mix(cloud_cutoff, 0.29, storm_amount);
        float cloud_mask = smoothstep(cutoff, cutoff + cloud_softness, cloud_noise);
        cloud_mask *= smoothstep(0.0, 0.16, EYEDIR.y);
        vec3 cloud_shading = clouds * mix(0.78, 1.05, cloud_noise);
        result = mix(result, cloud_shading, cloud_mask);

        float stars = smoothstep(star_density, 1.0, hash3(EYEDIR * 200.0));
        result += vec3(stars * star_intensity * storm_amount * (1.0 - cloud_mask));

        // A localized glow inside storm clouds, with a soft surrounding flash.
        float patch = exp(-(1.0 - max(dot(EYEDIR, normalize(lightning_direction)), 0.0)) * 18.0);
        float glow = (0.08 + patch * 2.4) * (0.25 + cloud_mask * 0.9);
        result += vec3(0.65, 0.76, 1.0) * glow * lightning_flash * storm_amount;
    } else {
        result = mix(ground, horizon, clamp(exp(EYEDIR.y * 10.0), 0.0, 1.0));
    }
    COLOR = mix(result, vec3(0.0005, 0.0005, 0.002), eclipse_amount);
}
