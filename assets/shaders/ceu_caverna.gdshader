shader_type sky;
// "HDRI" procedural da cratera: breu frio, a boca da cratera lá no alto
// (luz fria forte) e brasas/lampiões quentes no horizonte. Não aparece como
// fundo (a câmera só vê o chão): serve para luz ambiente e reflexos.

uniform vec3 cor_alto : source_color = vec3(0.10, 0.14, 0.22);
uniform vec3 cor_horizonte : source_color = vec3(0.16, 0.12, 0.10);
uniform vec3 cor_chao : source_color = vec3(0.03, 0.03, 0.04);
uniform vec3 cor_boca : source_color = vec3(0.75, 0.85, 1.0);
uniform vec3 cor_brasa : source_color = vec3(1.0, 0.55, 0.22);
uniform float energia = 0.6;

float mancha(vec3 d, vec3 centro, float tam) {
	return pow(max(dot(d, normalize(centro)), 0.0), tam);
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 cor = mix(cor_horizonte, cor_alto, smoothstep(0.0, 0.8, h));
	cor = mix(cor, cor_chao, smoothstep(0.0, -0.4, h));
	// boca da cratera: disco de luz fria quase no zênite
	cor += cor_boca * (mancha(d, vec3(0.2, 1.0, 0.1), 60.0) * 0.9 + mancha(d, vec3(0.2, 1.0, 0.1), 8.0) * 0.25);
	// lampiões/brasas em volta, perto do horizonte
	for (int i = 0; i < 5; i++) {
		float a = float(i) * 1.2566 + 0.4;
		vec3 c = vec3(cos(a), 0.12 + 0.05 * float(i % 2), sin(a));
		cor += cor_brasa * (mancha(d, c, 220.0) * 0.8 + mancha(d, c, 30.0) * 0.1);
	}
	COLOR = cor * energia;
}
