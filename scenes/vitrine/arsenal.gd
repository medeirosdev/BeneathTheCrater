extends Node3D
## Arsenal: uma grade de itens sorteados por seed, com nome e raridade.
## N = nova seed · 1-5 = forçar raridade mínima · F1 exploração
## Captura: ... arsenal.tscn -- --captura=x.png [--seed=N] [--andar=N] [--tempo=1.5]

const COLUNAS := 6
const LINHAS := 3
const PASSO := Vector2(1.95, 2.5)

var _seed := 7
var _andar := 3
var _captura := ""
var _tempo_captura := 1.5
var _tempo := 0.0
var _grade: Node3D
var _itens: Array[Node3D] = []
var _rotulo: Label


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			match p[0]:
				"captura": _captura = p[1]
				"tempo": _tempo_captura = p[1].to_float()
				"seed": _seed = p[1].to_int()
				"andar": _andar = p[1].to_int()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#06080c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6f86a8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 25, 0)
	sol.light_energy = 0.8
	add_child(sol)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.position = Vector3(0, 7.8, 9.4)
	cam.rotation_degrees = Vector3(-38, 0, 0)
	add_child(cam)
	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(40, 30)
	chao.mesh = plano
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#151a22")
	chao.material_override = mat
	add_child(chao)
	var camada := CanvasLayer.new()
	add_child(camada)
	_rotulo = Label.new()
	_rotulo.position = Vector2(32, 24)
	_rotulo.add_theme_font_size_override("font_size", 20)
	camada.add_child(_rotulo)
	_gerar()


func _gerar() -> void:
	if _grade:
		_grade.queue_free()
	_itens.clear()
	_grade = Node3D.new()
	add_child(_grade)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var lista: Array[Dictionary] = []
	for i in COLUNAS * LINHAS:
		lista.append(Itens.gerar(rng, _andar, 1))
	lista.sort_custom(func(a, b): return a["raridade"] > b["raridade"])
	for i in lista.size():
		var item := lista[i]
		var col := i % COLUNAS
		var lin := i / COLUNAS
		var no := Node3D.new()
		no.position = Vector3((col - (COLUNAS - 1) * 0.5) * PASSO.x, 0, (lin - (LINHAS - 1) * 0.5) * PASSO.y)
		_grade.add_child(no)
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(item)
		mi.scale = Vector3.ONE * ModelosItens.escala_chao(item) * 1.6
		mi.position.y = 0.55
		no.add_child(mi)
		var luz := OmniLight3D.new()
		luz.light_color = Itens.cor_raridade(item["raridade"])
		luz.light_energy = 0.4 + item["raridade"] * 0.35
		luz.omni_range = 1.8
		luz.position = Vector3(0, 0.9, 0.7)
		no.add_child(luz)
		var nome := Label3D.new()
		nome.text = "%s\n%s\n%s" % [item["nome"], Itens.RARIDADES[item["raridade"]]["nome"], "  ".join(Itens.linhas(item))]
		nome.font_size = 30
		nome.pixel_size = 0.0034
		nome.width = 520
		nome.no_depth_test = true
		nome.line_spacing = -4
		nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nome.modulate = Itens.cor_raridade(item["raridade"])
		nome.outline_size = 10
		nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nome.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		nome.position = Vector3(0, 0.1, 0.55)
		no.add_child(nome)
		_itens.append(mi)
	_rotulo.text = "ARSENAL  ·  seed %d  ·  andar %d  ·  N nova seed  ·  ↑↓ andar" % [_seed, _andar]


func _process(delta: float) -> void:
	_tempo += delta
	for i in _itens.size():
		_itens[i].rotation.y = _tempo * 0.8 + i
	if not _captura.is_empty() and _tempo >= _tempo_captura:
		get_viewport().get_texture().get_image().save_png(_captura)
		print("Captura salva em ", _captura)
		get_tree().quit()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu/menu.tscn")
		return
	if not (e is InputEventKey and e.pressed):
		return
	match (e as InputEventKey).keycode:
		KEY_N:
			_seed = randi() % 100000
			_gerar()
		KEY_UP:
			_andar = mini(_andar + 1, 12)
			_gerar()
		KEY_DOWN:
			_andar = maxi(_andar - 1, 1)
			_gerar()
		KEY_F1:
			get_tree().change_scene_to_file("res://scenes/mundo/exploracao.tscn")
