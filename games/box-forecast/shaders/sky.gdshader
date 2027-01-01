shader_type canvas_item;
// The painted sky inside the lid. `storm` is the forecast: 0 is a clear morning, 1 a gale. Broad flat tones with soft
// edges, like gouache on wood; the sea lies along the lower edge.
uniform float storm : hint_range(0.0, 1.0) = 0.4;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform vec2 area = vec2(360.0, 180.0);
uniform float sea_level = 0.80;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// One cumulus: a few round heads on a flat base. Negative inside. `tone` runs from the lit crown to the shaded foot.
float cumulus(vec2 q, float seed, out float tone) {
	float d = 10.0;
	tone = 0.0;
	for (int i = 0; i < 6; i++) {
		float k = float(i);
		float h = hash(vec2(seed, k + 0.5));
		vec2 c = vec2((k - 2.5) * 0.40 + (h - 0.5) * 0.20, -0.10 - (0.30 - abs(k - 2.5) * 0.10) * (0.55 + h));
		float r = 0.24 + 0.20 * hash(vec2(k + 2.1, seed)) - abs(k - 2.5) * 0.035;
		float e = length(q - c) - r;
		if (e < d) {
			d = e;
			tone = dot((q - c) / r, normalize(vec2(-0.62, 0.78)));
		}
	}
	tone = max(tone, (q.y + 0.10) * 4.0);
	return max(d, q.y - 0.10 + (noise(q * 5.0 + seed) - 0.5) * 0.08);
}

void fragment() {
	vec2 p = vec2(UV.x * area.x / area.y, UV.y);
	float wide = area.x / area.y;
	float calm = 1.0 - storm;
	// the air
	vec3 high = mix(vec3(0.20, 0.55, 0.80), vec3(0.17, 0.23, 0.31), smoothstep(0.15, 0.95, storm));
	vec3 low = mix(vec3(1.00, 0.86, 0.62), vec3(0.50, 0.55, 0.57), smoothstep(0.1, 0.8, storm));
	high = mix(high, mix(vec3(0.07, 0.13, 0.32), vec3(0.05, 0.06, 0.11), storm), night);
	low = mix(low, mix(vec3(0.33, 0.36, 0.62), vec3(0.15, 0.17, 0.24), storm), night);
	float up = clamp(UV.y / sea_level, 0.0, 1.0);
	vec3 col = mix(high, low, pow(up, 1.6) + (noise(p * vec2(3.0, 26.0)) - 0.5) * 0.05);
	// stars by night, when the sky is clear
	vec2 g = p * 26.0;
	float star = step(0.965, hash(floor(g))) * smoothstep(0.30, 0.05, length(fract(g) - 0.5)) * night * smoothstep(0.7, 0.2, storm) * step(up, 0.85);
	col += star * vec3(1.0, 0.95, 0.8) * 0.9;
	// sun or moon, higher the better the forecast
	vec2 at = vec2(wide * 0.74, mix(0.25, 0.66, smoothstep(0.0, 0.9, storm)));
	float d = length(p - at);
	vec3 disc = mix(vec3(1.0, 0.83, 0.36), vec3(0.97, 0.95, 0.84), night);
	col += disc * exp(-d * mix(5.0, 9.0, storm)) * (0.42 * calm + 0.04) * mix(1.0, 0.45, night);
	col = mix(col, mix(disc, vec3(0.9, 0.9, 0.85), storm * 0.7), smoothstep(0.116, 0.108, d) * (1.0 - smoothstep(0.45, 0.75, storm)));
	// clouds: three banks, the far one small and low, the near one large and high
	for (int bank = 0; bank < 3; bank++) {
		float l = float(bank);
		float big = mix(0.16, 0.40, l / 2.0) * mix(0.85, 1.35, storm);
		float gap = big * mix(3.9, 1.75, smoothstep(0.1, 0.9, storm));
		float x = p.x + clock * mix(0.004, 0.014, l / 2.0) * (1.0 + storm * 2.5) + l * 1.37;
		float at_x = floor(x / gap);
		float height = mix(0.64, 0.20, l / 2.0);
		for (int n = -1; n <= 1; n++) {
			float cell = at_x + float(n);
			float h = hash(vec2(cell, l * 9.0 + 4.0));
			if (h > mix(0.34, 1.0, smoothstep(0.0, 0.62, storm))) {
				continue;
			}
			vec2 c = vec2((cell + 0.5 + (fract(h * 17.0) - 0.5) * 0.5) * gap, height + (fract(h * 31.0) - 0.5) * 0.20);
			if (storm < 0.12 && abs(c.x - (x - p.x) - at.x) < big * 1.9 + 0.1) {
				continue;  // nothing stands before the sun on the best of days
			}
			vec2 q = (vec2(x, p.y) - c) / big;
			if (abs(q.x) > 1.9 || abs(q.y) > 1.3) {
				continue;
			}
			q += (vec2(noise(q * 7.0 + cell), noise(q * 7.0 + cell + 40.0)) - 0.5) * 0.07;
			float tone;
			float d = cumulus(q, cell + l * 50.0, tone);
			float body = smoothstep(0.012, -0.012, d);
			float shade = smoothstep(-0.25, 0.75, tone + (noise(q * 4.0) - 0.5) * 0.5);
			shade = mix(shade, floor(shade * 3.0 + 0.5) / 3.0, 0.75);
			vec3 bright = mix(vec3(1.0, 0.975, 0.91), vec3(0.60, 0.65, 0.69), smoothstep(0.30, 1.0, storm));
			vec3 dim = mix(vec3(0.70, 0.79, 0.87), vec3(0.20, 0.25, 0.31), smoothstep(0.15, 0.95, storm));
			bright = mix(bright, bright * vec3(0.42, 0.46, 0.68), night);
			dim = mix(dim, dim * vec3(0.34, 0.38, 0.58), night);
			col = mix(col, mix(mix(bright, dim, shade), low, (1.0 - l / 2.0) * 0.30), body * smoothstep(1.02, 0.94, up));
		}
	}
	// rain in slanting strokes
	float wet = smoothstep(0.62, 0.9, storm);
	if (wet > 0.0) {
		vec2 r = vec2(p.x * 30.0 + p.y * 9.0, p.y * 3.2 - clock * 2.6);
		float lane = hash(vec2(floor(r.x), 3.0));
		float drop = smoothstep(0.34, 0.0, abs(fract(r.x) - 0.5)) * step(0.55, fract(r.y + lane * 7.0)) * step(0.35, lane);
		col = mix(col, vec3(0.80, 0.87, 0.92) * mix(1.0, 0.6, night), drop * wet * 0.34);
	}
	// the sea
	float swell = mix(0.004, 0.022, storm);
	float edge = sea_level + sin(p.x * 9.0 + clock * 0.9) * swell + sin(p.x * 21.0 - clock * 1.3) * swell * 0.5;
	if (UV.y > edge) {
		float deep = (UV.y - edge) / (1.0 - sea_level);
		vec3 near = mix(mix(vec3(0.07, 0.38, 0.47), vec3(0.11, 0.20, 0.25), storm), vec3(0.04, 0.09, 0.20), night * 0.8);
		vec3 far = mix(mix(vec3(0.30, 0.66, 0.68), vec3(0.28, 0.37, 0.41), storm), vec3(0.14, 0.20, 0.38), night * 0.8);
		col = mix(far, near, clamp(deep * 1.2, 0.0, 1.0));
		float crest = noise(vec2(p.x * 11.0 + sin(clock * 0.5) * 0.6, deep * 7.0 - clock * 0.25));
		col = mix(col, far * 1.25 + 0.05, smoothstep(0.70, 0.76, crest) * 0.55);
		float glitter = smoothstep(0.17, 0.0, abs(p.x - at.x) - deep * 0.05) * smoothstep(0.52, 0.62, crest) * calm * calm;
		col = mix(col, disc, glitter * 0.75);
	}
	col *= 0.965 + 0.07 * noise(UV * area * 0.9);  // the tooth of the paint
	COLOR = vec4(col, 1.0);
}
