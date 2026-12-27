class_name EfeitosTela
extends Node
## Acabamento visual da exploração (ligado conforme a qualidade gráfica):
##   - sombras suaves (filtro leve, sem PCSS)
##   - correção de cor (contraste, saturação, sombras frias e luzes quentes)
##   - poeira/brasas flutuando no ar (partículas de ambiente)

var _env: Environment
var _camera: Camera3D
var _poeira: GPUParticles3D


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
	_criar_poeira()
	aplicar_qualidade()


## Poeira e cinzas boiando no ar, iluminadas pelas tochas (segue a câmera).
func _criar_poeira() -> void:
	_poeira = GPUParticles3D.new()
	_poeira.amount = 160
	_poeira.lifetime = 9.0
	_poeira.preprocess = 9.0
	_poeira.visibility_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 10, 28))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 2.2, 9)
	pm.direction = Vector3(0.3, 0.2, 0.1)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.12
	pm.gravity = Vector3(0, -0.01, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	var vida := Gradient.new()
	vida.set_color(0, Color(1, 1, 1, 0))
	vida.add_point(0.2, Color(1, 1, 1, 1))
	vida.add_point(0.8, Color(1, 1, 1, 1))
	vida.set_color(vida.get_point_count() - 1, Color(1, 1, 1, 0))
	var tex_vida := GradientTexture1D.new()
	tex_vida.gradient = vida
	pm.color_ramp = tex_vida
	_poeira.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.85, 0.85, 0.9, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.55, 0.65)
	mat.emission_energy_multiplier = 0.25
	quad.material = mat
	_poeira.draw_pass_1 = quad
	add_child(_poeira)


## Liga/desliga cada efeito pela qualidade (Baixa / Média / Alta).
func aplicar_qualidade() -> void:
	var q := Graficos.atual()
	# SSR, SSIL, céu com reflexos e sonda saíram: pesavam demais
	_env.ssr_enabled = false
	_env.ssil_enabled = false
	_poeira.visible = q >= 1
	_poeira.amount = [60, 100, 160][q]
	RenderingServer.global_shader_parameter_set("detalhe_superficie", [0.0, 0.7, 1.0][q])
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])


## Sombras suaves nas luzes abaixo de `raiz`.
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


func _process(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	_poeira.global_position = _camera.global_position + (-_camera.global_basis.z) * 10.0
