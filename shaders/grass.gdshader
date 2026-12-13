shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

// Pasto instanciado con viento procedural por vertex shader.
// UV.y: 0 base -> 1 punta. El viento dobla solo la punta.
// Color por instancia desde INSTANCE_CUSTOM / COLOR del MultiMesh.

uniform float wind_strength = 0.22;
uniform float wind_speed = 1.6;
uniform vec3 tip_color = vec3(0.85, 1.0, 0.55);
uniform vec3 base_color = vec3(0.35, 0.55, 0.30);

void vertex() {
	float bend_weight = pow(UV.y, 2.0);
	vec3 world_base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * wind_speed;
	float w1 = sin(t + world_base.x * 0.35 + world_base.z * 0.28);
	float w2 = sin(t * 1.7 + world_base.x * 0.9 - world_base.z * 0.6);
	float gust = 0.5 + 0.5 * sin(t * 0.23 + (world_base.x + world_base.z) * 0.02);
	VERTEX.x += (w1 * 0.65 + w2 * 0.35) * wind_strength * (0.4 + gust) * bend_weight;
	VERTEX.z += cos(t * 0.8 + world_base.z * 0.4) * wind_strength * 0.5 * bend_weight;
	COLOR.rgb = mix(base_color, tip_color * COLOR.rgb, UV.y * 0.7) * COLOR.rgb;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	ALPHA = 1.0;
}
