shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Material único de todos os modelos voxel.
// COLOR = cor do voxel já com AO; UV.x = brilho (emissão); UV.y = rugosidade.

uniform float energia_brilho = 3.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV.y;
	SPECULAR = 0.45;
	EMISSION = COLOR.rgb * UV.x * energia_brilho;
}
