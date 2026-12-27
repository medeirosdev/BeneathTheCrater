class_name EfeitosTela
extends Node
## Acabamento visual da exploração (ligado conforme a qualidade gráfica):
##   - sombras com borda dura (o filtro suave pesava)
##   - correção de cor (contraste, saturação, sombras frias e luzes quentes)

var _env: Environment
var _camera: Camera3D


static func criar(pai: Node, env: Environment, camera: Camera3D) -> EfeitosTela:
	var ef := EfeitosTela.new()
	ef.name = "EfeitosTela"
	ef._env = env
	ef._camera = camera
	pai.add_child(ef)
	ef._montar()
	return ef


func _montar() -> void:
	# correção de cor geral
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.0
	_env.adjustment_contrast = 1.1
	_env.adjustment_saturation = 1.14
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.045, 0.08))
	grad.add_point(0.35, Color(0.3, 0.36, 0.44))
	grad.add_point(0.7, Color(0.76, 0.72, 0.66))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 0.95, 0.86))
	var lut := GradientTexture1D.new()
	lut.gradient = grad
	lut.width = 256
	_env.adjustment_color_correction = lut
	aplicar_qualidade()


## Liga/desliga cada efeito pela qualidade (Baixa / Média / Alta).
func aplicar_qualidade() -> void:
	# SSR, SSIL, céu com reflexos, sonda, relevo procedural, poeira e
	# sombra suave saíram: pesavam demais
	_env.ssr_enabled = false
	_env.ssil_enabled = false
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)


## Ajuste das luzes abaixo de `raiz`.
static func ajustar_luzes(raiz: Node) -> void:
	for luz: Light3D in raiz.find_children("*", "Light3D", true, false):
		if luz.has_meta("ajustada"):
			continue
		luz.set_meta("ajustada", true)
		if luz is DirectionalLight3D:
			# sem PCSS (tamanho de luz 0): o filtro suave já borra a borda
			luz.light_angular_distance = 0.0
			luz.shadow_blur = 1.5
		else:
			# tamanho 0: sem PCSS (caro) e sem "sol" refletido na água
			luz.light_size = 0.0
			luz.shadow_blur = 1.8
			luz.light_specular = minf(luz.light_specular, 0.35)
