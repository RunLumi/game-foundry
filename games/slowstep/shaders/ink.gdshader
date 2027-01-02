shader_type canvas_item;
// One sheet of handmade paper. The mask says, for each place, whether a step has painted it (r), how
// clear the ink is (g: 1 clear, 0.5 pale, 0 blot), how far it lies from the newest step (b) and
// whether it has dried (a: 1 for every step but the newest).
uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec2 sheet = vec2(380.0, 470.0);
uniform vec4 paper : source_color = vec4(0.945, 0.925, 0.859, 1.0);
uniform float margin = 12.0;
uniform float bloom = 1.0;
uniform float contrast = 1.0;

void fragment() {
	vec2 px = UV * sheet;
	float coarse = texture(grain, px / 190.0).r;
	float coarse2 = texture(grain, px / 190.0 + vec2(0.37, 0.61)).r;
	float fine = texture(grain, px / 61.0).r;
	vec2 inner = sheet - 2.0 * margin;
	vec2 q = (px - margin) / inner;
	vec4 k = texture(mask, clamp(q + (vec2(coarse, coarse2) - 0.5) * 0.07, 0.008, 0.992));
	float wet = k.r * max(k.a, clamp((bloom * 1.4 - k.b) / 0.35, 0.0, 1.0));
	float border = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y)) + (coarse - 0.5) * 0.03;
	wet *= smoothstep(-0.004, 0.02, border);
	wet = smoothstep(0.28, 0.72, wet + (fine - 0.5) * 0.45 * (1.0 - abs(2.0 * wet - 1.0)));
	// The square painting covers the sheet; what does not fit is cut off evenly.
	vec2 uv = q;
	if (inner.x < inner.y) {
		uv.x = 0.5 + (q.x - 0.5) * inner.x / inner.y;
	} else {
		uv.y = 0.5 + (q.y - 0.5) * inner.y / inner.x;
	}
	vec3 clear_ink = texture(art, uv).rgb;
	vec3 pale = mix(paper.rgb, textureLod(art, uv + (fine - 0.5) * 0.01, 3.0).rgb, 0.45);
	vec3 run = mix(paper.rgb, textureLod(art, uv + (coarse - 0.5) * 0.09, 4.5).rgb * 0.84, 0.9);
	vec3 ink = mix(run, pale, smoothstep(0.1, 0.4, k.g));
	ink = mix(ink, clear_ink, smoothstep(0.6, 0.9, k.g));
	ink = clamp((ink - 0.62) * contrast + 0.62, 0.0, 1.0);
	ink *= 1.0 - 0.16 * 4.0 * wet * (1.0 - wet);
	vec3 blank = paper.rgb * (0.985 + 0.03 * fine);
	float edge = min(min(px.x, sheet.x - px.x), min(px.y, sheet.y - px.y)) + (fine - 0.5) * 3.0;
	COLOR = vec4(mix(blank, ink, wet), smoothstep(1.0, 2.6, edge));
}
