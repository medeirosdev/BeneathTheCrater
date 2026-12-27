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
// O relevo sai das derivadas de tela (dFdx/dFdy) da altura: 4 ruídos por
// pixel no lugar de 13 (antes eram 3 fbm extras só para o gradiente).
vec2 sp_detalhe(vec3 p, vec3 n, out vec3 n_saida) {
	float k = detalhe_superficie;
	if (k < 0.01) {
		n_saida = n;
		return vec2(0.0);
	}
	float base = sp_fbm(p * 7.0);
	// chão (virado para cima) tem relevo bem marcado; paredes, mais leve
	float chao = smoothstep(0.6, 0.9, n.y);
	float altura = base * mix(0.05, 0.14, chao) * k / 7.0;
	vec3 dpdx = dFdx(p);
	vec3 dpdy = dFdy(p);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad_sup = sign(det) * (dFdx(altura) * r1 + dFdy(altura) * r2);
	n_saida = normalize(abs(det) * n - grad_sup);
	if (any(isnan(n_saida))) {
		n_saida = n;
	}
	float fino = sp_ruido(p * 31.0);
	return vec2((base - 0.5) * 2.0 * k, (fino - 0.5) * k);
}
