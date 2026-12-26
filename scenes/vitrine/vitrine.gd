extends Node3D
## Vitrine dos primeiros modelos: um diorama de um andar da cratera.
##
## Controles: arrastar o mouse gira, roda dá zoom, WASD move, Q/E gira,
## Tab foca o próximo modelo, R volta à visão geral, L mostra/esconde nomes.
## Captura de tela: godot --path . res://scenes/vitrine/vitrine.tscn -- --captura=/tmp/x.png [--foco=N]

const PIVO_INICIAL := Vector3(0.0, 0.6, 0.0)
const DIST_INICIAL := 18.0

var _camera: Camera3D
var _pivo := PIVO_INICIAL
var _pivo_alvo := PIVO_INICIAL
var _yaw := deg_to_rad(38.0)
var _pitch := deg_to_rad(-33.0)
var _dist := DIST_INICIAL
var _dist_alvo := DIST_INICIAL
var _arrastando := false

var _focos: Array[Dictionary] = []
var _foco_atual := -1
var _rotulos: Array[Label3D] = []

var _luz_fogo: OmniLight3D
var _chama: MeshInstance3D
var _luzes_tocha: Array[OmniLight3D] = []
var _tempo := 0.0

var _captura := ""
var _modelo_solo := ""
var _quadros := 0


func _ready() -> void:
	_ler_argumentos()
	if not _modelo_solo.is_empty():
		_montar_modelo_solo()
		return
	_criar_ambiente()
	_criar_base()
	_criar_sala()
	_criar_agua()
	_criar_objetos()
	_criar_particulas()
	_criar_camera()
	if _captura.is_empty():
		_criar_hud()


# --- Montagem -----------------------------------------------------------------

func _criar_ambiente() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#06080c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5a6f8f")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color("#8899b0")
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 40.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Luz fria e fraca vinda da abertura da cratera, lá no alto
	var lua := DirectionalLight3D.new()
	lua.rotation_degrees = Vector3(-58, 28, 0)
	lua.light_color = Color("#7f9fd8")
	lua.light_energy = 0.15
	lua.shadow_enabled = true
	add_child(lua)

	# Feixe de luz caindo sobre a água (aparece na névoa volumétrica)
	var feixe := SpotLight3D.new()
	feixe.position = Vector3(3.0, 10.0, -2.0)
	feixe.rotation_degrees = Vector3(-90, 0, 0)
	feixe.spot_angle = 16.0
	feixe.spot_range = 16.0
	feixe.light_color = Color("#a9cfff")
	feixe.light_energy = 9.0
	feixe.light_volumetric_fog_energy = 2.5
	feixe.shadow_enabled = true
	add_child(feixe)


func _criar_base() -> void:
	var rocha := Color("#34353d")
	var rocha_fundo := Color("#26262c")
	_bloco(Vector3(-0.2, -1.6, -0.2), Vector3(10.4, 1.2, 8.4), rocha_fundo)
	_bloco(Vector3(-2.2, -0.5, -0.2), Vector3(6.4, 1.0, 8.4), rocha)   # x -5.4..1
	_bloco(Vector3(3.0, -0.5, 2.0), Vector3(4.0, 1.0, 4.0), rocha)     # x 1..5, z 0..4
	_bloco(Vector3(3.0, -0.5, -4.2), Vector3(4.0, 1.0, 0.4), rocha)    # faixa atrás do tanque


func _criar_sala() -> void:
	var pisos: Array[ArrayMesh] = [ModelosVoxel.chao_pedra(1), ModelosVoxel.chao_pedra(2), ModelosVoxel.chao_pedra(3)]
	var i := 0
	for x in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		for z in [-3.0, -1.0, 1.0, 3.0]:
			if x > 1.0 and z < 0.0:
				continue  # o tanque de água ocupa esse canto
			_instanciar(pisos[i % 3], Vector3(x, 0, z), 90.0 * (i % 4))
			i += 1

	var paredes: Array[ArrayMesh] = [ModelosVoxel.parede_pedra(1), ModelosVoxel.parede_pedra(2), ModelosVoxel.parede_pedra(3)]
	var j := 0
	for x in [-4.0, -2.0, 2.0, 4.0]:
		_instanciar(paredes[j % 3], Vector3(x, 0, -4.15), 0.0)
		j += 1
	for z in [-3.0, -1.0, 1.0, 3.0]:
		_instanciar(paredes[j % 3], Vector3(-5.15, 0, z), 90.0)
		j += 1
	_rotulo("Parede de pedra", Vector3(-4.0, 3.3, -4.0))

	_adicionar("porta_selada", Vector3(0, 0, -4.25), 0.0, "Porta Selada", 3.0, 7.0)
	var selo := OmniLight3D.new()
	selo.position = Vector3(0, 1.3, -3.4)
	selo.light_color = Color("#59e1ff")
	selo.light_energy = 1.2
	selo.omni_range = 3.5
	add_child(selo)

	_adicionar("pilar", Vector3(-5.2, 0, -4.2), 0.0, "", 3.0, 7.0)
	_adicionar("pilar", Vector3(5.0, 0, -4.2), 0.0, "Pilar", 3.0, 7.0)
	_adicionar("pilar", Vector3(-5.2, 0, 4.0), 0.0, "", 3.0, 7.0)

	_tocha(Vector3(-2.5, 1.6, -3.82), 0.0)
	_tocha(Vector3(2.5, 1.6, -3.82), 0.0)
	_tocha(Vector3(-4.82, 1.6, 0.0), 90.0)


func _criar_agua() -> void:
	_adicionar("tanque_agua", Vector3(3.0, -1.0, -2.0), 0.0, "Água", 1.3, 7.0)

	var normal_a := NoiseTexture2D.new()
	normal_a.seamless = true
	normal_a.as_normal_map = true
	normal_a.bump_strength = 6.0
	normal_a.width = 512
	normal_a.height = 512
	normal_a.noise = FastNoiseLite.new()
	(normal_a.noise as FastNoiseLite).frequency = 0.012
	var normal_b := normal_a.duplicate() as NoiseTexture2D
	normal_b.noise = FastNoiseLite.new()
	(normal_b.noise as FastNoiseLite).seed = 7
	(normal_b.noise as FastNoiseLite).frequency = 0.02
	var ruido := NoiseTexture2D.new()
	ruido.seamless = true
	ruido.noise = FastNoiseLite.new()
	(ruido.noise as FastNoiseLite).frequency = 0.03

	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/agua.gdshader")
	mat.set_shader_parameter("normal_a", normal_a)
	mat.set_shader_parameter("normal_b", normal_b)
	mat.set_shader_parameter("ruido_espuma", ruido)

	var plano := PlaneMesh.new()
	plano.size = Vector2(3.6, 3.6)
	plano.subdivide_width = 48
	plano.subdivide_depth = 48
	plano.material = mat
	var agua := MeshInstance3D.new()
	agua.mesh = plano
	agua.position = Vector3(3.0, 0.1, -2.0)
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(agua)

	var luz_fundo := OmniLight3D.new()
	luz_fundo.position = Vector3(2.0, -0.4, -3.0)
	luz_fundo.light_color = Color("#8fe3ff")
	luz_fundo.light_energy = 1.0
	luz_fundo.omni_range = 2.5
	add_child(luz_fundo)


func _criar_objetos() -> void:
	# Fogueira: o coração da cena
	_adicionar("fogueira", Vector3(-1.2, 0.2, 1.0), 0.0, "Fogueira", 1.2, 4.5)
	_chama = _instanciar(ModelosVoxel.obter("chama"), Vector3(-1.2, 0.3, 1.0), 0.0)
	_luz_fogo = OmniLight3D.new()
	_luz_fogo.position = Vector3(-1.2, 0.9, 1.0)
	_luz_fogo.light_color = Color("#ff9a45")
	_luz_fogo.light_energy = 3.2
	_luz_fogo.omni_range = 8.0
	_luz_fogo.shadow_enabled = true
	add_child(_luz_fogo)

	var exp := _adicionar("explorador", Vector3(-2.3, 0.2, 0.0), 45.0, "Explorador", 2.2, 4.0)
	var lanterna := OmniLight3D.new()
	lanterna.position = Vector3(0.45, 0.2, 0.0)
	lanterna.light_color = Color("#ffb347")
	lanterna.light_energy = 0.8
	lanterna.omni_range = 2.0
	exp.add_child(lanterna)

	_adicionar("mercador", Vector3(-4.0, 0.2, 2.4), 75.0, "Mercador", 1.9, 4.0)
	_adicionar("caixote", Vector3(-4.5, 0.2, 3.5), 8.0, "Caixotes", 0.8, 4.0)
	_adicionar("caixote", Vector3(-4.45, 1.0, 3.45), 20.0, "", 0.8, 4.0)
	_adicionar("bau", Vector3(-4.3, 0.2, 1.0), 90.0, "Baú", 0.8, 3.5)
	_adicionar("saco_moedas", Vector3(-3.4, 0.2, 1.6), 0.0, "Moedas de ouro", 0.4, 2.5)

	_adicionar("golem_meteorito", Vector3(-2.2, 0.2, -2.5), 20.0, "Golem de Meteorito", 2.4, 6.0)
	var nucleo := OmniLight3D.new()
	nucleo.position = Vector3(-2.2, 1.6, -1.9)
	nucleo.light_color = Color("#ff8a3d")
	nucleo.light_energy = 1.0
	nucleo.omni_range = 2.5
	add_child(nucleo)

	_adicionar("rastejador_gelo", Vector3(2.4, 0.2, 1.3), -55.0, "Rastejador de Gelo", 1.2, 4.0)

	_adicionar("cristais_gelo", Vector3(4.4, 0.2, 0.6), 30.0, "Cristais de Gelo", 1.0, 4.0)
	_adicionar("cristais_gelo", Vector3(-4.4, 0.2, -3.3), 200.0, "", 1.0, 4.0)
	for pos in [Vector3(4.4, 0.7, 0.6), Vector3(-4.4, 0.7, -3.3)]:
		var luz := OmniLight3D.new()
		luz.position = pos
		luz.light_color = Color("#8fe3ff")
		luz.light_energy = 0.8
		luz.omni_range = 2.5
		add_child(luz)


func _criar_particulas() -> void:
	# Faíscas subindo da fogueira
	var faisca := CPUParticles3D.new()
	faisca.position = Vector3(-1.2, 0.7, 1.0)
	faisca.amount = 28
	faisca.lifetime = 1.8
	faisca.preprocess = 2.0
	faisca.mesh = _malha_particula(Color("#ffa040"), 0.035, 5.0)
	faisca.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	faisca.emission_sphere_radius = 0.25
	faisca.direction = Vector3.UP
	faisca.spread = 20.0
	faisca.initial_velocity_min = 0.5
	faisca.initial_velocity_max = 1.2
	faisca.gravity = Vector3(0, 0.3, 0)
	add_child(faisca)

	# Neve/poeira de gelo caindo da cratera
	var neve := CPUParticles3D.new()
	neve.position = Vector3(0, 7.0, 0)
	neve.amount = 350
	neve.lifetime = 12.0
	neve.preprocess = 12.0
	neve.mesh = _malha_particula(Color("#dbe8ff"), 0.025, 0.6)
	neve.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	neve.emission_box_extents = Vector3(5.5, 0.5, 4.5)
	neve.direction = Vector3.DOWN
	neve.spread = 15.0
	neve.initial_velocity_min = 0.1
	neve.initial_velocity_max = 0.3
	neve.gravity = Vector3(0.05, -0.35, 0)
	add_child(neve)


func _criar_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.far = 120.0
	add_child(_camera)
	_atualizar_camera()


func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	var titulo := Label.new()
	titulo.text = "BENEATH THE CRATER\nvitrine de modelos"
	titulo.position = Vector2(32, 24)
	titulo.add_theme_font_size_override("font_size", 26)
	titulo.add_theme_color_override("font_color", Color("#e9dfc8"))
	camada.add_child(titulo)
	var ajuda := Label.new()
	ajuda.text = "arrastar: girar   ·   roda: zoom   ·   WASD: mover   ·   Q/E: girar\nTab: próximo modelo   ·   R: visão geral   ·   L: nomes"
	ajuda.position = Vector2(32, 100)
	ajuda.add_theme_font_size_override("font_size", 15)
	ajuda.add_theme_color_override("font_color", Color("#9aa3b0"))
	camada.add_child(ajuda)


# --- Ajudantes ----------------------------------------------------------------

func _instanciar(malha: Mesh, pos: Vector3, rot_y_graus: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.position = pos
	mi.rotation_degrees.y = rot_y_graus
	add_child(mi)
	return mi


func _adicionar(nome: String, pos: Vector3, rot_y: float, rotulo: String, altura: float, dist_foco: float) -> Node3D:
	var mi: Node3D
	if CriaturasVoxel.existe(nome):
		mi = ModelosVoxel.rig(nome)
		mi.position = pos
		mi.rotation_degrees.y = rot_y
		add_child(mi)
	else:
		mi = _instanciar(ModelosVoxel.obter(nome), pos, rot_y)
	if not rotulo.is_empty():
		_rotulo(rotulo, pos + Vector3(0, altura + 0.35, 0))
		_focos.append({"nome": rotulo, "pos": pos + Vector3(0, altura * 0.5, 0), "dist": dist_foco})
	return mi


func _rotulo(texto: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = texto
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.004
	l.font_size = 40
	l.outline_size = 10
	l.modulate = Color("#f1e6cc")
	l.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(l)
	_rotulos.append(l)


func _tocha(pos: Vector3, rot_y: float) -> void:
	_instanciar(ModelosVoxel.obter("tocha"), pos, rot_y)
	var luz := OmniLight3D.new()
	luz.position = pos + Vector3(0, 0.5, 0) + Vector3(0, 0, 0.2).rotated(Vector3.UP, deg_to_rad(rot_y))
	luz.light_color = Color("#ff9a45")
	luz.light_energy = 1.4
	luz.omni_range = 4.0
	add_child(luz)
	_luzes_tocha.append(luz)


func _bloco(pos: Vector3, tamanho: Vector3, cor: Color) -> void:
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.roughness = 1.0
	caixa.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = caixa
	mi.position = pos
	add_child(mi)


func _malha_particula(cor: Color, tamanho: float, energia: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3.ONE * tamanho
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = energia
	m.material = mat
	return m


# --- Câmera e animação --------------------------------------------------------

func _atualizar_camera() -> void:
	var off := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
	_camera.position = _pivo + off
	_camera.look_at(_pivo)


func _focar(indice: int) -> void:
	if _focos.is_empty():
		return
	_foco_atual = wrapi(indice, 0, _focos.size())
	_pivo_alvo = _focos[_foco_atual]["pos"]
	_dist_alvo = _focos[_foco_atual]["dist"]


func _process(delta: float) -> void:
	_tempo += delta
	if _luz_fogo != null:
		_animar_fogo()
	_processar_camera(delta)


func _animar_fogo() -> void:
	var n := sin(_tempo * 13.0) * 0.5 + sin(_tempo * 7.3) * 0.3 + sin(_tempo * 23.0) * 0.2
	_luz_fogo.light_energy = 3.2 + n * 0.6
	_chama.scale = Vector3(1.0 + n * 0.04, 1.0 + n * 0.1, 1.0 + n * 0.04)
	for i in _luzes_tocha.size():
		_luzes_tocha[i].light_energy = 1.4 + sin(_tempo * (11.0 + i * 3.0) + i) * 0.2


func _processar_camera(delta: float) -> void:
	var mover := Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	if mover != Vector2.ZERO:
		var dir := Vector3(mover.x, 0, mover.y).rotated(Vector3.UP, _yaw)
		_pivo_alvo += dir * delta * maxf(_dist, 4.0) * 0.5
	if Input.is_key_pressed(KEY_Q):
		_yaw += delta * 1.2
	if Input.is_key_pressed(KEY_E):
		_yaw -= delta * 1.2

	var k := 1.0 - exp(-delta * 6.0)
	_pivo = _pivo.lerp(_pivo_alvo, k)
	_dist = lerpf(_dist, _dist_alvo, k)
	_atualizar_camera()

	if not _captura.is_empty():
		_quadros += 1
		if _quadros == 150:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_captura)
			print("Captura salva em ", _captura)
			get_tree().quit()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu/menu.tscn")
		return
	if evento is InputEventMouseButton:
		var b := evento as InputEventMouseButton
		match b.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_arrastando = b.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if b.pressed:
					_dist_alvo = maxf(1.5, _dist_alvo * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if b.pressed:
					_dist_alvo = minf(45.0, _dist_alvo * 1.1)
	elif evento is InputEventMouseMotion and _arrastando:
		var m := evento as InputEventMouseMotion
		_yaw -= m.relative.x * 0.006
		_pitch = clampf(_pitch - m.relative.y * 0.005, deg_to_rad(-85.0), deg_to_rad(-3.0))
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		var t := evento as InputEventKey
		match t.keycode:
			KEY_TAB:
				_focar(_foco_atual + (-1 if t.shift_pressed else 1))
			KEY_R, KEY_ESCAPE:
				_foco_atual = -1
				_pivo_alvo = PIVO_INICIAL
				_dist_alvo = DIST_INICIAL
			KEY_L:
				for l in _rotulos:
					l.visible = not l.visible


func _ler_argumentos() -> void:
	for arg in OS.get_cmdline_user_args():
		var partes := arg.trim_prefix("--").split("=", true, 1)
		if partes.size() < 2:
			continue
		match partes[0]:
			"captura": _captura = partes[1]
			"modelo": _modelo_solo = partes[1]
			"yaw": _yaw = deg_to_rad(partes[1].to_float())
			"pitch": _pitch = deg_to_rad(partes[1].to_float())
			"dist": _dist_alvo = partes[1].to_float()
	# o foco precisa dos modelos criados; aplicado depois
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--foco="):
			call_deferred("_aplicar_foco_captura", arg.get_slice("=", 1).to_int())
	_dist = _dist_alvo


func _aplicar_foco_captura(indice: int) -> void:
	_focar(indice)
	_pivo = _pivo_alvo
	_dist = _dist_alvo


## Modo de um modelo só, com luz de estúdio: --modelo=nome
func _montar_modelo_solo() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#14161c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8a93a8")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var chave := DirectionalLight3D.new()
	chave.rotation_degrees = Vector3(-40, 35, 0)
	chave.light_energy = 1.2
	chave.light_color = Color("#ffe8d0")
	chave.shadow_enabled = true
	add_child(chave)
	var contra := DirectionalLight3D.new()
	contra.rotation_degrees = Vector3(-20, 200, 0)
	contra.light_energy = 0.6
	contra.light_color = Color("#9fb8ff")
	add_child(contra)
	_bloco(Vector3(0, -0.05, 0), Vector3(4, 0.1, 4), Color("#2a2d35"))
	var aabb := ModelosVoxel.obter(_modelo_solo).get_aabb()
	if CriaturasVoxel.existe(_modelo_solo):
		var r := ModelosVoxel.rig(_modelo_solo)
		r.rotation_degrees.y = 20.0
		add_child(r)
	else:
		_instanciar(ModelosVoxel.obter(_modelo_solo), Vector3.ZERO, 20.0)
	_pivo = Vector3(0, aabb.size.y * 0.5, 0)
	_pivo_alvo = _pivo
	_dist = maxf(aabb.size.length() * 2.2, 2.0)
	_dist_alvo = _dist
	_criar_camera()
