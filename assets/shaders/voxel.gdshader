shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Material único de todos os modelos voxel.
// COLOR = cor do voxel já com AO; UV.x = brilho (emissão); UV.y = rugosidade.

uniform float energia_brilho = 3.0;
// Brilho global (scripts/ui/visual.gd): multiplica toda a emissão dos voxels.
global uniform float brilho_emissao;
// Clarão branco ao levar dano (por instância, controlado pelo RigVoxel).
instance uniform float flash = 0.0;
// Aura elemental (rgb = cor, a = força): bolsa encantada, inimigo em chamas/congelado.
instance uniform vec4 aura = vec4(0.0);
// Tinta do material (rgb = cor, a = quanto tinge): bolsas de couro, seda etc.
instance uniform vec4 tinta = vec4(0.0);

global uniform float molhado;

varying vec3 pos_mundo;
varying vec3 normal_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float poca_ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)),
		dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec3 base = mix(COLOR.rgb, tinta.rgb * (0.4 + 1.6 * dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), tinta.a);
	float rug = UV.y;
	// chuva: poças escuras e lisas no chão (só calcula quando está molhado)
	if (molhado > 0.0) {
		float poca = molhado * smoothstep(0.6, 0.9, normal_mundo.y) * smoothstep(0.35, 0.6, poca_ruido(pos_mundo.xz * 1.3) + 0.25);
		base *= 1.0 - poca * 0.35;
		rug = mix(rug, 0.06, poca);
	}
	ALBEDO = mix(mix(base, aura.rgb, aura.a * 0.35), vec3(1.0), flash * 0.8);
	ROUGHNESS = rug;
	SPECULAR = 0.45;
	EMISSION = COLOR.rgb * UV.x * energia_brilho * brilho_emissao + vec3(1.0, 0.92, 0.85) * flash * 1.2
		+ aura.rgb * aura.a * (0.6 + 1.4 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0));
}
