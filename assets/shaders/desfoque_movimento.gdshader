shader_type canvas_item;
// Desfoque de movimento na tela: borra na direção em que a câmera anda
// (e um pouco para fora do centro nos trancos fortes).

uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform vec2 velocidade = vec2(0.0);
uniform float radial = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = velocidade + (uv - 0.5) * radial;
	float forca = length(dir);
	if (forca < 0.0005) {
		COLOR = texture(tela, uv);
	} else {
		vec4 soma = vec4(0.0);
		float peso = 0.0;
		for (int i = 0; i < 10; i++) {
			float k = float(i) / 9.0 - 0.5;
			float w = 1.0 - abs(k);
			soma += texture(tela, uv + dir * k) * w;
			peso += w;
		}
		COLOR = soma / peso;
	}
}
