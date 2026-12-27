class_name EfeitosTela
extends Node
## Acabamento visual da exploração (ligado conforme a qualidade gráfica):
##   - céu procedural "HDRI" com luzes: luz ambiente e reflexos
##   - SSR (reflexo no chão molhado/água), SSIL, SSAO afinado
##   - sombras suaves (PCSS) e luz volumétrica com dispersão na névoa
##   - correção de cor (contraste, saturação, sombras frias e luzes quentes)
##   - desfoque de movimento na tela (segue a câmera)
##   - poeira/brasas flutuando no ar (partículas de ambiente)

var _env: Environment
var _camera: Camera3D
var _camada: CanvasLayer
var _mat_desfoque: ShaderMaterial
var _cam_antes := Vector3.INF
var _cam_ok := false
var _vel_tela := Vector2.ZERO
var tranco := 0.0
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
	# céu com luzes (não aparece de fundo: só ilumina e reflete)
	var ceu := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/ceu_caverna.gdshader")
	ceu.sky_material = mat
	ceu.radiance_size = Sky.RADIANCE_SIZE_256
	ceu.process_mode = Sky.PROCESS_MODE_QUALITY
	_env.sky = ceu
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.35
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# oclusão de ambiente mais rica
	_env.ssao_radius = 0.9
	_env.ssao_intensity = 2.0
	_env.ssao_power = 1.6
	_env.ssao_detail = 0.6
	_env.ssao_light_affect = 0.15
	_env.ssil_radius = 4.0
	_env.ssil_intensity = 0.9
	# reflexo no chão/água (espelho na tela)
	_env.ssr_max_steps = 64
	_env.ssr_fade_in = 0.15
	_env.ssr_fade_out = 2.0
	_env.ssr_depth_tolerance = 0.25
	# névoa que espalha a luz das tochas e fogueiras
	_env.volumetric_fog_anisotropy = 0.6
	_env.volumetric_fog_ambient_inject = 0.25
	_env.volumetric_fog_length = 48.0
	_env.volumetric_fog_detail_spread = 1.6
	_env.volumetric_fog_temporal_reprojection_enabled = true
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
	# desfoque de movimento: por cima do 3D, por baixo do HUD
	_camada = CanvasLayer.new()
	_camada.layer = 0
	add_child(_camada)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat_desfoque = ShaderMaterial.new()
	_mat_desfoque.shader = load("res://assets/shaders/desfoque_movimento.gdshader")
	rect.material = _mat_desfoque
	_camada.add_child(rect)
	_criar_poeira()
	aplicar_qualidade()


## Poeira e cinzas boiando no ar, iluminadas pelas tochas (segue a câmera).
func _criar_poeira() -> void:
	_poeira = GPUParticles3D.new()
	_poeira.amount = 380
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
	_env.ssr_enabled = q >= 2
	_env.ssil_enabled = q >= 2
	_env.volumetric_fog_temporal_reprojection_enabled = q >= 2
	_camada.visible = q >= 1
	_poeira.amount = [120, 260, 380][q]
	RenderingServer.global_shader_parameter_set("detalhe_superficie", [0.4, 0.8, 1.0][q])
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])


## Sombras suaves e luz volumétrica nas luzes abaixo de `raiz`.
static func ajustar_luzes(raiz: Node) -> void:
	for luz: Light3D in raiz.find_children("*", "Light3D", true, false):
		if luz.has_meta("ajustada"):
			continue
		luz.set_meta("ajustada", true)
		if luz is DirectionalLight3D:
			luz.light_angular_distance = 2.0
			luz.shadow_blur = 1.5
		else:
			# tamanho pequeno: sombra macia sem virar "sol" refletido na água
			luz.light_size = 0.06
			luz.shadow_blur = 1.8
			luz.light_specular = minf(luz.light_specular, 0.35)
			# fogo e tochas espalham luz na névoa (raios)
			var quente := luz.light_color.r > luz.light_color.b + 0.2
			luz.light_volumetric_fog_energy = 2.2 if quente else 1.2


func _process(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	_poeira.global_position = _camera.global_position + (-_camera.global_basis.z) * 10.0
	var pos := _camera.global_position
	if not _cam_ok or delta <= 0.0:
		_cam_ok = true
		_cam_antes = pos
		return
	var desloc := pos - _cam_antes
	_cam_antes = pos
	# desloca em tela: projeta o movimento nos eixos da câmera
	var dx := desloc.dot(_camera.global_basis.x)
	var dy := desloc.dot(_camera.global_basis.y)
	var v := Vector2(-dx, dy) / maxf(delta, 0.001) * 0.0011
	if v.length() > 0.02:
		v = v.normalized() * 0.02
	_vel_tela = _vel_tela.lerp(v, minf(1.0, delta * 14.0))
	tranco = move_toward(tranco, 0.0, delta * 1.5)
	_mat_desfoque.set_shader_parameter("velocidade", _vel_tela)
	_mat_desfoque.set_shader_parameter("radial", tranco * 0.03)
