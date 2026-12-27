shader_type sky;

// Генератор шума для облаков и звёзд
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0,0,0)), hash(i + vec3(1,0,0)), f.x),
				   mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
				   mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.05 + vec3(0.1, 0.0, 0.15);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float sun_height = LIGHT0_DIRECTION.y; // > 0 день, < 0 ночь
	float day_factor = clamp(sun_height * 3.0 + 0.3, 0.0, 1.0);
	float sunset_factor = clamp(1.0 - abs(sun_height) * 4.5, 0.0, 1.0) * clamp(sun_height + 0.35, 0.0, 1.0);

	// 1. Цвета неба (день, закат, глубокая ночь)
	vec3 day_zenith = vec3(0.14, 0.34, 0.65);
	vec3 day_horizon = vec3(0.55, 0.72, 0.88);
	vec3 night_zenith = vec3(0.008, 0.012, 0.025);
	vec3 night_horizon = vec3(0.02, 0.03, 0.055);
	vec3 sunset_color = vec3(0.95, 0.38, 0.12);

	float horizon_blend = pow(1.0 - max(dir.y, 0.0), 3.0);
	vec3 zenith = mix(night_zenith, day_zenith, day_factor);
	vec3 horizon = mix(night_horizon, day_horizon, day_factor);
	horizon = mix(horizon, sunset_color, sunset_factor * 0.85);
	vec3 sky_col = mix(zenith, horizon, horizon_blend);

	// 2. Диск Солнца (привязан к DirectionalLight3D "Sun")
	if (LIGHT0_ENABLED && sun_height > -0.1) {
		float sun_dot = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		float sun_disc = smoothstep(0.9992, 0.9996, sun_dot);
		float sun_glow = pow(sun_dot, 18.0) * 0.45;
		vec3 sun_col = mix(vec3(1.0, 0.45, 0.15), vec3(1.0, 0.95, 0.85), clamp(sun_height * 2.5, 0.0, 1.0));
		sky_col += sun_col * (sun_disc * 4.0 + sun_glow);
	}

	// 3. Звёзды (проявляются только ночью)
	float night_vis = clamp(-sun_height * 3.5, 0.0, 1.0);
	if (night_vis > 0.01 && dir.y > 0.0) {
		float star_val = hash(floor(dir * 380.0));
		if (star_val > 0.9965) {
			float twinkle = 0.65 + 0.35 * sin(TIME * 2.5 + star_val * 100.0);
			sky_col += vec3(0.85, 0.9, 1.0) * night_vis * twinkle * smoothstep(0.0, 0.25, dir.y);
		}
	}

	// 4. Диск Луны в скайбоксе (привязан к DirectionalLight3D "Moon")
	if (LIGHT1_ENABLED && LIGHT1_DIRECTION.y > -0.05) {
		float moon_dot = max(dot(dir, LIGHT1_DIRECTION), 0.0);
		float moon_disc = smoothstep(0.9993, 0.99965, moon_dot);
		float moon_halo = pow(moon_dot, 35.0) * 0.22;
		// Лёгкие кратеры на луне через шум
		float craters = 0.85 + 0.15 * noise(dir * 90.0);
		sky_col += vec3(0.75, 0.85, 1.0) * (moon_disc * 2.2 * craters + moon_halo) * night_vis;
	}

	// 5. Плывущие объёмные облака
	if (dir.y > 0.02) {
		vec2 cloud_uv = dir.xz / (dir.y + 0.18);
		float c = fbm(vec3(cloud_uv * 1.4 + vec2(TIME * 0.008, TIME * 0.004), 0.0));
		float cloud_mask = smoothstep(0.48, 0.78, c) * smoothstep(0.02, 0.22, dir.y);
		vec3 cloud_day = mix(vec3(0.92, 0.94, 0.98), vec3(1.0, 0.55, 0.28), sunset_factor);
		vec3 cloud_night = vec3(0.03, 0.045, 0.07);
		vec3 cloud_col = mix(cloud_night, cloud_day, day_factor);
		sky_col = mix(sky_col, cloud_col, cloud_mask * 0.75);
	}

	COLOR = sky_col;
}
