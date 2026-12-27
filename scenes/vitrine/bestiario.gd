extends Node3D
## Bestiário: todas as criaturas animadas, em fileiras por grupo.
##
## Teclas: 1 parado · 2 andar · 3 atacar · 4 magia · 5 dano · 6 morrer · 7 reviver
##         Espaço liga/desliga o ciclo automático · Tab foca a próxima · R visão geral
## Captura: ... bestiario.tscn -- --captura=x.png [--acao=6] [--tempo=1.7] [--foco=N]

const FILEIRAS := [
	["goblin_catador", "goblin_xama", "mago_gelo", "acolito_meteoro", "explorador_caido"],
	["golem_meteorito", "golem_gelo", "sentinela_selada", "aranha_cristal", "rastejador_gelo"],
	["eco_perdido", "olho_abismo", "explorador", "mercador"],
	["vigia_congelado", "cao_geada", "carregador_corrente", "afogado_escafandro", "sanguessuga_lanterna", "sacerdote_mare"],
	["hospedeiro_esporulado", "louva_deus_raiz", "bolha_mae", "bolha_cria", "besouro_cova"],
	["fundidor_cego", "rato_escoria", "automato_britadeira", "drone_holofote", "soldador_corrompido", "torreta_aranha", "operario_sombra"],
	["carcereiro", "leviata_cisterna", "mae_palida", "forjador_brasa", "protocolo_selo_zero"],
]
const ESPACO_X := 4.4
const ESPACO_Z := 5.0
const E := RigVoxel.Estado

var _camera: CameraOrbital
var _rigs: Array[RigVoxel] = []
var _foco := -1
var _auto := true
var _ajuda: Label

var _captura := ""
var _acao_captura := -1
var _tempo_captura := 3.0
var _foco_captura := -1
var _tempo := 0.0
var _acao_disparada := false


func _ready() -> void:
	_ler_argumentos()
	_criar_ambiente()
	var largura := (FILEIRAS[0].size() - 1) * ESPACO_X
	for f in FILEIRAS.size():
		for i in FILEIRAS[f].size():
			var nome: String = FILEIRAS[f][i]
			var pos := Vector3(i * ESPACO_X - largura * 0.5, 0, (f - 1) * ESPACO_Z)
			_criar_pedestal(nome, pos)
	_camera = CameraOrbital.new()
	_camera.fov = 32.0
	_camera.pivo = Vector3(0, 0.8, 0)
	_camera.distancia = 21.0
	_camera.pitch_graus = -32.0
	add_child(_camera)
	if _foco_captura >= 0:
		_focar(_foco_captura, true)
	if _captura.is_empty():
		_criar_hud()
		for i in _rigs.size():
			_ciclo(_rigs[i], i * 0.37)
	elif _acao_captura < 0:
		for r in _rigs:
			r.tocar(E.ANDAR)


func _criar_ambiente() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#07090d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6a7a96")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015
	env.volumetric_fog_albedo = Color("#8899b0")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var chave := DirectionalLight3D.new()
	chave.rotation_degrees = Vector3(-50, 30, 0)
	chave.light_color = Color("#c8d4ff")
	chave.light_energy = 0.7
	chave.shadow_enabled = true
	add_child(chave)
	var quente := DirectionalLight3D.new()
	quente.rotation_degrees = Vector3(-25, 210, 0)
	quente.light_color = Color("#ff9a55")
	quente.light_energy = 0.35
	add_child(quente)

	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(40, 30)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#15171c")
	mat.roughness = 1.0
	plano.material = mat
	chao.mesh = plano
	add_child(chao)


func _criar_pedestal(nome: String, pos: Vector3) -> void:
	var info: Dictionary = CriaturasVoxel.INFO[nome]
	var base := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 1.6
	cil.bottom_radius = 1.7
	cil.height = 0.12
	cil.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#24262e")
	mat.roughness = 0.9
	cil.material = mat
	base.mesh = cil
	base.position = pos + Vector3(0, 0.06, 0)
	add_child(base)

	var anel := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = 1.62
	toro.outer_radius = 1.7
	toro.rings = 32
	var mat_anel := StandardMaterial3D.new()
	mat_anel.albedo_color = info["cor"]
	mat_anel.emission_enabled = true
	mat_anel.emission = info["cor"]
	mat_anel.emission_energy_multiplier = 1.5
	toro.material = mat_anel
	anel.mesh = toro
	anel.position = pos + Vector3(0, 0.12, 0)
	add_child(anel)

	var rig := ModelosVoxel.rig(nome)
	rig.position = pos + Vector3(0, 0.12, 0)
	add_child(rig)
	_rigs.append(rig)

	var nome_l := Label3D.new()
	nome_l.text = "%s\n%s" % [info["titulo"], info["grupo"].to_upper()]
	nome_l.position = pos + Vector3(0, 0.15, 2.05)
	nome_l.rotation_degrees.x = -60.0
	nome_l.pixel_size = 0.0045
	nome_l.font_size = 44
	nome_l.outline_size = 10
	nome_l.modulate = Color("#f1e6cc")
	nome_l.outline_modulate = Color(0, 0, 0, 0.85)
	add_child(nome_l)


func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	var titulo := Label.new()
	titulo.text = "BENEATH THE CRATER\nbestiário"
	titulo.position = Vector2(32, 24)
	titulo.add_theme_font_size_override("font_size", 26)
	titulo.add_theme_color_override("font_color", Color("#e9dfc8"))
	camada.add_child(titulo)
	_ajuda = Label.new()
	_ajuda.position = Vector2(32, 100)
	_ajuda.add_theme_font_size_override("font_size", 15)
	_ajuda.add_theme_color_override("font_color", Color("#9aa3b0"))
	camada.add_child(_ajuda)
	_atualizar_ajuda()


func _atualizar_ajuda() -> void:
	if _ajuda == null:
		return
	var alvo: String = "todos" if _foco < 0 else CriaturasVoxel.INFO[_rigs[_foco].name]["titulo"]
	_ajuda.text = "1 parado · 2 andar · 3 atacar · 4 magia · 5 dano · 6 morrer · 7 reviver   →  %s\nEspaço: ciclo automático (%s) · Tab: próxima · R: visão geral · arrastar/roda/WASD: câmera" % [alvo, "ligado" if _auto else "desligado"]


## Ciclo automático de demonstração de uma criatura.
func _ciclo(rig: RigVoxel, atraso: float) -> void:
	await get_tree().create_timer(atraso).timeout
	var passos := [[E.ANDAR, 2.4], [E.PARADO, 0.6], [E.ATACAR, 1.0], [E.PARADO, 0.5], [E.MAGIA, 1.5], [E.DANO, 0.5], [E.DANO, 0.7], [E.MORRER, -1.0]]
	while is_instance_valid(rig):
		for passo in passos:
			while not _auto:
				await get_tree().create_timer(0.2).timeout
			rig.tocar(passo[0])
			if passo[0] == E.MORRER:
				await rig.acao_terminou
				await get_tree().create_timer(0.6).timeout
				rig.reviver()
				rig.tocar(E.PARADO)
				await get_tree().create_timer(0.6).timeout
			else:
				await get_tree().create_timer(passo[1]).timeout


func _alvos() -> Array[RigVoxel]:
	if _foco >= 0:
		return [_rigs[_foco]]
	return _rigs


func _focar(indice: int, instantaneo := false) -> void:
	_foco = wrapi(indice, 0, _rigs.size())
	_camera.focar(_rigs[_foco].position + Vector3(0, 1.0, 0), 7.0, instantaneo)
	_atualizar_ajuda()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu/menu.tscn")
		return
	if "--write-movie" in OS.get_cmdline_args():
		return  # gravando vídeo: ignora o teclado
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	var t := evento as InputEventKey
	match t.keycode:
		KEY_1: for r in _alvos(): r.tocar(E.PARADO)
		KEY_2: for r in _alvos(): r.tocar(E.ANDAR)
		KEY_3: for r in _alvos(): r.tocar(E.ATACAR)
		KEY_4: for r in _alvos(): r.tocar(E.MAGIA)
		KEY_5: for r in _alvos(): r.tocar(E.DANO)
		KEY_6: for r in _alvos(): r.tocar(E.MORRER)
		KEY_7: for r in _alvos(): r.reviver()
		KEY_SPACE:
			_auto = not _auto
			_atualizar_ajuda()
		KEY_TAB:
			_focar(_foco + (-1 if t.shift_pressed else 1))
		KEY_R, KEY_ESCAPE:
			_foco = -1
			_camera.focar(Vector3(0, 0.8, 0), 21.0)
			_atualizar_ajuda()


func _process(delta: float) -> void:
	if _captura.is_empty():
		return
	_tempo += delta
	if _acao_captura >= 0 and not _acao_disparada and _tempo >= 1.0:
		_acao_disparada = true
		for r in _alvos():
			r.tocar(_acao_captura)
	if _tempo >= _tempo_captura:
		get_viewport().get_texture().get_image().save_png(_captura)
		print("Captura salva em ", _captura)
		get_tree().quit()


func _ler_argumentos() -> void:
	for arg in OS.get_cmdline_user_args():
		var partes := arg.trim_prefix("--").split("=", true, 1)
		if partes.size() < 2:
			continue
		match partes[0]:
			"captura": _captura = partes[1]
			"acao": _acao_captura = partes[1].to_int()
			"tempo": _tempo_captura = partes[1].to_float()
			"foco": _foco_captura = partes[1].to_int()
