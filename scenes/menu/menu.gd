extends Node3D
## Menu principal: diorama do explorador na fogueira ao fundo, título e opções.
## Captura: ... menu.tscn -- --captura=x.png [--tempo=2]

const EXPLORACAO := "res://scenes/mundo/exploracao.tscn"

var _camera: Camera3D
var _t := 0.0
var _chamas: Array[Node3D] = []
var _luz_fogo: OmniLight3D
var _botoes: VBoxContainer
var _painel_seed: PanelContainer
var _campo_seed: LineEdit
var _controles: PanelContainer
var _fade: ColorRect
var _captura := ""
var _tempo_captura := 2.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			match p[0]:
				"captura": _captura = p[1]
				"tempo": _tempo_captura = p[1].to_float()
	_criar_cenario()
	_criar_ui()
	if not _captura.is_empty():
		get_viewport().gui_disable_input = true  # teclas de fora não apertam botões


# --- Cenário ------------------------------------------------------------------

func _criar_cenario() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#04060a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#4d6488")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.85
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.035
	env.volumetric_fog_albedo = Color("#8899b0")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# saliência de pedra no escuro
	for x in range(-3, 3):
		for z in range(-3, 3):
			if Vector2(x + 0.5, z + 0.5).length() > 3.2:
				continue
			var semente := (x + 10) * 31 + z
			_por(Sala._malha("chao_%d" % (semente % 4 + 1)), Vector3(x * 2 + 1, 0, z * 2 + 1), (semente % 4) * 90.0)
			_por(Sala._malha("borda_%d" % (semente % 3 + 1)), Vector3(x * 2 + 1, -1.0, z * 2 + 1), 0.0)
	_por(ModelosVoxel.obter("fogueira"), Vector3(0, 0.2, 0), 0.0)
	_chamas.append(_por(ModelosVoxel.obter("chama"), Vector3(0, 0.3, 0), 0.0))
	_luz_fogo = OmniLight3D.new()
	_luz_fogo.light_color = Color("#ff9a45")
	_luz_fogo.light_energy = 4.0
	_luz_fogo.omni_range = 9.0
	_luz_fogo.shadow_enabled = true
	_luz_fogo.position = Vector3(0, 1.0, 0)
	add_child(_luz_fogo)
	_por(ModelosVoxel.obter("cristais_gelo"), Vector3(-3.6, 0.2, -2.4), 20.0)
	_por(ModelosVoxel.obter("cristais_gelo"), Vector3(3.2, 0.2, -3.4), 140.0)
	_por(ModelosVoxel.obter("ossos"), Vector3(2.4, 0.2, 2.0), 60.0)
	_por(ModelosVoxel.obter("corda"), Vector3(-1.8, 0.2, -3.6), 0.0)
	var feixe := SpotLight3D.new()
	feixe.position = Vector3(-1.8, 9, -3.6)
	feixe.rotation_degrees = Vector3(-90, 0, 0)
	feixe.spot_angle = 12.0
	feixe.spot_range = 12.0
	feixe.light_color = Color("#a9cfff")
	feixe.light_energy = 6.0
	feixe.light_volumetric_fog_energy = 3.0
	add_child(feixe)

	var explorador := ModelosVoxel.rig("explorador")
	explorador.position = Vector3(-1.1, 0.2, -1.2)
	add_child(explorador)
	explorador.look_at(Vector3(0, 0.2, 0), Vector3.UP, true)
	var lanterna := OmniLight3D.new()
	lanterna.light_color = Color("#ffb347")
	lanterna.omni_range = 3.0
	lanterna.position = Vector3(0.45, 0.4, 0.2)
	explorador.add_child(lanterna)
	var mercador := ModelosVoxel.rig("mercador")
	mercador.position = Vector3(1.4, 0.2, -1.0)
	add_child(mercador)
	mercador.look_at(Vector3(0, 0.2, 0), Vector3.UP, true)
	# um olho do abismo espreitando no escuro
	var olho := ModelosVoxel.rig("olho_abismo")
	olho.position = Vector3(5.5, 1.2, -6.0)
	add_child(olho)
	olho.look_at(Vector3(0, 1.0, 0), Vector3.UP, true)

	var neve := CPUParticles3D.new()
	neve.amount = 400
	neve.lifetime = 12.0
	neve.preprocess = 12.0
	neve.position = Vector3(0, 8, 0)
	neve.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	neve.emission_box_extents = Vector3(12, 0.5, 12)
	neve.direction = Vector3.DOWN
	neve.initial_velocity_min = 0.1
	neve.initial_velocity_max = 0.4
	neve.gravity = Vector3(0.1, -0.4, 0)
	var floco := BoxMesh.new()
	floco.size = Vector3.ONE * 0.03
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#dbe8ff")
	mat.emission_enabled = true
	mat.emission = Color("#dbe8ff")
	mat.emission_energy_multiplier = 0.8
	floco.material = mat
	neve.mesh = floco
	add_child(neve)
	var brasas := CPUParticles3D.new()
	brasas.amount = 60
	brasas.lifetime = 2.5
	brasas.position = Vector3(0, 0.6, 0)
	brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	brasas.emission_sphere_radius = 0.3
	brasas.direction = Vector3.UP
	brasas.spread = 25.0
	brasas.initial_velocity_min = 0.6
	brasas.initial_velocity_max = 1.4
	brasas.gravity = Vector3(0.2, 0.3, 0)
	var brasa := BoxMesh.new()
	brasa.size = Vector3.ONE * 0.02
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(2.2, 0.9, 0.25)
	brasa.material = bm
	brasas.mesh = brasa
	add_child(brasas)

	_camera = Camera3D.new()
	_camera.fov = 38.0
	add_child(_camera)


func _por(malha: Mesh, pos: Vector3, rot_y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	add_child(mi)
	return mi


# --- Interface ----------------------------------------------------------------

func _criar_ui() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.theme = EstiloUI.tema()
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(raiz)

	# escurece o lado esquerdo para o texto ler bem
	var sombra := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0)
	sombra.texture = tex
	sombra.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	sombra.offset_right = 900
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sombra.stretch_mode = TextureRect.STRETCH_SCALE
	raiz.add_child(sombra)

	var coluna := VBoxContainer.new()
	coluna.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	coluna.offset_left = 110
	coluna.offset_right = 800
	coluna.offset_top = 150
	coluna.offset_bottom = -60
	coluna.add_theme_constant_override("separation", 6)
	raiz.add_child(coluna)

	var titulo := EstiloUI.rotulo("BENEATH\nTHE CRATER", 92, Color("#f1e6cc"))
	titulo.add_theme_constant_override("line_spacing", -18)
	titulo.add_theme_constant_override("outline_size", 14)
	coluna.add_child(titulo)
	coluna.add_child(EstiloUI.rotulo("ABAIXO DA CRATERA", 22, EstiloUI.LARANJA))
	var lore := EstiloUI.rotulo("O céu caiu e o mundo congelou. Os sobreviventes vivem\ndentro da cratera. Os andares de baixo estão selados.\nPoucos escolhidos descem. Você é o próximo.", 19, Color("#a9b2c2"))
	coluna.add_child(lore)
	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0, 36)
	coluna.add_child(espaco)

	_botoes = VBoxContainer.new()
	_botoes.add_theme_constant_override("separation", 2)
	coluna.add_child(_botoes)
	_botao("Nova expedição", _nova_expedicao.bind(0))
	_botao("Expedição com seed", _abrir_seed)
	_botao("Bestiário", _ir.bind("res://scenes/vitrine/bestiario.tscn"))
	_botao("Arsenal", _ir.bind("res://scenes/vitrine/arsenal.tscn"))
	_botao("Vitrine", _ir.bind("res://scenes/vitrine/vitrine.tscn"))
	_botao("Controles", _alternar_controles)
	_botao("Sair", get_tree().quit)

	var versao := EstiloUI.rotulo("protótipo v0.1  ·  roguelike voxel  ·  Godot 4.8", 15, EstiloUI.TEXTO_FRACO)
	versao.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	versao.offset_left = -520
	versao.offset_top = -48
	versao.offset_right = -32
	versao.offset_bottom = -20
	versao.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	raiz.add_child(versao)

	# painel da seed
	_painel_seed = PanelContainer.new()
	_painel_seed.add_theme_stylebox_override("panel", EstiloUI.painel())
	_painel_seed.set_anchors_preset(Control.PRESET_CENTER)
	_painel_seed.offset_left = -300
	_painel_seed.offset_right = 300
	_painel_seed.offset_top = -120
	_painel_seed.offset_bottom = 120
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14)
	_painel_seed.add_child(caixa)
	caixa.add_child(EstiloUI.rotulo("SEED DA EXPEDIÇÃO", 28, EstiloUI.AMBAR))
	caixa.add_child(EstiloUI.rotulo("A mesma seed gera sempre o mesmo mapa, inimigos e itens.", 16, EstiloUI.TEXTO_FRACO))
	_campo_seed = LineEdit.new()
	_campo_seed.placeholder_text = "ex.: 1234"
	_campo_seed.text_submitted.connect(func(t: String): _nova_expedicao(_seed_de(t)))
	caixa.add_child(_campo_seed)
	caixa.add_child(EstiloUI.rotulo("Enter para descer  ·  Esc para voltar", 16, EstiloUI.TEXTO_FRACO))
	_painel_seed.visible = false
	raiz.add_child(_painel_seed)

	_controles = EstiloUI.painel_controles()
	_controles.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_controles.offset_left = -820
	_controles.offset_right = -80
	_controles.offset_top = -300
	_controles.offset_bottom = 300
	_controles.visible = false
	raiz.add_child(_controles)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)

	(_botoes.get_child(0) as Button).grab_focus()


func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(acao)
	b.mouse_entered.connect(b.grab_focus)
	_botoes.add_child(b)


func _seed_de(texto: String) -> int:
	texto = texto.strip_edges()
	if texto.is_empty():
		return 0
	if texto.is_valid_int():
		return absi(texto.to_int()) % 1000000000
	return absi(hash(texto)) % 1000000  # palavras viram seed também


func _nova_expedicao(semente: int) -> void:
	EstiloUI.seed_escolhida = semente
	_ir(EXPLORACAO)


func _abrir_seed() -> void:
	_controles.visible = false
	_painel_seed.visible = true
	_campo_seed.text = ""
	_campo_seed.grab_focus()


func _alternar_controles() -> void:
	_controles.visible = not _controles.visible


func _ir(cena: String) -> void:
	_botoes.process_mode = Node.PROCESS_MODE_DISABLED
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.5)
	tw.tween_callback(func(): get_tree().change_scene_to_file(cena))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if _painel_seed.visible:
			_painel_seed.visible = false
			(_botoes.get_child(1) as Button).grab_focus()
		elif _controles.visible:
			_controles.visible = false


func _process(delta: float) -> void:
	_t += delta
	var ang := 0.6 + sin(_t * 0.08) * 0.35
	var alvo := Vector3(0.6, 0.9, 0)
	_camera.position = alvo + Vector3(sin(ang) * 9.0 - 2.5, 3.6 + sin(_t * 0.13) * 0.3, cos(ang) * 9.0)
	_camera.look_at(alvo + Vector3(-2.2, 0, 0))
	var n := sin(_t * 11.0) * 0.5 + sin(_t * 7.3) * 0.3
	_luz_fogo.light_energy = 4.0 * (1.0 + n * 0.15)
	for c in _chamas:
		c.scale = Vector3(1.0 + n * 0.04, 1.0 + n * 0.1, 1.0 + n * 0.04)
	if not _captura.is_empty() and _t >= _tempo_captura:
		get_viewport().get_texture().get_image().save_png(_captura)
		print("Captura salva em ", _captura)
		get_tree().quit()
