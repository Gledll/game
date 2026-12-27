shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fisheye_power = 0.24;
uniform float chroma_offset = 0.0035;
uniform float noise_amount = 0.05;
uniform float vignette_darkness = 0.45;

float random(vec2 uv) {
	return fract(sin(dot(uv, vec2(12.9898, 78.233)) + TIME * 24.0) * 43758.5453);
}

void fragment() {
	// Лёгкий зум компенсирует загиб краёв, убирая чёрную рамку
	float zoom = 1.0 - fisheye_power * 1.15;
	vec2 centered = (SCREEN_UV * 2.0 - 1.0) * zoom;
	float r2 = dot(centered, centered);
	vec2 distorted_uv = centered * (1.0 + r2 * fisheye_power) * 0.5 + 0.5;
	
	float blur = r2 * 1.1;
	float r = textureLod(screen_tex, distorted_uv + centered * chroma_offset, blur).r;
	float g = textureLod(screen_tex, distorted_uv, blur).g;
	float b = textureLod(screen_tex, distorted_uv - centered * chroma_offset, blur).b;
	vec3 col = vec3(r, g, b);
	
	col += (random(SCREEN_UV) - 0.5) * noise_amount;
	col -= sin(distorted_uv.y * 800.0) * 0.015;
	
	float vig = 1.0 - r2 * vignette_darkness;
	col *= clamp(vig, 0.0, 1.0);
	
	COLOR = vec4(col, 1.0);
}
