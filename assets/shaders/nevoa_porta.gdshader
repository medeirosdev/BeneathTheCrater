shader_type spatial;
// Cortina de névoa no vão da porta (estilo "porta de chefe"): véu translúcido
// em camadas, com fiapos que sobem e se torcem devagar. Mais densa embaixo,
// some nas bordas e no topo, e quase transparente vista de lado.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.86, 0.9, 1.0, 1.0);
uniform float forca = 0.6;
uniform float semente = 0.0;
// 0 = camada de trás (mais larga e calma), 1 = da frente (fiapos finos)
uniform float camada = 0.0;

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
	for (int i = 0; i < 3; i++) {
		v += a * ruido(p);
		p = p * 2.07 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v / 0.875;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.22 + semente;
	// torção: o ruído empurra o próprio ruído (redemoinho lento)
	vec2 q = vec2(uv.x * 2.2, uv.y * 1.6);
	vec2 torcao = vec2(fbm(q + vec2(0.0, t * 0.9)), fbm(q + vec2(5.2, t * 0.7)));
	vec2 r = q + torcao * 1.4 + vec2(0.0, t * (1.1 + camada * 0.6));
	float n = fbm(r * mix(1.0, 1.8, camada));
	// fiapos verticais finos subindo
	float fio = fbm(vec2(uv.x * 9.0 + torcao.x * 2.0, uv.y * 1.2 + t * 1.8));
	fio = smoothstep(0.55, 0.8, fio);
	float dens = smoothstep(0.38, 0.78, n) * 0.85 + fio * 0.4 * camada;
	// forma: bordas suaves, topo esmaece, base acumula
	float lados = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x);
	float topo = smoothstep(0.02, 0.45, uv.y);
	float base = 1.0 + smoothstep(0.65, 1.0, uv.y) * 0.6;
	// vista de lado vira uma linha dura: esmaece com o ângulo
	float frente = mix(0.35, 1.0, abs(dot(NORMAL, VIEW)));
	ALBEDO = cor.rgb * (0.5 + 0.55 * n + 0.35 * fio);
	ALPHA = clamp(forca * (0.05 + dens * 0.7) * lados * topo * base * frente, 0.0, 0.7);
}
