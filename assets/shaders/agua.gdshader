shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

// Água subterrânea da cratera: escura no fundo, turquesa no raso, com refração,
// espuma nas bordas, ondas suaves e um brilho interno fraco.

group_uniforms cor;
uniform vec3 cor_raso : source_color = vec3(0.16, 0.72, 0.74);
uniform vec3 cor_fundo : source_color = vec3(0.01, 0.06, 0.11);
uniform float profundidade_max = 1.2;
uniform float brilho_interno = 0.25;

group_uniforms superficie;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float escala_normal = 0.35;
uniform vec2 velocidade_a = vec2(0.03, 0.012);
uniform vec2 velocidade_b = vec2(-0.018, 0.026);
uniform float forca_normal = 0.55;
uniform float amplitude_onda = 0.025;
uniform float refracao = 0.035;

group_uniforms espuma;
uniform sampler2D ruido_espuma : filter_linear_mipmap, repeat_enable;
uniform vec3 cor_espuma : source_color = vec3(0.82, 0.95, 1.0);
uniform float largura_espuma = 0.18;

uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D profundidade : hint_depth_texture, filter_nearest;

varying vec3 pos_mundo;

float onda(vec2 p, float t) {
	return sin(p.x * 2.1 + t * 1.1) * 0.5
		+ sin(p.y * 2.7 - t * 0.9) * 0.35
		+ sin((p.x + p.y) * 4.3 + t * 1.7) * 0.15;
}

float distancia_cena(vec2 uv, mat4 inv_proj) {
	float d = texture(profundidade, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += onda(pos_mundo.xz, TIME) * amplitude_onda;
}

void fragment() {
	vec2 uv_a = pos_mundo.xz * escala_normal + TIME * velocidade_a;
	vec2 uv_b = pos_mundo.xz * escala_normal * 1.6 + TIME * velocidade_b;
	vec3 n = normalize(texture(normal_a, uv_a).rgb + texture(normal_b, uv_b).rgb - 1.0);
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = forca_normal;

	float dist_superficie = -VERTEX.z;
	float coluna = max(distancia_cena(SCREEN_UV, INV_PROJECTION_MATRIX) - dist_superficie, 0.0);

	// Refração: desloca a amostra da tela; descarta se pegar algo na frente da água.
	vec2 desvio = n.xy * refracao * clamp(coluna * 2.0, 0.0, 1.0);
	vec2 uv_ref = SCREEN_UV + desvio;
	float coluna_ref = distancia_cena(uv_ref, INV_PROJECTION_MATRIX) - dist_superficie;
	if (coluna_ref < 0.0) {
		uv_ref = SCREEN_UV;
	} else {
		coluna = coluna_ref;
	}

	float prof = clamp(coluna / profundidade_max, 0.0, 1.0);
	vec3 fundo = textureLod(tela, uv_ref, 0.0).rgb;
	vec3 tom = mix(cor_raso, cor_fundo, pow(prof, 0.6));
	vec3 visto = mix(fundo * cor_raso * 1.6, tom, smoothstep(0.0, 0.85, prof));

	// Espuma nas bordas, quebrada por ruído.
	float borda = 1.0 - clamp(coluna / largura_espuma, 0.0, 1.0);
	float r = texture(ruido_espuma, uv_a * 3.0).r;
	float espuma = smoothstep(0.55, 0.8, borda + r * 0.6 - 0.3);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 reflexo = vec3(0.10, 0.16, 0.24) * fresnel;

	ALBEDO = mix(tom * 0.15, cor_espuma, espuma);
	EMISSION = visto * (1.0 - espuma) + cor_raso * brilho_interno * (1.0 - prof) + reflexo + cor_espuma * espuma * 0.35;
	ROUGHNESS = mix(0.04, 0.6, espuma);
	SPECULAR = 0.6;
	ALPHA = 1.0;
}
