shader_type spatial;
render_mode cull_back;

// Lakes (scripts/lakes.gd): deep water near, the sky's colours at a glancing angle, slow ripples. 2 texture lookups.

uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 horizon_color : source_color = vec3(0.72, 0.84, 0.95);
uniform vec3 zenith_color : source_color = vec3(0.2, 0.42, 0.82);
uniform float fade_far = 1200.0;  // the camera's far plane
uniform float flow = 1.0;  // 0 with reduced motion
const vec3 DEEP = vec3(0.03, 0.16, 0.2);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME * flow;
	float a = texture(ripples, p / vec2(61.0, 23.0) + t * vec2(0.006, 0.011)).r;
	float b = texture(ripples, p.yx / vec2(37.0, 83.0) - t * vec2(0.009, 0.004)).r;
	float wave = smoothstep(0.72, 0.94, (a + b) * 0.5) - 0.5;
	float facing = clamp(dot(VIEW, NORMAL) + wave * 0.25, 0.0, 1.0);
	float mirror = 0.1 + 0.8 * pow(1.0 - facing, 4.0);
	vec3 sky = mix(zenith_color, horizon_color, 0.45 + 0.3 * wave);
	float fade = smoothstep(0.75, 0.95, length(VERTEX) / fade_far);
	vec3 deep = DEEP * (1.0 + 0.8 * wave);
	ALBEDO = deep * (1.0 - mirror) * (1.0 - fade);
	EMISSION = mix(sky * mirror * 0.85, horizon_color, fade);
	ROUGHNESS = 0.4;
	SPECULAR = 0.2 * (1.0 - fade);
}
