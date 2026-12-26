shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Material único de todos os modelos voxel.
// COLOR = cor do voxel já com AO; UV.x = brilho (emissão); UV.y = rugosidade.

uniform float energia_brilho = 3.0;
// Clarão branco ao levar dano (por instância, controlado pelo RigVoxel).
instance uniform float flash = 0.0;

void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(1.0), flash * 0.8);
	ROUGHNESS = UV.y;
	SPECULAR = 0.45;
	EMISSION = COLOR.rgb * UV.x * energia_brilho + vec3(1.0, 0.92, 0.85) * flash * 1.2;
}
