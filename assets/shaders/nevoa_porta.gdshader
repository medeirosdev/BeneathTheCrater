shader_type spatial;
// Parede de névoa no vão da porta: luz branca densa, escorrendo devagar.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.86, 0.9, 1.0, 1.0);
uniform float forca = 0.6;
uniform float semente = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.3 + semente;
	float n = fbm(vec2(uv.x * 3.0 + t * 0.5, uv.y * 2.2 + t * 1.1)) * 0.6
		+ fbm(vec2(uv.x * 6.5 - t * 0.8, uv.y * 4.5 + t * 0.4)) * 0.4;
	float veio = smoothstep(0.55, 0.85, fbm(vec2(uv.x * 2.0 - t * 0.3, uv.y * 7.0 + t * 1.6)));
	float borda = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x) * smoothstep(0.0, 0.2, uv.y);
	float chao = mix(1.0, 1.25, smoothstep(0.6, 1.0, uv.y));
	ALBEDO = cor.rgb * (0.85 + 0.45 * n + 0.6 * veio);
	ALPHA = clamp(forca * (0.35 + 0.8 * n + 0.4 * veio) * borda * chao, 0.0, 0.92);
}
