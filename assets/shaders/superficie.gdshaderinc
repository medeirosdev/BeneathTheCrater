// Detalhe procedural das superfícies voxel (incluído por voxel e voxel_rig):
// ruído que varia a cor, mapa de normais (relevo de pedra, mais forte no chão)
// e mapa de rugosidade. "detalhe_superficie" (0..1) vem da qualidade gráfica.
global uniform float detalhe_superficie;

float sp_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float sp_ruido(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(sp_hash(i), sp_hash(i + vec3(1, 0, 0)), f.x),
			mix(sp_hash(i + vec3(0, 1, 0)), sp_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(sp_hash(i + vec3(0, 0, 1)), sp_hash(i + vec3(1, 0, 1)), f.x),
			mix(sp_hash(i + vec3(0, 1, 1)), sp_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float sp_fbm(vec3 p) {
	return sp_ruido(p) * 0.55 + sp_ruido(p * 2.13) * 0.3 + sp_ruido(p * 4.37) * 0.15;
}

// p = posição (mundo ou local), n = normal no mesmo espaço.
// Devolve: x = variação de cor (-1..1), y = variação de rugosidade, e em
// n_saida a normal com relevo (mesmo espaço de n).
vec2 sp_detalhe(vec3 p, vec3 n, out vec3 n_saida) {
	float k = detalhe_superficie;
	vec3 q = p * 7.0;
	float base = sp_fbm(q);
	float e = 0.06;
	vec3 grad = vec3(sp_fbm(q + vec3(e, 0, 0)) - base, sp_fbm(q + vec3(0, e, 0)) - base, sp_fbm(q + vec3(0, 0, e)) - base) / e;
	grad -= n * dot(grad, n);
	// chão (virado para cima) tem relevo bem marcado; paredes, mais leve
	float chao = smoothstep(0.6, 0.9, n.y);
	float forca = mix(0.05, 0.14, chao) * k;
	n_saida = normalize(n - grad * forca);
	float fino = sp_ruido(p * 31.0);
	return vec2((base - 0.5) * 2.0 * k, (fino - 0.5) * k);
}
