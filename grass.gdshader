shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color;
global uniform vec3 player_pos;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Считаем высоту травинки от корня (даже для высоких моделей)
	float height_factor = clamp(VERTEX.y * 1.2, 0.0, 1.0);
	
	// Лёгкий ветер
	float wind = sin(TIME * 2.2 + world_pos.x * 1.5 + world_pos.z * 1.5) * 0.06 * height_factor;
	VERTEX.x += wind;
	
	// Сильное приминание травы под ногами игрока
	vec2 diff = world_pos.xz - player_pos.xz;
	float dist = length(diff);
	float radius = 1.6;
	if (dist < radius && dist > 0.001) {
		float push = pow(1.0 - dist / radius, 0.7) * height_factor;
		vec2 push_dir = normalize(diff);
		VERTEX.xz += push_dir * push * 1.4;
		VERTEX.y -= push * 0.95;
	}
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.4) discard;
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.85;
}
