extends Node3D
## Exploração: um andar gerado por seed, renderizado uma sala por vez.
##
## Combate de postura: lento, pesado e punitivo. Cada inimigo pode matar.
##   Clique esquerdo golpe (segurar = golpe forte) · Clique direito guarda
##   (apertar no instante do golpe inimigo = APARAR) · Shift rola (esquiva)
##   Espaço pula · C agacha (furtividade) · R frasco · F arremessa a bolsa
##   E interage · Tab bolsa · Esc pausa
## Golpe fatal: em quem está com a postura quebrada ou distraído (pelas costas).
## A bolsa é a arma: itens guardados nela dão elemento ao golpe (ver Bolsa).
## Captura: ... exploracao.tscn -- --captura=x.png [--seed=N] [--sala=ID] [--tempo=2.5]

const VELOCIDADE := 2.4
const VEL_AGACHADO := 1.15
const VEL_GUARDA := 1.2
const ACELERACAO := 10.0
const FREIO := 14.0
## Giro máximo do explorador (rad/s): andando livre e preparando um golpe.
const GIRO_LIVRE := 6.0
const GIRO_PREPARO := 2.0
const VIDA_MAX := 10
const FRASCOS_BASE := 3
const CURA_FRASCO := 5
## Janela para aparar (s) depois de apertar a guarda; menor se apertar sem parar.
const JANELA_APARAR := 0.2
const JANELA_APARAR_SPAM := 0.08
const YAW_CAMERA := deg_to_rad(45.0)
const PITCH_CAMERA := deg_to_rad(-42.0)
const E := RigVoxel.Estado
## Centro da bolsa em relação ao pivô dela (alça no ombro).
const CENTRO_BOLSA := Vector3(0, -0.25, -0.3)
## Golpes do combo (clique esquerdo): impacto e fim em segundos.
const COMBO := [
	{"estado": RigVoxel.Estado.GOLPE_LADO, "impacto": 0.3, "fim": 0.64, "area": false, "alcance": 2.1, "mult": 1.0},
	{"estado": RigVoxel.Estado.GOLPE_REVES, "impacto": 0.3, "fim": 0.64, "area": false, "alcance": 2.1, "mult": 1.0},
	{"estado": RigVoxel.Estado.GIRO, "impacto": 0.42, "fim": 0.95, "area": true, "alcance": 2.3, "mult": 1.5},
]
## Golpes de cada arma na mão. anims = sequência do combo; impacto/fim em s;
## arco = cone (dot mínimo; menor = mais largo); area = pancada em círculo;
## tiro = dispara (flecha ou magia) em vez de golpear.
const GOLPES_ARMA := {
	"adaga": {"anims": [RigVoxel.Estado.CORTE, RigVoxel.Estado.VARRER, RigVoxel.Estado.ESTOCADA], "impacto": 0.15, "fim": 0.42, "alcance": 1.5, "arco": 0.3, "mult": 0.85, "postura": 0.7},
	"espada": {"anims": [RigVoxel.Estado.CORTE, RigVoxel.Estado.VARRER, RigVoxel.Estado.ESTOCADA], "impacto": 0.22, "fim": 0.58, "alcance": 1.9, "arco": 0.1, "mult": 1.0, "postura": 1.0},
	"machado": {"anims": [RigVoxel.Estado.CORTE, RigVoxel.Estado.VARRER], "impacto": 0.34, "fim": 0.82, "alcance": 1.9, "arco": -0.1, "mult": 1.35, "postura": 1.4, "pesado": true},
	"picareta": {"anims": [RigVoxel.Estado.CORTE], "impacto": 0.34, "fim": 0.8, "alcance": 1.8, "arco": 0.2, "mult": 1.2, "postura": 1.7, "pesado": true},
	"martelo": {"anims": [RigVoxel.Estado.PANCADA], "impacto": 0.45, "fim": 1.0, "alcance": 1.8, "area": 1.25, "mult": 1.6, "postura": 2.0, "pesado": true},
	"maca": {"anims": [RigVoxel.Estado.PANCADA, RigVoxel.Estado.CORTE], "impacto": 0.4, "fim": 0.85, "alcance": 1.7, "area": 1.0, "mult": 1.3, "postura": 1.6, "pesado": true},
	"lanca": {"anims": [RigVoxel.Estado.ESTOCADA], "impacto": 0.27, "fim": 0.62, "alcance": 2.7, "arco": 0.75, "mult": 1.0, "postura": 0.9},
	"foice": {"anims": [RigVoxel.Estado.VARRER], "impacto": 0.34, "fim": 0.78, "alcance": 2.2, "arco": -0.35, "mult": 1.1, "postura": 1.0},
	"cajado": {"anims": [RigVoxel.Estado.ESTOCADA], "impacto": 0.3, "fim": 0.7, "tiro": "magia", "vel": 9.0, "mult": 1.1, "postura": 0.8},
	"arco": {"anims": [RigVoxel.Estado.DISPARO], "impacto": 0.2, "fim": 0.5, "tiro": "flecha", "vel": 17.0, "mult": 1.0, "postura": 0.6},
}
## Momento natural do impacto de cada animação (s), para ajustar a velocidade.
const IMPACTO_ANIM := {
	RigVoxel.Estado.CORTE: 0.22, RigVoxel.Estado.VARRER: 0.36, RigVoxel.Estado.ESTOCADA: 0.27,
	RigVoxel.Estado.PANCADA: 0.45, RigVoxel.Estado.DISPARO: 0.2,
}
const TEMPO_SEGURAR := 0.25
const GRAVIDADE := 18.0

var andar: Dictionary
var sala: Sala
var jogador: RigVoxel
var vida := VIDA_MAX
var moedas := 0
var bolsa := Bolsa.new()
var ia: IAInimigos
var armadilhas: Armadilhas
var _hud_ajuda: Label
var _ajuda_t := 25.0
var _env: Environment
## Almas do Abismo: caem dos inimigos e despertam nós da árvore passiva.
var almas := 0
var explorador_n := 1
var arvore: Dictionary
## Nós despertos da árvore (id -> true). O 0 (centro) já vem desperto.
var alocados: Dictionary = {}
var _arvore_ui: ArvoreUI
var _hud_almas: Label
## Lutando com a arma da mão (verdadeiro) ou com a bolsa (falso). Q troca.
var arma_ativa := true
## Flechas e magias do jogador em voo.
var _tiros: Array[Dictionary] = []
var _hud_arma_icone: TextureRect

# combate de postura (lidos pelo HUD e pela IA)
var postura := 0.0
var cambaleio := 0.0
var frascos := FRASCOS_BASE
var vinheta := 0.0
var agachado := false
## Raio em que os inimigos ouvem o explorador (andar, golpear, rolar).
var ruido := 0.0
## Muda a cada golpe do jogador (a IA reage erguendo a guarda).
var ataque_id := 0

var _seed := 0
var _numero := 1
var _camera: Camera3D
var _dist_camera := 12.0
var _tremor := 0.0
var _transicao := false
var _morto := false
var _tempo_na_sala := 0.0

var _hud: HudCombate
var _hud_andar: Label
var _hud_titulo: Label
var _hud_desc: Label
var _hud_aviso: Label
var _hud_dica: Label
var _hud_morte: Label
var _minimapa: Minimapa
var _fade: ColorRect
var _hud_slots: HBoxContainer
var _hud_golpe: Label
var _hud_moedas: Label
var _hud_item: Label
var _painel: PainelItens
var _loja_aberta := false
var _interacao := Callable()
var _luz_bolsa: OmniLight3D
var _fx_bolsa: Dictionary = {}
var _brilho_golpe := 0.0
var _cartao: PanelContainer
var _cartao_texto: RichTextLabel
var _cartao_icone: TextureRect
var _inv_aberto := false
## Nós visuais do equipamento no explorador (armas saindo da bolsa etc.).
var _visuais_equip: Array[Node3D] = []
var _pausa: MenuPausa
var narrador: Narrador
var _hud_narrador: Label
var _dicas_vistas: Dictionary = {}
# ações do explorador
var _combo := 0
var _fim_ultimo_golpe := -10.0
var _clique_t := -1.0
var _carregando := false
var _carga_cheia := false
## Tempo restante preso numa ação (golpe, gole, tropeço...).
var _acao_t := 0.0
var _impacto_em := -10.0
## Ação apertada durante outra; executa assim que puder.
var _buffer := ""
var _buffer_t := 0.0
var _vel := Vector3.ZERO
var _passo_t := 0.0
var _lento_gelo := 0.0
var _bebendo := false
var _rolando := 0.0
var _rolar_dir := Vector3.ZERO
var _recarga_rolar := 0.0
var _guardando := false
var _aparar_t := -10.0
var _janela := JANELA_APARAR
var _ultimo_aperto_guarda := -10.0
var _t_postura := 0.0
var _altura := 0.0
var _vel_y := 0.0
var _mergulho := 0  # 0 nada, 1 parado no ar, 2 descendo
var _t_mergulho := 0.0
var _invulneravel := 0.0
var _bonus_elem := 0
## Bolsa arremessada: nó no chão (ou voando) e posição.
var _bolsa_fora: Node3D
var _bolsa_voando := false

var _captura := ""
var _tempo_captura := 2.5
var _sala_inicial := -1
var _tempo := 0.0
## Modo automático: um "bot" explora, luta e atravessa portas (teste e demonstração).
var _auto := false
## Teste: começa com um kit de itens sorteados (--kit=semente).
var _kit := 0
var _retrato := ""
## Teste: dispara uma ação logo no começo (--acao=giro, carga, guarda, inventario...).
var _acao_teste := ""
var _acao_feita := false
var _alvo_porta := ""
var _caminho := PackedVector3Array()
var _recalc_caminho := 0.0

func _ready() -> void:
	_ler_argumentos()
	if _seed == 0 and EstiloUI.seed_escolhida != 0:
		_seed = EstiloUI.seed_escolhida
		EstiloUI.seed_escolhida = 0
	if _seed == 0:
		randomize()
		_seed = randi() % 1000000
	armadilhas = Armadilhas.new(self)
	add_child(armadilhas)
	ia = IAInimigos.new(self)
	add_child(ia)
	_criar_ambiente()
	_criar_hud()
	Som.musica(true)
	_pausa = MenuPausa.new()
	add_child(_pausa)
	_pausa.nova_expedicao.connect(_nova_seed)
	narrador = Narrador.new()
	add_child(narrador)
	narrador.andar_narrado.connect(_ao_narrar_andar)
	narrador.sala_narrada.connect(_ao_narrar_sala)
	narrador.estado_mudou.connect(func(ativo: bool):
		_hud_narrador.text = "✦ narrador local · %s" % Narrador.MODELO if ativo else "")
	jogador = ModelosVoxel.rig("explorador")
	add_child(jogador)
	var lanterna := OmniLight3D.new()
	lanterna.light_color = Color("#ffb347")
	lanterna.light_energy = 1.0
	lanterna.omni_range = 3.5
	lanterna.position = Vector3(0.45, 0.4, 0.2)
	lanterna.name = "Lanterna"
	jogador.add_child(lanterna)
	_criar_marcador()
	_luz_bolsa = OmniLight3D.new()
	_luz_bolsa.omni_range = 2.8
	_luz_bolsa.light_energy = 0.0
	_luz_bolsa.position = CENTRO_BOLSA
	jogador.no_parte("bolsa").add_child(_luz_bolsa)
	if _kit != 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = _kit
		bolsa.equipar(Itens.gerar(rng, 6, 3, "mochila"))
		bolsa.equipar(Itens.gerar(rng, 6, 3, "capacete_minerador"))
		bolsa.equipar(Itens.gerar(rng, 6, 3, "medalhao"))
		for base in ["espada", "machado", "lanca", "brasa_viva", "cristal_gelo"]:
			bolsa.adicionar(Itens.gerar(rng, 6, 2, base))
	_nova_arvore()
	_arvore_ui = ArvoreUI.new(self)
	add_child(_arvore_ui)
	_atualizar_bolsa()
	_camera = Camera3D.new()
	_camera.fov = 35.0
	_camera.far = 120.0
	add_child(_camera)
	_novo_andar()


## Anel no chão sob o explorador com uma seta para onde ele mira: deixa claro
## quem é você e para onde vai o golpe.
func _criar_marcador() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.6, 0.75, 0.25, 0.6)
	mat.no_depth_test = true
	mat.render_priority = 1
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.5
	tor.outer_radius = 0.56
	tor.rings = 40
	tor.ring_segments = 4
	tor.material = mat
	anel.mesh = tor
	anel.scale = Vector3(1, 0.04, 1)
	anel.position = Vector3(0, -0.12, 0)
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jogador.add_child(anel)
	var seta := MeshInstance3D.new()
	var prisma := PrismMesh.new()
	prisma.size = Vector3(0.26, 0.22, 0.02)
	prisma.material = mat
	seta.mesh = prisma
	seta.rotation = Vector3(-PI * 0.5, 0, 0)
	seta.position = Vector3(0, -0.12, 0.72)
	seta.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jogador.add_child(seta)
	# luz de contorno: o explorador nunca some no cenário
	var contorno := OmniLight3D.new()
	contorno.light_color = Color("#ffd2a0")
	contorno.light_energy = 0.9
	contorno.omni_range = 3.2
	contorno.position = Vector3(0, 2.4, 0.9)
	jogador.add_child(contorno)


# --- Andar e salas ------------------------------------------------------------

func _novo_andar() -> void:
	andar = GeradorAndar.gerar(_seed, _numero)
	_aplicar_bioma()
	_atualizar_hud_andar()
	narrador.narrar_andar(andar)
	if not _captura.is_empty():
		for s in andar["salas"]:
			print("sala %d: %s %dx%d portas=%s inimigos=%s" % [s["id"], s["tipo"], s["largura"], s["profundidade"], s["portas"], s["inimigos"]])
	var inicio: int = _sala_inicial if _sala_inicial >= 0 else andar["inicio"]
	_entrar_sala(inicio, "")


## Luz, névoa e fundo do bioma do andar.
func _aplicar_bioma() -> void:
	var b := Biomas.por_id(andar.get("bioma", "gelo"))
	if _env:
		_env.ambient_light_color = b["ambiente"]
		_env.volumetric_fog_albedo = b["nevoa"]
		_env.background_color = b["fundo"]
	if _numero > 1:
		get_tree().create_timer(0.9).timeout.connect(func():
			_mostrar_titulo("Andar %d · %s" % [_numero, b["nome"]], b["sub"]))


func _entrar_sala(id: int, porta: String) -> void:
	if _loja_aberta:
		_fechar_loja()
	_recolher_bolsa()
	ia.limpar()
	for t in _tiros:
		if is_instance_valid(t["no"]):
			(t["no"] as Node).queue_free()
	_tiros.clear()
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	_altura = 0.0
	_vel_y = 0.0
	_mergulho = 0
	_vel = Vector3.ZERO
	jogador.no_ar = false
	if sala != null:
		for e in sala.inimigos:
			if e.get("invasor", false):
				andar["invasor"]["hp"] = e["hp"]
		remove_child(sala)
		sala.queue_free()
	var def: Dictionary = andar["salas"][id]
	def["visitada"] = true
	sala = Sala.new()
	add_child(sala)
	sala.montar(def)
	armadilhas.preparar(sala)
	_tempo_na_sala = 0.0
	var pos: Vector3
	if porta == "":
		pos = sala.ponto_livre()
	else:
		pos = sala.pos_entrada(porta)
	jogador.position = pos + Vector3(0, 0.2, 0)
	jogador.rotation.y = atan2(-pos.x, -pos.z) if porta != "" else PI * 0.25
	_posicionar_camera(1.0)
	_minimapa.atualizar(andar, id)
	_mostrar_titulo(def["titulo"], def["descricao"])
	Som.centro_goteiras = Vector3.ZERO
	Som.raio_goteiras = maxf(sala.w, sala.d) * 1.6
	_talvez_invadir(porta)
	if not sala.inimigos.is_empty():
		_dica("furtivo", "Inimigos ainda não te viram: [C] agacha. Chegue pelas costas e golpeie para um golpe fatal.")


func _atualizar_hud_andar() -> void:
	var nome: String = andar.get("nome", "")
	_hud_andar.text = ("ANDAR %d  ·  %s  ·  seed %d" % [_numero, nome, _seed]) if nome != "" else ("ANDAR %d   ·   seed %d" % [_numero, _seed])


# --- O Corrompido (invasor) -----------------------------------------------------------

## Uma vez por andar, um explorador corrompido invade; depois que aparece,
## ele te segue de sala em sala até um dos dois morrer.
func _talvez_invadir(porta: String) -> void:
	if not andar.has("invasor"):
		andar["invasor"] = {"estado": "nenhum", "visitadas": 0}
	var inv: Dictionary = andar["invasor"]
	var tipo: String = sala.def["tipo"]
	if tipo in ["entrada", "acampamento"]:
		return
	var sala_agora := sala
	match inv["estado"]:
		"cacando":
			get_tree().create_timer(3.0).timeout.connect(func():
				if sala == sala_agora and not _morto and inv["estado"] == "cacando":
					_invadir(porta, false))
		"nenhum":
			inv["visitadas"] += 1
			if inv["visitadas"] < 3 and _acao_teste != "corrompido":
				return
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([_seed, _numero, sala.def["id"], "invasor"])
			if rng.randf() < 0.22 + 0.13 * (inv["visitadas"] - 3) or _acao_teste == "corrompido":
				inv["estado"] = "cacando"
				get_tree().create_timer(1.5 if _acao_teste == "corrompido" else 5.0).timeout.connect(func():
					if sala == sala_agora and not _morto:
						_invadir(porta, true))


func _invadir(porta: String, primeira: bool) -> void:
	var inv: Dictionary = andar["invasor"]
	# entra pela porta mais longe de você (ou atrás de você, se te seguiu)
	var pos := sala.ponto_livre()
	var melhor := -1.0
	for dir: String in Sala.DIRS:
		if not sala.tem_porta(dir):
			continue
		var p := sala.pos_entrada(dir)
		var dist := p.distance_to(jogador.position)
		if (not primeira and dir == porta):
			dist += 100.0
		if dist > melhor:
			melhor = dist
			pos = p
	var rig := ModelosVoxel.rig("explorador_corrompido")
	rig.position = pos + Vector3(0, 0.2, 0)
	sala.add_child(rig)
	var espada := MeshInstance3D.new()
	espada.mesh = ModelosItens.malha(Itens._montar("espada", "osso_abismo", 3, [], [], 13))
	espada.position = Vector3(-0.05, -0.62, 0.05)
	espada.rotation = Vector3(PI * 0.5, 0, 0)
	rig.no_parte("braco_d").add_child(espada)
	rig.arma = "corpo"
	var e := {"rig": rig, "indice": -1, "nome": "explorador_corrompido", "hp": 1, "recarga": 1.2, "invasor": true}
	sala.inimigos.append(e)
	ia.iniciar(e)
	e["subtitulo"] = "INVASOR · APRENDE COMO VOCÊ LUTA"
	if inv.has("hp"):
		e["hp"] = clampi(inv["hp"], 1, e["hp_max"])
	if inv.has("mente"):
		var mente: Corrompido = inv["mente"]
		mente.e = e
		e["mente"] = mente
	else:
		e["mente"] = Corrompido.new(ia, self, e)
		inv["mente"] = e["mente"]
	ia.alertar(e, false)
	rig.rotation.y = atan2(jogador.position.x - pos.x, jogador.position.z - pos.z)
	_explosao(rig.position + Vector3(0, 1.0, 0), ["abismo"], 1.6)
	Som.tocar("teleporte", rig.position, 0.0, 0.7)
	Som.tocar("perigo", null, -4.0, 0.6)
	tremer(0.5)
	if primeira:
		_mostrar_titulo("Um explorador corrompido invadiu", "Ele te observa. Ele aprende. Ele vai te seguir.")
	if _auto:
		print("[bot] o corrompido invadiu (hp %d)" % e["hp"])


func _invasor_morreu(e: Dictionary) -> void:
	var inv: Dictionary = andar["invasor"]
	inv["estado"] = "morto"
	(e["mente"] as Corrompido).morreu()
	var rig: RigVoxel = e["rig"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, _numero, "espolio"])
	sala.largar_item(Itens.gerar(rng, _numero, 3), rig.position)
	_soltar_moedas_elite(rig.position, _numero * 3)
	_mostrar_titulo("O Corrompido caiu", "O que ele aprendeu morre com ele. Por enquanto.")
	if _auto:
		print("[bot] derrotou o corrompido")


func _ao_narrar_andar(nome: String, intro: String) -> void:
	_atualizar_hud_andar()
	if _auto or not _captura.is_empty():
		print("[narrador] andar: %s — %s" % [nome, intro])
	if _tempo_na_sala < 3.0 and sala and sala.def["id"] == andar["inicio"]:
		_mostrar_titulo(nome, intro)


func _ao_narrar_sala(id: int) -> void:
	var def: Dictionary = andar["salas"][id]
	if _auto or not _captura.is_empty():
		print("[narrador] sala %d (%s): %s — %s | %s" % [id, def["tipo"], def["titulo"], def["descricao"], def.get("sussurro", "")])
	# se o jogador acabou de entrar nela, troca o título na tela
	if sala and sala.def["id"] == id and _tempo_na_sala < 2.5 and id != andar["inicio"]:
		_mostrar_titulo(def["titulo"], def["descricao"])


func _atravessar(dir: String) -> void:
	var destino: int = sala.def["portas"][dir]
	_alvo_porta = ""
	_caminho.clear()
	if _auto:
		print("[bot] %s -> sala %d (%s)" % [dir, destino, andar["salas"][destino]["tipo"]])
	_transicao = true
	jogador.tocar(E.PARADO)
	Som.tocar("porta", null, -6.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.22)
	tw.tween_callback(func(): _entrar_sala(destino, GeradorAndar.OPOSTA[dir]))
	tw.tween_property(_fade, "color:a", 0.0, 0.3)
	tw.tween_callback(func(): _transicao = false)


func _descer() -> void:
	_transicao = true
	Som.tocar("descer", null, -2.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		_numero += 1
		frascos = frascos_max()
		_novo_andar())
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _transicao = false)


# --- Laço ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_tempo += delta
	_tempo_na_sala += delta
	_invulneravel -= delta
	_acao_t -= delta
	_recarga_rolar -= delta
	_buffer_t -= delta
	_lento_gelo -= delta
	if cambaleio > 0.0:
		cambaleio -= delta
		if cambaleio <= 0.0:
			cambaleio = 0.0
			postura = 45.0
	vinheta = move_toward(vinheta, 0.0, delta * 1.6)
	ruido = move_toward(ruido, _ruido_base(), delta * 5.0)
	_recuperar_postura(delta)
	var livre := not _transicao and not _morto and not _inv_aberto and not _loja_aberta
	if livre:
		_segurar_clique(delta)
		_mover_jogador(delta)
		_fisica_pulo(delta)
		_pegar_bolsa_do_chao()
		_pegar_moedas()
		_executar_buffer()
		if _auto:
			_defesa_bot()
	jogador.guarda = livre and _guardando and _pode_guardar()
	if _acao_t <= 0.0 and _rolando <= 0.0 and jogador.velocidade != 1.0:
		jogador.velocidade = 1.0
	if not _transicao:
		_atualizar_tiros(delta)
	if _tempo_na_sala > 0.8:
		ia.processar(delta)
		armadilhas.processar(delta)
	if _hud_ajuda:
		_ajuda_t -= delta
		_hud_ajuda.modulate.a = clampf(_ajuda_t / 2.0, 0.0, 1.0) if _captura.is_empty() else 1.0
	if _hud_almas and almas >= ArvorePassiva.custo(alocados):
		_hud_almas.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.2, 1.8), 0.5 + 0.5 * sin(_tempo * 4.0))
	elif _hud_almas:
		_hud_almas.modulate = Color.WHITE
	Som.combate(1.0 if ia.em_combate() and not _morto else 0.0)
	_animar_bolsa(delta)
	_posicionar_camera(delta)
	_avisos()
	if _acao_teste != "" and not _acao_feita and _tempo > 0.3:
		_acao_feita = true
		match _acao_teste:
			"lado": _atacar()
			"reves":
				_combo = 1
				_fim_ultimo_golpe = _tempo
				_atacar()
			"giro":
				_combo = 2
				_fim_ultimo_golpe = _tempo
				_atacar()
			"carga": _clique_t = 0.0
			"forte": _soltar_forte(1.0)
			"mergulho":
				_pular()
				get_tree().create_timer(0.2).timeout.connect(_atacar)
			"pulo": _pular()
			"arremesso": _arremessar()
			"deslize", "rolar": _esquivar()
			"guarda": _guarda_apertar()
			"beber":
				vida = 4
				_beber()
			"agachar": _alternar_agachar()
			"soco":
				jogador.bolsa_na_mao = false
				_atacar()
			"inventario":
				for base in ["espada", "brasa_viva", "cristal_gelo", "machado"]:
					var rng := RandomNumberGenerator.new()
					rng.seed = hash(base)
					bolsa.adicionar(Itens.gerar(rng, 4, 2, base))
				_atualizar_bolsa()
				_alternar_inventario()
			"corrompido":
				pass
			"arvore":
				almas = 60
				for id in [1, 2]:
					alocados[id] = true
				_aplicar_passivas()
				_arvore_ui.abrir()
			"loja":
				moedas = 200
				_atualizar_moedas()
				_abrir_loja()
	if not _captura.is_empty() and _tempo >= _tempo_captura:
		get_viewport().get_texture().get_image().save_png(_captura)
		print("Captura salva em ", _captura)
		get_tree().quit()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Ruído parado/andando (agachado quase não faz barulho).
func _ruido_base() -> float:
	var andando := _vel.length() > 0.3
	var mult := maxf(0.3, 1.0 - _passiva("furtivo") * 0.6)
	if agachado:
		return (0.9 if andando else 0.0) * mult
	return (2.8 if andando else 0.7) * mult


func _recuperar_postura(delta: float) -> void:
	_t_postura += delta
	if _t_postura > 1.0 and cambaleio <= 0.0 and postura > 0.0:
		var taxa := 12.0 if _guardando else 28.0
		taxa *= 0.5 + 0.5 * float(vida) / maxf(1.0, _vida_max())
		postura = maxf(0.0, postura - taxa * delta)


func frascos_max() -> int:
	return maxi(1, FRASCOS_BASE + int(bolsa.passivas.get("frascos", 0.0)))


func _passiva(nome: String) -> float:
	return bolsa.passivas.get(nome, 0.0)


## Árvore nova para um explorador novo (outra seed).
func _nova_arvore() -> void:
	arvore = ArvorePassiva.gerar(hash([_seed, explorador_n, "arvore"]))
	alocados = {0: true}
	_aplicar_passivas()


func _aplicar_passivas() -> void:
	bolsa.passivas = ArvorePassiva.somar(arvore, alocados)
	if jogador:
		_atualizar_bolsa()
	_atualizar_almas()


## Tenta despertar um nó: "ok", "travado" ou "almas".
func despertar_passiva(id: int) -> String:
	if not ArvorePassiva.disponivel(arvore, alocados, id):
		return "travado"
	var custo := ArvorePassiva.custo(alocados)
	if almas < custo:
		return "almas"
	almas -= custo
	alocados[id] = true
	var vida_antes := _vida_max()
	_aplicar_passivas()
	if _vida_max() > vida_antes:
		vida += _vida_max() - vida_antes
	Som.tocar("despertar", null, -2.0, 1.0, 0.04)
	return "ok"


## Desfaz um nó despertado nesta abertura da árvore (devolve as almas).
func desfazer_passiva(id: int) -> void:
	if id == 0 or not alocados.has(id):
		return
	alocados.erase(id)
	almas += ArvorePassiva.custo(alocados)
	_aplicar_passivas()
	vida = mini(vida, _vida_max())


func mult_visao() -> float:
	return maxf(0.25, 1.0 - _passiva("furtivo"))


## Multiplicador de dano das passivas (com a fúria de vida baixa).
func _mult_dano() -> float:
	var m := 1.0 + _passiva("dano_pct")
	if float(vida) / maxf(1.0, _vida_max()) < 0.35:
		m += _passiva("furia_baixa")
	return maxf(0.2, m)


func _atualizar_almas() -> void:
	if _hud_almas == null:
		return
	var custo := ArvorePassiva.custo(alocados)
	_hud_almas.text = "✦ %d almas do abismo" % almas
	if almas >= custo:
		_hud_almas.text += "   ·   [K] despertar um nó da árvore"


## Almas saem do corpo como fagulhas roxas e voam até o explorador.
func _soltar_almas(origem: Vector3, qtd: int) -> void:
	var n := clampi(qtd, 1, 8)
	for i in n:
		var fag := MeshInstance3D.new()
		var cubo := BoxMesh.new()
		cubo.size = Vector3.ONE * 0.1
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(2.2, 1.2, 4.0)
		cubo.material = mat
		fag.mesh = cubo
		var luz := OmniLight3D.new()
		luz.light_color = Color("#b98cff")
		luz.light_energy = 1.2
		luz.omni_range = 1.5
		fag.add_child(luz)
		sala.add_child(fag)
		var ini := origem + Vector3(randf_range(-0.4, 0.4), 1.0 + randf() * 0.6, randf_range(-0.4, 0.4))
		fag.position = ini
		var topo := ini + Vector3(randf_range(-1.2, 1.2), 1.4 + randf(), randf_range(-1.2, 1.2))
		var parte := qtd / n + (1 if i < qtd % n else 0)
		var tw := fag.create_tween()
		tw.tween_interval(0.25 + i * 0.08)
		tw.tween_method(func(k: float):
			if not is_instance_valid(jogador):
				return
			var alvo := jogador.position + Vector3(0, 1.0, 0)
			var a := ini.lerp(topo, k)
			var b2 := topo.lerp(alvo, k)
			fag.position = a.lerp(b2, k)
			fag.rotation = Vector3(k * 9.0, k * 7.0, 0), 0.0, 1.0, 0.75)
		tw.tween_callback(func():
			almas += parte
			_atualizar_almas()
			Som.tocar("alma", jogador.position, -10.0, 1.0 + randf() * 0.2, 0.0)
			fag.queue_free())


func _soltar_moedas_elite(pos: Vector3, n_andar: int) -> void:
	var qtd := 3 + n_andar * 2
	moedas += qtd
	_atualizar_moedas()
	flutuante(pos + Vector3(0, 2.2, 0), "+%d moedas" % qtd, Color("#ffd36b"))
	Som.tocar("moeda", pos, -4.0)


## Texto que sobe e some sobre um ponto do mundo.
func flutuante(pos: Vector3, texto: String, cor: Color) -> void:
	var l := Label3D.new()
	l.text = texto
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64
	l.outline_size = 14
	l.pixel_size = 0.006
	l.modulate = cor
	l.outline_modulate = Color(0, 0, 0, 0.85)
	sala.add_child(l)
	l.position = pos
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position", pos + Vector3(0, 0.9, 0), 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


func _mover_jogador(delta: float) -> void:
	var entrada := _entrada_bot() if _auto else Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	var dir := Vector3(entrada.x, 0, entrada.y).rotated(Vector3.UP, YAW_CAMERA)
	if dir.length() > 1.0:
		dir = dir.normalized()
	if _rolando > 0.0:
		_rolando -= delta
		var k := clampf(_rolando / 0.45, 0.0, 1.0)
		_andar(_rolar_dir * (2.0 + 6.5 * k) * delta)
		_checar_portas()
		return
	var vel_max := VELOCIDADE * (1.0 + bolsa.stat("velocidade"))
	if agachado:
		vel_max = VEL_AGACHADO
	if _guardando and _pode_guardar():
		vel_max = minf(vel_max, VEL_GUARDA)
	if _carregando:
		vel_max *= 0.35
	if _lento_gelo > 0.0:
		vel_max *= 0.55
	if _bebendo:
		vel_max *= 0.45
	elif _acao_t > 0.0 or cambaleio > 0.0:
		vel_max = 0.0
	var alvo := dir * vel_max
	var taxa := ACELERACAO if alvo.length() > _vel.length() else FREIO
	_vel = _vel.move_toward(alvo, taxa * delta)
	if _vel.length() > 0.01:
		_andar(_vel * delta)
	# virar: com limite de velocidade (nada de girar na hora)
	if (_carregando or (_guardando and _pode_guardar()) or (_acao_t > 0.0 and _tempo < _impacto_em)) and not _auto:
		var giro := GIRO_PREPARO if _acao_t > 0.0 or _carregando else GIRO_LIVRE * 0.7
		_virar_para_mouse(delta, giro)
	elif dir.length() > 0.1 and _acao_t <= 0.0 and cambaleio <= 0.0:
		_virar_para(dir, GIRO_LIVRE, delta)
	if _vel.length() > 0.25:
		jogador.tocar(E.ANDAR)
	else:
		jogador.tocar(E.PARADO)
	_passos(delta)
	_checar_portas()


func _virar_para(dir: Vector3, vel_ang: float, delta: float) -> void:
	var alvo := atan2(dir.x, dir.z)
	var dif := wrapf(alvo - jogador.rotation.y, -PI, PI)
	jogador.rotation.y += clampf(dif, -vel_ang * delta, vel_ang * delta)


func _passos(delta: float) -> void:
	var v := _vel.length()
	if v < 0.4 or _altura > 0.0:
		_passo_t = minf(_passo_t, 0.1)
		return
	_passo_t -= delta * v / VELOCIDADE
	if _passo_t <= 0.0:
		_passo_t = 0.5 if agachado else 0.36
		Som.tocar("passo", jogador.position, -15.0 if agachado else -8.0, 1.0, 0.12)


func _andar(passo: Vector3) -> void:
	var p := jogador.position
	if sala.pode_andar(p + passo, 0.35):
		p += passo
	elif sala.pode_andar(p + Vector3(passo.x, 0, 0), 0.35):
		p.x += passo.x
	elif sala.pode_andar(p + Vector3(0, 0, passo.z), 0.35):
		p.z += passo.z
	jogador.position = p


func _checar_portas() -> void:
	var saida := sala.saida(jogador.position)
	if saida != "":
		_atravessar(saida)


## Ponto do chão (y = 0) embaixo do mouse.
func _ponto_mouse() -> Vector3:
	var tela := get_viewport().get_mouse_position()
	var origem := _camera.project_ray_origin(tela)
	var raio := _camera.project_ray_normal(tela)
	if absf(raio.y) < 0.001:
		return jogador.position
	var t := -origem.y / raio.y
	return origem + raio * t


## Vira para o mouse com velocidade máxima `vel_ang` (rad/s).
func _virar_para_mouse(delta: float, vel_ang: float) -> void:
	var para := _ponto_mouse() - jogador.position
	para.y = 0.0
	if para.length() > 0.2:
		_virar_para(para.normalized(), vel_ang, delta)


func _frente() -> Vector3:
	return Vector3(sin(jogador.rotation.y), 0, cos(jogador.rotation.y))


## O bot: vai até o inimigo mais perto e ataca; sem inimigos, segue para uma
## porta (de preferência para uma sala ainda não visitada).
func _entrada_bot() -> Vector2:
	var alvo := Vector3.INF
	var melhor := INF
	for e in sala.inimigos:
		var dist := (e["rig"] as RigVoxel).position.distance_to(jogador.position)
		if dist < melhor:
			melhor = dist
			alvo = (e["rig"] as RigVoxel).position
	if alvo != Vector3.INF:
		if not jogador.bolsa_na_mao and is_instance_valid(_bolsa_fora) and not _bolsa_voando and melhor > 2.0:
			alvo = _bolsa_fora.position
		elif melhor < 1.5:
			var para := alvo - jogador.position
			jogador.rotation.y = atan2(para.x, para.z)
			_ataque_bot()
			return Vector2.ZERO
	elif not _desejo_bot().is_empty():
		var desejo := _desejo_bot()
		alvo = desejo["pos"]
		if _dist_chao(alvo) < desejo["raio"]:
			(desejo["acao"] as Callable).call()
			_caminho.clear()
			return Vector2.ZERO
	elif sala.def["tipo"] == "escada":
		# guardião vencido: vai até o selo e desce
		var lado := "n" if not sala.tem_porta("n") else "o"
		alvo = sala.pos_porta(lado) - sala._normal_porta(lado) * 1.3
		if jogador.position.distance_to(alvo) < 0.6 and not _transicao:
			print("[bot] rompeu o selo, descendo ao andar ", _numero + 1, " | ", bolsa.descricao_golpe())
			_descer()
			return Vector2.ZERO
	else:
		if _alvo_porta == "" or not sala.tem_porta(_alvo_porta):
			var opcoes: Array = []
			for dir in Sala.DIRS:
				if sala.tem_porta(dir):
					opcoes.append(dir)
			opcoes.sort_custom(func(a, b): return int(andar["salas"][sala.def["portas"][a]]["visitada"]) < int(andar["salas"][sala.def["portas"][b]]["visitada"]))
			_alvo_porta = opcoes[0] if randf() < 0.8 else opcoes[randi() % opcoes.size()]
		alvo = sala.pos_porta(_alvo_porta) + sala._normal_porta(_alvo_porta) * 0.6
		# primeiro alinha com a porta, depois atravessa
		var na_frente := sala.pos_porta(_alvo_porta) - sala._normal_porta(_alvo_porta) * 1.2
		if jogador.position.distance_to(na_frente) > 0.5 and (jogador.position - sala.pos_porta(_alvo_porta)).dot(-sala._normal_porta(_alvo_porta)) > 0.9:
			alvo = na_frente
	var dir_mundo := (alvo - jogador.position)
	dir_mundo.y = 0.0
	# segue um caminho calculado na grade (recalcula a cada ~0.5 s)
	_recalc_caminho -= get_process_delta_time()
	if _recalc_caminho <= 0.0 or _caminho.is_empty():
		_recalc_caminho = 0.5
		_caminho = sala.caminho(jogador.position, alvo)
	while _caminho.size() > 1 and Vector2(_caminho[0].x - jogador.position.x, _caminho[0].z - jogador.position.z).length() < 0.3:
		_caminho.remove_at(0)
	var frente := dir_mundo.normalized()
	if not _caminho.is_empty():
		var prox := _caminho[0] - jogador.position
		prox.y = 0.0
		if prox.length() > 0.05:
			frente = prox.normalized()
	var d := frente.rotated(Vector3.UP, -YAW_CAMERA)
	return Vector2(d.x, d.z)


## O bot alterna os golpes para testar tudo: combo, carga, mergulho, arremesso.
var _bot_n := 0


func _ataque_bot() -> void:
	if _acao_t > 0.0 or _carregando or _altura > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	_bot_n += 1
	if not jogador.bolsa_na_mao:
		_atacar()
	elif vida <= 4 and frascos > 0:
		print("[bot] bebe do frasco")
		_beber()
	elif _bot_n % 9 == 4:
		print("[bot] pulo + mergulho")
		_pular()
		get_tree().create_timer(0.25).timeout.connect(_atacar)
	elif _bot_n % 9 == 7:
		print("[bot] golpe carregado")
		_carregando = true
		jogador.carga = 0.5
		get_tree().create_timer(0.6).timeout.connect(func(): _soltar_forte(1.0))
	elif _bot_n % 7 == 5 and sala.inimigos.size() >= 2:
		_arremessar()
	else:
		_atacar()


var _bot_guarda_t := 0.0


## O bot apara (às vezes erra de propósito) e rola dos golpes de perigo.
func _defesa_bot() -> void:
	if _bot_guarda_t > 0.0:
		_bot_guarda_t -= get_process_delta_time()
		if _bot_guarda_t <= 0.0:
			_guarda_soltar()
		return
	for e in sala.inimigos:
		if e.get("fase", "") != "aviso" or e["t_fase"] > 0.16 or e["t_fase"] <= 0.0:
			continue
		var at: Dictionary = e["ataque"]
		if at["tipo"] in ["projetil", "area_alvo"]:
			continue
		if _dist_chao((e["rig"] as RigVoxel).position) > 4.5:
			continue
		if randf() < 0.25:
			return
		if e["perigo_vis"]:
			_esquivar()
		else:
			_guarda_apertar()
			_bot_guarda_t = 0.35
		return
	for p in ia.projeteis:
		var no: Node3D = p["no"]
		if not p["refletido"] and is_instance_valid(no) and _dist_chao(no.global_position) < 1.3:
			if p["perigo"]:
				_esquivar()
			elif randf() < 0.8:
				_guarda_apertar()
				_bot_guarda_t = 0.3
			return


func _alvo_arremesso_bot() -> Vector3:
	var melhor := Vector3.INF
	for e in sala.inimigos:
		var p := (e["rig"] as RigVoxel).position
		if melhor == Vector3.INF or p.distance_to(jogador.position) < melhor.distance_to(jogador.position):
			melhor = p
	return melhor if melhor != Vector3.INF else jogador.position + _frente() * 3.0


## O que o bot quer pegar/abrir nesta sala: {pos, raio, acao} ou vazio.
func _desejo_bot() -> Dictionary:
	if not jogador.bolsa_na_mao and is_instance_valid(_bolsa_fora) and not _bolsa_voando:
		return {"pos": _bolsa_fora.position, "raio": 0.5, "acao": _recolher_bolsa}
	for bau in sala.baus:
		return {"pos": bau["pos"], "raio": 1.2, "acao": _abrir_bau.bind(bau)}
	for corpo in sala.corpos_com_bolsa:
		return {"pos": corpo["pos"], "raio": 1.2, "acao": _revirar_corpo.bind(corpo)}
	for entrada in sala.itens_chao:
		var it: Dictionary = entrada["item"]
		if it.get("largado", false):
			continue
		var quer := false
		if Bolsa.vai_dentro(it):
			quer = not bolsa.cheia()
		else:
			var atual: Dictionary = bolsa.equipado[Itens.categoria(it)]
			quer = atual.is_empty() or Itens.poder(it) > Itens.poder(atual)
		if quer:
			return {"pos": entrada["pos"], "raio": 0.6, "acao": _pegar.bind(entrada)}
	return {}


func _posicionar_camera(delta: float) -> void:
	if _retrato != "":
		# câmera de teste: perto do explorador ("frente", "costas" ou "lado")
		var ang: float = jogador.rotation.y + {"frente": 0.0, "costas": PI, "lado": PI * 0.5}.get(_retrato, 0.0)
		var centro := jogador.position + Vector3(0, 1.0, 0)
		_camera.position = centro + Vector3(sin(ang) * 5.5, 1.8, cos(ang) * 5.5)
		_camera.look_at(centro)
		return
	var off := Vector3(sin(YAW_CAMERA) * cos(PITCH_CAMERA), -sin(PITCH_CAMERA), cos(YAW_CAMERA) * cos(PITCH_CAMERA)) * _dist_camera
	# Enquadra a sala inteira (estilo diorama), puxando um pouco para o jogador.
	# salas pequenas: diorama inteiro; salas grandes: a câmera segue você
	var maior := maxf(sala.w, sala.d)
	_dist_camera = 8.0 + minf(maior, 7.0) * 1.6
	var seguir := 0.45 if maior <= 6.0 else 0.92
	var alvo := Vector3.ZERO.lerp(jogador.position, seguir) + Vector3(0, 0.4, 0)
	var desejada := alvo + off
	_camera.position = _camera.position.lerp(desejada, minf(1.0, delta * 5.0))
	_tremor = maxf(0.0, _tremor - delta * 2.5)
	if _tremor > 0.0:
		_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _tremor * 0.15
	_camera.look_at(_camera.position - off)


# --- Combate ------------------------------------------------------------------

## Clique: próximo golpe do combo (lado, revés, giro). Cada golpe compromete:
## não dá para andar nem virar depois do impacto. No ar vira mergulho; sem a
## bolsa, soco ou a arma do bolso. Perto de alguém vulnerável: golpe fatal.
func _atacar() -> void:
	if _morto or _transicao or _inv_aberto or _loja_aberta:
		return
	if _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		_guardar_buffer("golpe")
		return
	if _altura > 0.05:
		_mergulhar()
		return
	var alvo := _alvo_fatal()
	if not alvo.is_empty():
		_golpe_fatal(alvo)
		return
	if _usando_arma():
		_golpe_arma()
		return
	if not jogador.bolsa_na_mao:
		_golpe_sem_bolsa()
		return
	if not _auto:
		_virar_para_mouse(1.0, 0.45)
	if _tempo - _fim_ultimo_golpe > 0.55:
		_combo = 0
	var g: Dictionary = COMBO[_combo % COMBO.size()]
	_combo = (_combo + 1) % COMBO.size()
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque"))
	jogador.velocidade = vel
	var impacto: float = g["impacto"] / vel
	_acao_t = g["fim"] / vel
	_impacto_em = _tempo + impacto
	_fim_ultimo_golpe = _tempo + _acao_t
	ataque_id += 1
	ruido = maxf(ruido, 5.0)
	_vel *= 0.3
	jogador.tocar(g["estado"])
	get_tree().create_timer(impacto * 0.55, false).timeout.connect(func():
		if jogador.acao_atual() == g["estado"]:
			Som.tocar("golpe", jogador.position, -3.0, 0.85 if g["area"] else 1.0))
	await get_tree().create_timer(impacto, false).timeout
	if _morto or not jogador.bolsa_na_mao or jogador.acao_atual() != g["estado"]:
		return
	_andar(_frente() * 0.18)
	var alcance: float = g["alcance"] + bolsa.stat("alcance")
	if g["area"]:
		_aplicar_golpe(true, jogador.position, alcance, g["mult"], 1.1)
	else:
		_aplicar_golpe(false, jogador.position + _frente() * 1.1, alcance, g["mult"], 1.0)


func _arma() -> Dictionary:
	return bolsa.equipado["bolso"]


## Lutando com a arma da mão? (também quando a bolsa foi arremessada)
func _usando_arma() -> bool:
	return not _arma().is_empty() and (arma_ativa or not jogador.bolsa_na_mao)


func _golpe_da_arma() -> Dictionary:
	return GOLPES_ARMA.get(_arma().get("base", "espada"), GOLPES_ARMA["espada"])


## Golpe com a arma da mão: cada tipo tem ritmo, alcance e forma próprios.
func _golpe_arma() -> void:
	var arma := _arma()
	var g := _golpe_da_arma()
	if not _auto:
		_virar_para_mouse(1.0, 0.45)
	if _tempo - _fim_ultimo_golpe > 0.5:
		_combo = 0
	var anims: Array = g["anims"]
	var estado: int = anims[_combo % anims.size()]
	_combo += 1
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque") + arma["stats"].get("ataque", 0.0))
	var impacto: float = g["impacto"] / vel
	_acao_t = g["fim"] / vel
	_impacto_em = _tempo + impacto
	_fim_ultimo_golpe = _tempo + _acao_t
	ataque_id += 1
	ruido = maxf(ruido, 2.5 if g.has("tiro") else 4.5)
	_vel *= 0.3
	jogador.velocidade = clampf(IMPACTO_ANIM.get(estado, impacto) / impacto, 0.6, 2.2)
	jogador.tocar(estado)
	if not g.has("tiro"):
		get_tree().create_timer(impacto * 0.6, false).timeout.connect(func():
			if jogador.acao_atual() == estado:
				Som.tocar("golpe_pesado" if g.get("pesado", false) else "golpe", jogador.position, -3.0, 1.0 if g.get("pesado", false) else 1.2))
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != estado:
		return
	if g.has("tiro"):
		_disparar_jogador(g, 0.0)
		return
	_andar(_frente() * 0.15)
	var alcance: float = g["alcance"] + arma["stats"].get("alcance", 0.0)
	var pesado: bool = g.get("pesado", false)
	if g.has("area"):
		var centro: Vector3 = jogador.position + _frente() * g["area"] * 0.9
		_aplicar_golpe(true, centro, g["area"] + 0.2, g["mult"], 1.0, g["postura"], pesado)
	else:
		_aplicar_golpe(false, jogador.position + _frente() * alcance * 0.55, alcance, g["mult"], 0.8, g["postura"], pesado, g["arco"])


## Q: troca entre a arma da mão e a bolsa.
func _trocar_arma() -> void:
	if _morto or _transicao:
		return
	if _arma().is_empty():
		_avisar_item("Nenhuma arma na mão  ·  pegue uma ou use Q na bolsa (Tab)")
		return
	if not jogador.bolsa_na_mao:
		return
	if _acao_t > 0.0 or _carregando:
		return
	arma_ativa = not arma_ativa
	_combo = 0
	Som.tocar("equipar", jogador.position, -6.0)
	_avisar_item(("Arma: " + _arma()["nome"]) if arma_ativa else "Lutando com a bolsa")
	_atualizar_bolsa()


## Flecha (arco) ou orbe mágico (cajado) na direção do mouse.
func _disparar_jogador(g: Dictionary, carga: float) -> void:
	var flecha: bool = g["tiro"] == "flecha"
	var dir := _frente()
	if not _auto:
		var para := _ponto_mouse() - jogador.position
		para.y = 0.0
		if para.length() > 0.3:
			dir = para.normalized()
	var els := _elementos_atuais()
	var cor: Color = Bolsa.ELEMENTOS[els[0]]["cor"] if not els.is_empty() else (Color("#fff1c8") if flecha else Color("#b98cff"))
	var no := Node3D.new()
	var corpo := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if flecha:
		var haste := BoxMesh.new()
		haste.size = Vector3(0.04, 0.04, 0.62)
		mat.albedo_color = Color("#8a6a48")
		haste.material = mat
		corpo.mesh = haste
		var ponta := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.08, 0.08, 0.12)
		var mp := StandardMaterial3D.new()
		mp.albedo_color = cor
		mp.emission_enabled = true
		mp.emission = cor
		mp.emission_energy_multiplier = 4.0 if not els.is_empty() else 1.0
		pm.material = mp
		ponta.mesh = pm
		ponta.position = Vector3(0, 0, 0.34)
		no.add_child(ponta)
	else:
		var esfera := SphereMesh.new()
		esfera.radius = 0.16 + 0.08 * carga
		esfera.height = esfera.radius * 2.0
		mat.albedo_color = cor
		mat.emission_enabled = true
		mat.emission = cor
		mat.emission_energy_multiplier = 6.0
		esfera.material = mat
		corpo.mesh = esfera
		var luz := OmniLight3D.new()
		luz.light_color = cor
		luz.light_energy = 2.0
		luz.omni_range = 2.5
		no.add_child(luz)
	no.add_child(corpo)
	if not els.is_empty() or not flecha:
		var rastro := _fx(els[0] if not els.is_empty() else "abismo", "aura")
		rastro.amount = 16
		rastro.emission_sphere_radius = 0.06
		no.add_child(rastro)
	sala.add_child(no)
	no.global_position = jogador.position + Vector3(0, 1.05, 0) + dir * 0.45
	no.rotation.y = atan2(dir.x, dir.z)
	var mult: float = g["mult"] + 1.6 * carga
	_tiros.append({
		"no": no, "vel": dir * (g["vel"] + 9.0 * carga), "vida": 1.6,
		"dano": maxi(1, roundi(_dano_base() * mult * (_mult_dano() + _passiva("tiro_pct")))), "postura": g["postura"] * (1.0 + 1.5 * carga),
		"perfura": carga >= 1.0 or _passiva("perfura") > 0.0, "atingidos": [],
	})
	if flecha:
		Som.tocar("esquiva", jogador.position, -4.0, 1.6)
	else:
		Som.tocar("projetil_lanca", jogador.position, -4.0, 1.2)


func _atualizar_tiros(delta: float) -> void:
	for t in _tiros.duplicate():
		var no: Node3D = t["no"]
		if not is_instance_valid(no):
			_tiros.erase(t)
			continue
		t["vida"] -= delta
		var vel: Vector3 = t["vel"]
		var pos := no.global_position + vel * delta
		no.global_position = pos
		var chao := Vector3(pos.x, 0, pos.z)
		if t["vida"] <= 0.0 or not sala.pode_andar(chao, 0.05, true):
			_poeira(chao, 0.4)
			Som.tocar("projetil_impacto", chao, -12.0, 1.4)
			no.queue_free()
			_tiros.erase(t)
			continue
		for e in sala.inimigos.duplicate():
			if e in t["atingidos"]:
				continue
			var rig: RigVoxel = e["rig"]
			if Vector2(rig.position.x - pos.x, rig.position.z - pos.z).length() < 0.6:
				t["atingidos"].append(e)
				if _ferir(e, vel.normalized(), t["dano"], true, t["postura"], false):
					Som.tocar("impacto", pos, -4.0, 1.3)
				var els := _elementos_atuais()
				if not els.is_empty():
					_explosao(pos, els, 0.5)
				if not t["perfura"]:
					no.queue_free()
					_tiros.erase(t)
					break


## Sem a bolsa: corte com a arma do bolso ou soco.
func _golpe_sem_bolsa() -> void:
	var arma: Dictionary = bolsa.equipado["bolso"]
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque") + arma.get("stats", {}).get("ataque", 0.0))
	var com_arma := not arma.is_empty()
	var estado := E.CORTE if com_arma else E.SOCO
	if not _auto:
		_virar_para_mouse(1.0, 0.45)
	_acao_t = (0.52 if com_arma else 0.4) / vel
	var impacto := (0.2 if com_arma else 0.14) / vel
	_impacto_em = _tempo + impacto
	ataque_id += 1
	ruido = maxf(ruido, 4.0)
	_vel *= 0.3
	jogador.tocar(estado)
	Som.tocar("golpe", jogador.position, -6.0, 1.25)
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != estado:
		return
	var alcance: float = (1.8 + arma.get("stats", {}).get("alcance", 0.0)) if com_arma else 1.4
	_aplicar_golpe(false, jogador.position + _frente() * 0.9, alcance, 1.0 if com_arma else 0.6, 0.5, 0.7)


## Segurando o clique: depois de um instante começa a carregar o golpe forte.
func _segurar_clique(delta: float) -> void:
	if _clique_t < 0.0:
		return
	_clique_t += delta
	if not _carregando and _clique_t >= TEMPO_SEGURAR and (jogador.bolsa_na_mao or _usando_arma()) and _altura <= 0.0 and _acao_t <= 0.0 and _rolando <= 0.0 and cambaleio <= 0.0:
		_carregando = true
		_carga_cheia = false
		_buffer = ""
		Som.tocar("carga", jogador.position, -6.0, 1.0, 0.0)
	if _carregando:
		jogador.carga = clampf((_clique_t - TEMPO_SEGURAR) / 1.1, 0.01, 1.0)
		_brilho_golpe = maxf(_brilho_golpe, jogador.carga * 0.8)
		if jogador.carga >= 1.0:
			_tremor = maxf(_tremor, 0.12)
			if not _carga_cheia:
				_carga_cheia = true
				Som.tocar("carga_max", jogador.position, -4.0, 1.0, 0.0)


func _soltar_clique() -> void:
	if _clique_t < 0.0:
		return
	var t := _clique_t
	_clique_t = -1.0
	if _carregando:
		_soltar_forte(jogador.carga)
	elif t < TEMPO_SEGURAR + 0.3:
		_atacar()


## Golpe forte: lento, mas quebra postura; quanto mais carregado, mais forte.
func _soltar_forte(carga: float) -> void:
	_carregando = false
	jogador.carga = 0.0
	if _morto or cambaleio > 0.0:
		return
	if _usando_arma():
		_forte_arma(carga)
		return
	if not jogador.bolsa_na_mao:
		return
	if not _auto:
		_virar_para_mouse(1.0, 0.5)
	_acao_t = 0.9
	var impacto := 0.19
	_impacto_em = _tempo + impacto
	ataque_id += 1
	ruido = maxf(ruido, 6.0)
	jogador.tocar(E.FORTE)
	Som.tocar("golpe_pesado", jogador.position, -2.0)
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != E.FORTE:
		return
	_bonus_elem = 1 if carga >= 1.0 else 0
	var centro := jogador.position + _frente() * 1.3
	_aplicar_golpe(true, centro, 1.6 + carga * 0.9 + bolsa.stat("alcance"), 1.6 + 1.6 * carga, 1.0 + carga, 1.6 + 1.4 * carga, true)
	_bonus_elem = 0
	_tremor = 0.6 + carga * 0.6
	if carga >= 1.0:
		_avisar_item("GOLPE MÁXIMO!")


## Golpe forte com a arma da mão (ou disparo carregado do arco/cajado).
func _forte_arma(carga: float) -> void:
	var g := _golpe_da_arma()
	if not _auto:
		_virar_para_mouse(1.0, 0.5)
	ataque_id += 1
	jogador.velocidade = 1.0
	if g.has("tiro"):
		_acao_t = 0.45
		_impacto_em = _tempo
		jogador.tocar(E.DISPARO)
		_disparar_jogador(g, carga)
		if carga >= 1.0:
			_avisar_item("TIRO MÁXIMO!")
		return
	_acao_t = 0.95
	var impacto := 0.19
	_impacto_em = _tempo + impacto
	ruido = maxf(ruido, 6.0)
	jogador.tocar(E.FORTE)
	Som.tocar("golpe_pesado", jogador.position, -2.0)
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != E.FORTE:
		return
	var arma := _arma()
	var alcance: float = g.get("alcance", 1.9) + arma["stats"].get("alcance", 0.0) + 0.3 * carga
	var centro := jogador.position + _frente() * alcance * 0.6
	_aplicar_golpe(true, centro, alcance * 0.6 + 0.4 * carga, (1.5 + 1.4 * carga) * g["mult"], 1.0 + carga, (1.6 + 1.4 * carga) * g["postura"], true)
	_tremor = 0.5 + carga * 0.6
	if carga >= 1.0:
		_avisar_item("GOLPE MÁXIMO!")


## Guarda uma ação apertada no meio de outra (executa quando ficar livre).
func _guardar_buffer(acao: String) -> void:
	_buffer = acao
	_buffer_t = 0.35


func _executar_buffer() -> void:
	if _buffer == "" or _buffer_t <= 0.0:
		_buffer = ""
		return
	if _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	var acao := _buffer
	_buffer = ""
	match acao:
		"golpe": _atacar()
		"rolar": _esquivar()
		"guarda":
			if _guardando:
				_guarda_apertar()


func _cancelar_acao() -> void:
	jogador.parar_acao()
	jogador.velocidade = 1.0
	_acao_t = 0.0
	_impacto_em = -10.0
	_carregando = false
	jogador.carga = 0.0


# --- Guarda, aparar e golpe fatal -------------------------------------------------

func _pode_guardar() -> bool:
	return _rolando <= 0.0 and cambaleio <= 0.0 and _acao_t <= 0.0 and not _bebendo and _altura <= 0.0


## Clique direito: ergue a guarda. Apertar no instante do golpe = aparar.
func _guarda_apertar() -> void:
	if _morto or _transicao or _inv_aberto or _loja_aberta:
		return
	_guardando = true
	if _rolando > 0.0 or cambaleio > 0.0 or _bebendo or _altura > 0.0:
		return
	if _acao_t > 0.0:
		# dá para cancelar o preparo do golpe (antes do impacto) ou o fim dele
		if _tempo < _impacto_em or _acao_t < 0.22:
			_cancelar_acao()
		else:
			_guardar_buffer("guarda")
			return
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	var spam := _tempo - _ultimo_aperto_guarda < 0.45
	_ultimo_aperto_guarda = _tempo
	_aparar_t = _tempo
	_janela = (JANELA_APARAR_SPAM if spam else JANELA_APARAR) + _passiva("aparar")
	Som.tocar("guarda", jogador.position, -12.0)


func _guarda_soltar() -> void:
	_guardando = false


## Um golpe inimigo chegou. Devolve "aparado", "bloqueado", "esquivou" ou "acertou".
## g = {dano, perigo, origem, dono, tipo, elemento, lento}
func receber_golpe(g: Dictionary) -> String:
	if _morto or _transicao:
		return "esquivou"
	if _invulneravel > 0.0 or (_rolando > 0.07 and _rolando < 0.4):
		return "esquivou"
	var para: Vector3 = g["origem"] - jogador.position
	para.y = 0.0
	var dir := para.normalized() if para.length() > 0.05 else _frente()
	var de_frente := _frente().dot(dir) > 0.1
	var ponto := jogador.position + dir * 0.55 + Vector3(0, 0.9, 0)
	if not g["perigo"] and de_frente and _pode_guardar() and (_guardando or _tempo - _aparar_t <= _janela):
		if _tempo - _aparar_t <= _janela:
			postura = minf(100.0, postura + 3.0)
			_t_postura = 0.0
			jogador.tocar(E.APARAR)
			Som.tocar("aparar", ponto, 0.0)
			_faiscas(ponto, 1.4)
			_hitstop(0.09)
			_tremor = maxf(_tremor, 0.35)
			_dica("aparar_ok", "Aparou! Cada golpe aparado enche a postura do inimigo. Encha tudo e golpeie: golpe fatal.")
			return "aparado"
		postura += g["dano"] * 12.0 * (1.0 + _passiva("bloqueio_custo"))
		_t_postura = 0.0
		Som.tocar("bloqueio", ponto, -2.0)
		_faiscas(ponto, 0.6)
		_andar(-dir * 0.25)
		_tremor = maxf(_tremor, 0.25)
		if postura >= 100.0:
			_quebrar_guarda()
		else:
			_dica("aparar", "Bloquear gasta postura. Aperte o clique direito NO INSTANTE do golpe para aparar.")
		return "bloqueado"
	_sofrer_dano(g, dir)
	return "acertou"


func _sofrer_dano(g: Dictionary, dir: Vector3) -> void:
	var defesa := bolsa.stat("defesa")
	var dano := maxi(1, roundi(g["dano"] * (1.0 - minf(0.5, 0.06 * defesa))))
	vida = maxi(0, vida - dano)
	postura = minf(99.0, postura + dano * 4.0)
	_t_postura = 0.0
	_invulneravel = 0.45
	vinheta = 0.9
	_tremor = maxf(_tremor, 0.6 + 0.1 * dano)
	_hitstop(0.06)
	Som.tocar("jogador_dano", jogador.position, 0.0)
	if g.get("elemento", "") in Bolsa.ELEMENTOS:
		_explosao(jogador.position + Vector3(0, 0.8, 0), [g["elemento"]], 0.6)
	if g.get("lento", 0.0) > 0.0:
		_lento_gelo = g["lento"]
	if _auto:
		print("[bot] levou %d de dano de %s (vida %d)" % [dano, g["dono"].get("nome", "?"), vida])
	if g.get("perigo", false):
		_dica("perigo", "O losango vermelho é um golpe que não dá para aparar. Role com [Shift] ou saia da área.")
	if vida == 0:
		var amuleto := _item_com_poder("segunda_chance")
		if not amuleto.is_empty():
			amuleto["poder"] = ""
			amuleto["nome"] += " (gasto)"
			vida = maxi(1, _vida_max() / 2)
			_explosao(jogador.position + Vector3(0, 0.8, 0), ["abismo", "fogo"], 1.5)
			_mostrar_titulo("A morte foi recusada", "O medalhão se apaga. Não vai acontecer de novo.")
			return
		_morrer()
		return
	if vida <= _vida_max() / 3 and frascos > 0:
		_dica("frasco", "Pouca vida: [R] bebe do frasco. Beber deixa você aberto; afaste-se antes.")
	_cancelar_acao()
	_bebendo = false
	_guardando = _guardando and not _auto
	jogador.tocar(E.DANO)
	_acao_t = 0.45 if dano < 4 else 0.8
	_impacto_em = -10.0
	_vel = Vector3.ZERO
	_andar(-dir * (0.35 if dano < 4 else 0.7))


func _quebrar_guarda() -> void:
	postura = 100.0
	cambaleio = 1.3
	_guardando = false
	_cancelar_acao()
	jogador.tocar(E.RECUO)
	Som.tocar("postura_quebrada", jogador.position, 0.0)
	_tremor = maxf(_tremor, 0.8)
	_avisar_item("Guarda quebrada!")


## O inimigo aparou o golpe do jogador: tropeço curto.
func _recuar_aparado() -> void:
	_cancelar_acao()
	postura = minf(99.0, postura + 18.0)
	_t_postura = 0.0
	jogador.tocar(E.RECUO)
	_acao_t = 0.6
	_tremor = maxf(_tremor, 0.4)


func ao_quebrar_postura(e: Dictionary) -> void:
	_avisar_item("POSTURA QUEBRADA  ·  golpeie: golpe fatal")
	_tremor = maxf(_tremor, 0.7)
	_hitstop(0.12)
	_explosao((e["rig"] as RigVoxel).position + Vector3(0, 1.0, 0), ["fogo"], 0.6)


func projetil_refletido_acertou(e: Dictionary, p: Dictionary) -> void:
	ia.alertar(e)
	ia.ganhar_postura(e, 35.0)
	Som.tocar("impacto", (e["rig"] as RigVoxel).position, -2.0)
	_dano_inimigo(e, int(p["dano"]) * 2)


## Inimigo vulnerável ao alcance (postura quebrada ou distraído).
func _alvo_fatal() -> Dictionary:
	var melhor: Dictionary = {}
	var menor := 2.2
	for e in sala.inimigos:
		if not e.has("perfil") or not ia.pode_fatal(e):
			continue
		var d := _dist_chao((e["rig"] as RigVoxel).position)
		if d < menor:
			menor = d
			melhor = e
	return melhor


func _golpe_fatal(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var furtivo := ia.furtivo(e)
	var para := rig.position - jogador.position
	para.y = 0.0
	if para.length() > 0.05:
		jogador.rotation.y = atan2(para.x, para.z)
	_acao_t = 1.0
	_impacto_em = _tempo + 0.2
	_invulneravel = 1.1
	ataque_id += 1
	ruido = maxf(ruido, 3.5)
	_vel = Vector3.ZERO
	rig.parar_acao()
	e["atordoado_t"] = maxf(e.get("atordoado_t", 0.0), 1.2)
	e["estado_ia"] = "combate"
	jogador.tocar(E.FORTE)
	Som.tocar("golpe_fatal", rig.position, 0.0, 1.0, 0.03)
	await get_tree().create_timer(0.2, false).timeout
	if not sala.inimigos.has(e):
		return
	_hitstop(0.2)
	_tremor = 1.2
	var els := _elementos_atuais()
	_explosao(rig.position + Vector3(0, 0.8, 0), els if not els.is_empty() else ["fogo"], 1.6)
	_faiscas(rig.position + Vector3(0, 1.0, 0), 2.0, Color(1.0, 0.15, 0.1))
	_avisar_item("GOLPE FURTIVO" if furtivo else "GOLPE FATAL")
	var dano := ia.dano_fatal(e)
	e["hp"] -= dano
	if _auto:
		print("[bot] golpe %s em %s" % ["furtivo" if furtivo else "fatal", e["nome"]])
	if _passiva("fatal_cura") > 0.0:
		_curar(int(_passiva("fatal_cura")))
	if e["hp"] <= 0:
		_matar(e)
	else:
		ia.pos_fatal(e)


func _hitstop(t: float) -> void:
	if not _captura.is_empty():
		return
	Engine.time_scale = 0.06
	get_tree().create_timer(t, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


func tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)


## Faíscas de metal (aparar, bloquear, golpe fatal).
func _faiscas(ponto: Vector3, forca: float, cor := Color(1.0, 0.8, 0.4)) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(18 * forca) + 6
	p.lifetime = 0.45
	var cubo := BoxMesh.new()
	cubo.size = Vector3(0.03, 0.03, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(cor.r * 4.0, cor.g * 4.0, cor.b * 4.0)
	cubo.material = mat
	p.mesh = cubo
	p.particle_flag_align_y = true
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0 * forca
	p.initial_velocity_max = 7.0 * forca
	p.gravity = Vector3(0, -9.0, 0)
	p.damping_min = 2.0
	p.damping_max = 5.0
	p.position = ponto
	sala.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 5.0 * forca
	luz.omni_range = 3.0
	luz.position = ponto
	sala.add_child(luz)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.25)
	tw.tween_callback(luz.queue_free)


# --- Frasco, agachar e descanso --------------------------------------------------

## R: bebe do frasco (cura). Leva tempo e deixa o explorador aberto; se apanhar
## no meio, o gole se perde.
func _beber() -> void:
	if _morto or _transicao or _altura > 0.0 or _bebendo:
		return
	if frascos <= 0:
		Som.tocar("frasco_vazio", null, -4.0)
		_avisar_item("Frascos vazios  ·  descanse numa fogueira")
		return
	if _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	frascos -= 1
	_bebendo = true
	_carregando = false
	jogador.carga = 0.0
	_acao_t = 1.0
	_impacto_em = -10.0
	jogador.tocar(E.BEBER)
	Som.tocar("cura", jogador.position, -2.0, 1.0, 0.02)
	await get_tree().create_timer(0.6, false).timeout
	if not _bebendo or _morto:
		return
	_curar(maxi(1, roundi((CURA_FRASCO + bolsa.stat("vida") * 0.3) * (1.0 + _passiva("cura_pct")))))
	await get_tree().create_timer(0.35, false).timeout
	_bebendo = false


func _alternar_agachar() -> void:
	if _morto:
		return
	agachado = not agachado
	jogador.agachado = agachado
	Som.tocar("guarda", jogador.position, -16.0, 0.7)


## Descansar na fogueira: enche os frascos e a vida, mas os mortos do andar
## se levantam (menos o guardião).
func _descansar() -> void:
	if ia.em_combate():
		_avisar_item("Não dá para descansar em combate")
		return
	_transicao = true
	Som.tocar("cura", null, -3.0, 0.8, 0.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.85, 0.6)
	tw.tween_callback(func():
		vida = _vida_max()
		frascos = frascos_max()
		postura = 0.0
		for s in andar["salas"]:
			if s["tipo"] != "escada":
				s["mortos"].clear()
		_mostrar_titulo("Você descansa junto ao fogo", "Os frascos se enchem. Em algum lugar, os mortos se levantam."))
	tw.tween_interval(0.6)
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _transicao = false)


# --- Pulo, mergulho e deslize ---------------------------------------------------

func _pular() -> void:
	if _altura > 0.0 or _morto or _transicao or _carregando or _inv_aberto or _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	_vel_y = 6.0
	_altura = 0.01
	jogador.no_ar = true
	agachado = false
	jogador.agachado = false
	ruido = maxf(ruido, 3.0)
	Som.tocar("pulo", jogador.position, -6.0)


## Clique no ar: para no alto erguendo a bolsa e despenca com tudo.
func _mergulhar() -> void:
	if _mergulho != 0 or not jogador.bolsa_na_mao:
		return
	_mergulho = 1
	_t_mergulho = 0.0
	_vel_y = 0.0
	_acao_t = 0.9
	ataque_id += 1
	jogador.tocar(E.MERGULHO)
	Som.tocar("golpe_pesado", jogador.position, -3.0, 1.1)


func _fisica_pulo(delta: float) -> void:
	if _altura <= 0.0 and _mergulho == 0:
		return
	if _mergulho == 1:
		_t_mergulho += delta
		if _t_mergulho >= 0.14:
			_mergulho = 2
			_vel_y = -15.0
	else:
		_vel_y -= GRAVIDADE * delta
	_altura += _vel_y * delta
	if _altura <= 0.0:
		_altura = 0.0
		_vel_y = 0.0
		jogador.no_ar = false
		Som.tocar("aterrissagem", jogador.position, -6.0)
		if _mergulho != 0:
			_mergulho = 0
			_acao_t = 0.55
			_bonus_elem = 1
			_aplicar_golpe(true, jogador.position, 2.4 + bolsa.stat("alcance"), 2.0, 1.6, 2.2, true)
			_bonus_elem = 0
			_tremor = 1.0
			_poeira(jogador.position, 1.5)
	jogador.position.y = 0.2 + _altura


## Shift: rolamento na direção em que anda (sem direção: passo para trás).
## Invulnerável no meio do rolamento.
func _esquivar() -> void:
	if _recarga_rolar > 0.0 or _morto or _transicao or _altura > 0.0 or _inv_aberto or _bebendo or cambaleio > 0.0:
		return
	if _acao_t > 0.0:
		if _tempo < _impacto_em or _acao_t < 0.25:
			_cancelar_acao()
		else:
			_guardar_buffer("rolar")
			return
	var entrada := Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	if _auto:
		entrada = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	var para_tras := entrada.length() < 0.1
	_rolar_dir = -_frente() if para_tras else Vector3(entrada.x, 0, entrada.y).rotated(Vector3.UP, YAW_CAMERA).normalized()
	if not para_tras:
		jogador.rotation.y = atan2(_rolar_dir.x, _rolar_dir.z)
	_rolando = 0.45
	_recarga_rolar = 0.8 * maxf(0.4, 1.0 - _passiva("rolar"))
	jogador.velocidade = 1.0
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	agachado = false
	jogador.agachado = false
	_vel = Vector3.ZERO
	ruido = maxf(ruido, 3.0)
	jogador.tocar(E.DESLIZE if para_tras else E.ROLAR)
	Som.tocar("esquiva", jogador.position, -4.0)
	_poeira(jogador.position, 0.6)


# --- Arremesso da bolsa ---------------------------------------------------------

## Clique direito: a bolsa voa até o mouse e explode ativando todos os itens.
## Ela fica no chão; até pegar de volta, soco ou arma do bolso.
func _arremessar() -> void:
	if not jogador.bolsa_na_mao or _morto or _transicao or _inv_aberto or _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	var alvo := _ponto_mouse() if not _auto and _acao_teste == "" else _alvo_arremesso_bot()
	alvo.y = 0.0
	var para := alvo - jogador.position
	para.y = 0.0
	if para.length() > 7.0:
		alvo = jogador.position + para.normalized() * 7.0
	# não deixa cair na água ou no abismo
	var origem := Vector3(jogador.position.x, 0, jogador.position.z)
	for i in 20:
		if sala.pode_andar(alvo, 0.3):
			break
		alvo = alvo.lerp(origem, 0.15)
	jogador.rotation.y = atan2(para.x, para.z)
	_carregando = false
	jogador.carga = 0.0
	_acao_t = 0.6
	_impacto_em = _tempo + 0.27
	ataque_id += 1
	jogador.tocar(E.ARREMESSO)
	await get_tree().create_timer(0.27, false).timeout
	if _morto or not jogador.bolsa_na_mao:
		return
	jogador.bolsa_na_mao = false
	Som.tocar("arremesso", jogador.position, -2.0)
	_atualizar_bolsa()
	_bolsa_fora = _criar_bolsa_solta()
	sala.add_child(_bolsa_fora)
	var inicio := jogador.position + Vector3(0, 1.3, 0)
	_bolsa_fora.position = inicio
	_bolsa_voando = true
	var dist := inicio.distance_to(alvo)
	var duracao := clampf(dist / 13.0, 0.15, 0.6)
	var tw := _bolsa_fora.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(_bolsa_fora) or not _bolsa_voando:
			return
		var pos := inicio.lerp(alvo + Vector3(0, 0.3, 0), t) + Vector3(0, 4.0 * 1.2 * t * (1.0 - t), 0)
		_bolsa_fora.position = pos
		_bolsa_fora.rotation = Vector3(t * 9.0, t * 4.0, 0)
		for e in sala.inimigos:
			if (e["rig"] as RigVoxel).position.distance_to(Vector3(pos.x, 0.2, pos.z)) < 0.8 and pos.y < 2.0:
				_explodir_bolsa()
				return, 0.0, 1.0, duracao)
	tw.tween_callback(func():
		if _bolsa_voando:
			_explodir_bolsa())


func _criar_bolsa_solta() -> Node3D:
	var no := Node3D.new()
	var origem := jogador.no_parte("bolsa")
	for filho in origem.get_children():
		if filho is MeshInstance3D and filho.name == "Malha":
			var mi := MeshInstance3D.new()
			mi.mesh = (filho as MeshInstance3D).mesh
			mi.position = -CENTRO_BOLSA
			mi.scale = Vector3.ONE * jogador.escala_partes.get("bolsa", 1.0)
			var cor := bolsa.cor_aura()
			mi.set_instance_shader_parameter("aura", Color(cor.r, cor.g, cor.b, cor.a * 0.6))
			no.add_child(mi)
	var luz := OmniLight3D.new()
	var c := bolsa.cor_aura()
	luz.light_color = Color(c.r, c.g, c.b) if c.a > 0.0 else Color("#ffb347")
	luz.light_energy = 1.5
	luz.omni_range = 2.5
	no.add_child(luz)
	for el in bolsa.elementos():
		no.add_child(_fx(el, "aura"))
	return no


## A bolsa estoura: dano dobrado e todos os elementos ativados com força.
func _explodir_bolsa() -> void:
	if not _bolsa_voando or not is_instance_valid(_bolsa_fora):
		return
	_bolsa_voando = false
	var pos := _bolsa_fora.position
	pos.y = 0.0
	_bonus_elem = 2
	var n_el := 0
	for el in bolsa.elementos():
		n_el += bolsa.nivel(el)
	_aplicar_golpe(true, pos, 2.4 + 0.25 * n_el + bolsa.stat("alcance"), 2.0, 2.2, 3.0, true)
	_bonus_elem = 0
	Som.tocar("explosao_bolsa", pos, 0.0)
	ruido = maxf(ruido, 8.0)
	_tremor = 1.0
	_poeira(pos, 1.2)
	_bolsa_fora.position = pos + Vector3(0, 0.35, 0)
	_bolsa_fora.rotation = Vector3(PI * 0.5, randf() * TAU, 0)
	if _auto:
		print("[bot] arremessou a bolsa")


func _pegar_moedas() -> void:
	for m in sala.moedas_chao.duplicate():
		var no: Node3D = m["no"]
		var dist := _dist_chao(no.position)
		if dist < 2.2:
			# imã: as moedas correm para o explorador
			var alvo := Vector3(jogador.position.x, no.position.y, jogador.position.z)
			no.position = no.position.move_toward(alvo, get_process_delta_time() * (4.0 + (2.2 - dist) * 4.0))
		if dist < 0.5:
			var qtd := sala.pegar_moedas(m)
			moedas += qtd
			Som.tocar("moeda", jogador.position, -6.0, 1.0, 0.1)
			_atualizar_moedas()
			_avisar_item("+%d moedas" % qtd)


func _atualizar_moedas() -> void:
	_hud_moedas.text = "◆ %d moedas" % moedas


func _pegar_bolsa_do_chao() -> void:
	if jogador.bolsa_na_mao or _bolsa_voando or not is_instance_valid(_bolsa_fora):
		return
	if _dist_chao(_bolsa_fora.position) < 0.9:
		_recolher_bolsa()


func _recolher_bolsa() -> void:
	if is_instance_valid(_bolsa_fora):
		_bolsa_fora.queue_free()
	_bolsa_fora = null
	_bolsa_voando = false
	if not jogador.bolsa_na_mao:
		jogador.bolsa_na_mao = true
		_atualizar_bolsa()
		_explosao(jogador.position + Vector3(0, 0.9, 0), bolsa.elementos(), 0.3)
		Som.tocar("recolher_bolsa", jogador.position, -4.0)


## Aplica um golpe: `area` = círculo em volta de `centro`; senão, cone à frente
## do jogador até `alcance`. Usa os elementos da bolsa (ou da arma do bolso).
## `postura_mult` = quanto enche a postura; `pesado` = derruba inimigos leves.
func _aplicar_golpe(area: bool, centro: Vector3, alcance: float, mult: float, forca_fx: float, postura_mult := 1.0, pesado := false, arco := 0.05) -> bool:
	var frente := _frente()
	var critico := randf() < bolsa.stat("critico")
	var dano := maxi(1, roundi(_dano_base() * mult * _mult_dano() * (2.0 if critico else 1.0)))
	var acertou := false
	var ferido := false
	for e in sala.inimigos.duplicate():
		var rig: RigVoxel = e["rig"]
		var para := rig.position - (centro if area else jogador.position)
		para.y = 0.0
		var dist := para.length()
		if dist > alcance:
			continue
		if not area and dist > 0.4 and frente.dot(para.normalized()) < arco:
			continue
		acertou = true
		if _ferir(e, para.normalized() if dist > 0.01 else frente, dano, true, postura_mult, pesado):
			ferido = true
	if ferido:
		Som.tocar("impacto_pesado" if pesado else "impacto", centro, -1.0)
		_hitstop(0.1 if pesado else 0.05)
	if ferido and critico:
		_tremor = 1.0
		_avisar_item("CRÍTICO!")
	# Meteoro: o impacto espalha em área.
	var met := _nivel("meteoro")
	if met > 0:
		var raio := 1.0 + 0.4 * met
		for e in sala.inimigos.duplicate():
			var para := (e["rig"] as RigVoxel).position - centro
			para.y = 0.0
			if para.length() < raio and e.get("_atingido_em", -1.0) != _tempo:
				_ferir(e, para.normalized(), 1, false, 0.5, false)
		_tremor = maxf(_tremor, 0.5 + 0.15 * met)
	_brilho_golpe = 1.0
	var els := _elementos_atuais()
	if els.is_empty():
		_poeira(centro + Vector3(0, 0.2, 0), 0.5 * forca_fx)
	else:
		_explosao(centro + Vector3(0, 0.25, 0), els, forca_fx * (1.0 if acertou else 0.6))
		for el: String in els:
			Som.tocar("el_" + el, centro, -7.0 if acertou else -12.0)
	return acertou


func _dano_base() -> float:
	if _usando_arma():
		var extra := 0.0
		for slot: String in ["capacete", "amuleto"]:
			extra += bolsa.equipado[slot].get("stats", {}).get("dano", 0.0)
		return 1.0 + _arma()["stats"].get("dano", 0.0) + extra + _passiva("dano")
	if jogador.bolsa_na_mao:
		return bolsa.dano()
	return 1.0


## Nível de um elemento no golpe atual (bolsa, ou arma da mão).
func _nivel(el: String) -> int:
	if _bolsa_voando or (jogador.bolsa_na_mao and not _usando_arma()):
		var n := bolsa.nivel(el)
		return n + _bonus_elem if n > 0 else 0
	if _usando_arma():
		var n := int(_arma()["stats"].get(el, 0.0) + _passiva(el))
		for slot: String in ["capacete", "amuleto"]:
			n += int(bolsa.equipado[slot].get("stats", {}).get(el, 0.0))
		return n + _bonus_elem if n > 0 else 0
	return 0


func _combo_ativo(a: String, b: String) -> bool:
	return _nivel(a) > 0 and _nivel(b) > 0


func _elementos_atuais() -> Array:
	var lista := []
	for el: String in Bolsa.ELEMENTOS:
		if _nivel(el) > 0:
			lista.append(el)
	return lista


## Dano + efeitos dos elementos. `direto` = acertado pelo golpe (falso = pego
## pela onda do meteoro). Devolve falso se o inimigo bloqueou/aparou.
func _ferir(e: Dictionary, direcao: Vector3, dano: int, direto: bool, postura_mult := 1.0, pesado := false) -> bool:
	var rig: RigVoxel = e["rig"]
	e["_atingido_em"] = _tempo
	var r := ia.golpe_do_jogador(e, dano, postura_mult * (1.0 + _passiva("postura_pct")), pesado)
	var ponto := rig.position + Vector3(0, 0.9, 0) - direcao * 0.3
	if r == "bloqueado":
		Som.tocar("bloqueio", ponto, -2.0)
		_faiscas(ponto, 0.7)
		_tremor = maxf(_tremor, 0.25)
		return false
	if r == "aparado":
		Som.tocar("aparar", ponto, 0.0)
		_faiscas(ponto, 1.2)
		_recuar_aparado()
		_avisar_item("Aparado!")
		return false
	if r == "esquivou":
		Som.tocar("esquiva", ponto, -6.0)
		flutuante(ponto + Vector3(0, 0.8, 0), "esquivou", Color("#d7a6ff"))
		return false
	_tremor = maxf(_tremor, 0.4)
	if pesado or e["perfil"].get("leve", false):
		var empurrao := rig.position + direcao * ((0.45 if pesado else 0.25) + 0.2 * _nivel("meteoro"))
		if sala.pode_andar(empurrao, 0.4, rig.locomocao == RigVoxel.Locomocao.FLUTUANTE):
			rig.position = empurrao
	var fogo := _nivel("fogo")
	var gelo := _nivel("gelo")
	var queima := fogo > 0 and (direto or _combo_ativo("fogo", "meteoro"))
	var congela := gelo > 0 and (direto or _combo_ativo("gelo", "meteoro"))
	if queima:
		e["queima"] = 2.5 + 0.5 * fogo
		e["queima_dps"] = 0.45 + 0.35 * fogo
	if congela:
		e["gelo"] = 2.0 + 0.6 * gelo
		e["gelo_nivel"] = gelo
	if direto and randf() < minf(0.85, 0.25 * _nivel("abismo") + bolsa.stat("roubo")):
		_curar(1)
	if _combo_ativo("fogo", "gelo") and not jogador.bolsa_na_mao:
		dano += 1
	_dano_inimigo(e, dano)
	return true


func _dano_inimigo(e: Dictionary, dano: int) -> void:
	if not sala.inimigos.has(e):
		return
	e["hp"] -= dano
	if e["hp"] <= 0:
		_matar(e)


func _matar(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	ia._cancelar(e)
	ia.ao_morrer(e)
	if e.get("invasor", false):
		_invasor_morreu(e)
	rig.atordoado = false
	rig.guarda = false
	rig.definir_aura(Color(0, 0, 0, 0))
	var som_morte: String = {
		RigVoxel.Morte.DESMONTAR: "morte_desmontar", RigVoxel.Morte.EXPLODIR: "morte_estilhacar",
		RigVoxel.Morte.DESMORONAR: "morte_desmoronar", RigVoxel.Morte.DESINTEGRAR: "morte_desintegrar",
	}[rig.estilo_morte]
	Som.tocar(som_morte, rig.position, -1.0)
	ruido = maxf(ruido, 4.0)
	for fx in e.get("fx", {}).values():
		(fx as Node).queue_free()
	rig.tocar(E.MORRER)
	sala.def["mortos"].append(e["indice"])
	sala.inimigos.erase(e)
	if _auto:
		print("[bot] derrotou ", e["nome"])
	if sala.inimigos.is_empty() and sala.def.get("sussurro", "") != "":
		var sussurro: String = sala.def["sussurro"]
		var sala_agora := sala
		get_tree().create_timer(1.6).timeout.connect(func():
			if sala == sala_agora and not _morto:
				_mostrar_titulo("", "“%s”" % sussurro))
	rig.acao_terminou.connect(func(_estado): rig.queue_free())
	_tremor = 0.9
	var n_andar: int = sala.def.get("andar", 1)
	var base_almas := 2
	if CriaturasVoxel.INFO[e["nome"]]["grupo"] in ["Golens", "Entidades"] or e.get("hp_max", 0) >= 12:
		base_almas = 4
	if e.get("chefe", false):
		base_almas = 20
	if e.get("invasor", false):
		base_almas = 40
	if e.get("afixo", "") != "":
		base_almas *= 3
		_soltar_moedas_elite(rig.position, n_andar)
	var qtd_almas := maxi(1, roundi(base_almas * (1.0 + 0.25 * (n_andar - 1)) * (1.0 + _passiva("almas_pct"))))
	_soltar_almas(rig.position, qtd_almas)
	# Moedas (poucas: a economia é apertada).
	var andar_n: int = sala.def.get("andar", 1)
	var qtd := randi_range(1, 3) + andar_n - 1
	if CriaturasVoxel.INFO[e["nome"]]["grupo"] == "Golens":
		qtd += randi_range(4, 8)
	var lugar := rig.position
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(sala):
			sala.largar_moedas(qtd, lugar))
	# Saque: golens sempre deixam algo; os outros às vezes.
	var golem: bool = CriaturasVoxel.INFO[e["nome"]]["grupo"] == "Golens"
	if golem or randf() < 0.3:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var item := Itens.gerar(rng, sala.def.get("andar", 1), 1 if golem else 0)
		var onde := rig.position
		get_tree().create_timer(0.6).timeout.connect(func():
			if is_instance_valid(sala):
				sala.largar_item(item, onde, 0.3))


func _vida_max() -> int:
	return VIDA_MAX + int(bolsa.stat("vida"))


func _curar(qtd: int) -> void:
	if _morto or vida >= _vida_max():
		return
	vida = mini(_vida_max(), vida + qtd)
	_atualizar_vida()
	_explosao(jogador.position + Vector3(0, 0.9, 0), ["abismo"], 0.4)


## Queimando / congelado: dano ao longo do tempo, lentidão e aura colorida.
## Devolve o multiplicador de velocidade do inimigo.
func _estados(e: Dictionary, delta: float) -> float:
	var rig: RigVoxel = e["rig"]
	if not e.has("vel_base"):
		e["vel_base"] = rig.velocidade
		e["fx"] = {}
	var fator := 1.0
	var aura := Color(0, 0, 0, 0)
	var fx: Dictionary = e["fx"]
	if e.get("queima", 0.0) > 0.0:
		e["queima"] -= delta
		e["queima_acum"] = e.get("queima_acum", 0.0) + e["queima_dps"] * delta
		var c: Color = Bolsa.ELEMENTOS["fogo"]["cor"]
		aura = Color(c.r, c.g, c.b, 0.9 + 0.5 * sin(_tempo * 18.0))
		if not fx.has("fogo"):
			fx["fogo"] = _fx("fogo", "queima")
			fx["fogo"].position = Vector3(0, 0.7, 0)
			rig.add_child(fx["fogo"])
		if e["queima_acum"] >= 1.0:
			e["queima_acum"] -= 1.0
			if _combo_ativo("abismo", "fogo") and randf() < 0.35:
				_curar(1)
			_dano_inimigo(e, 1)
			if not sala.inimigos.has(e):
				return 0.0
	elif fx.has("fogo"):
		fx["fogo"].emitting = false
		var velho: Node = fx["fogo"]
		get_tree().create_timer(1.0).timeout.connect(velho.queue_free)
		fx.erase("fogo")
	if e.get("gelo", 0.0) > 0.0:
		e["gelo"] -= delta
		var n: int = e["gelo_nivel"]
		fator = 1.0 / (1.0 + 0.7 * n)
		# nível 3+: fica congelado no primeiro segundo
		if n >= 3 and e["gelo"] > 2.0 + 0.6 * n - 1.0:
			fator = 0.0
		var c: Color = Bolsa.ELEMENTOS["gelo"]["cor"]
		var forca := 1.6 if fator == 0.0 else 0.9
		aura = Color(c.r, c.g, c.b, forca) if aura.a == 0.0 else aura.lerp(Color(c.r, c.g, c.b, forca), 0.5)
		if not fx.has("gelo"):
			fx["gelo"] = _fx("gelo", "queima")
			fx["gelo"].position = Vector3(0, 0.8, 0)
			rig.add_child(fx["gelo"])
	elif fx.has("gelo"):
		fx["gelo"].emitting = false
		var velho: Node = fx["gelo"]
		get_tree().create_timer(1.0).timeout.connect(velho.queue_free)
		fx.erase("gelo")
	rig.velocidade = e["vel_base"] * maxf(0.05, fator)
	if aura.a == 0.0 and e.get("afixo", "") != "" and not e.get("perigo_vis", false):
		var ca: Color = ia.cor_afixo(e)
		aura = Color(ca.r, ca.g, ca.b, 0.55 + 0.25 * sin(_tempo * 4.0 + e.get("indice", 0)))
	if not e.get("perigo_vis", false):
		rig.definir_aura(aura)
	return fator


## O explorador se despedaça; o corpo fica na sala e outro desce pela corda.
func _morrer() -> void:
	_morto = true
	if _auto:
		print("[bot] morreu na sala ", sala.def["id"])
	# o Corrompido para de caçar... e volta depois, lembrando de você
	if andar.has("invasor") and andar["invasor"]["estado"] == "cacando":
		andar["invasor"]["estado"] = "nenhum"
		andar["invasor"]["visitadas"] = 0
	_recolher_bolsa()
	_carregando = false
	_bebendo = false
	_guardando = false
	agachado = false
	jogador.agachado = false
	jogador.carga = 0.0
	Engine.time_scale = 1.0
	Som.tocar("jogador_morte", null, 0.0, 1.0, 0.0)
	var deixados := bolsa.esvaziar()
	sala.def["corpos"].append({"pos": Vector3(jogador.position.x, 0, jogador.position.z), "itens": deixados, "moedas": moedas, "almas": almas})
	moedas = 0
	almas = 0
	_atualizar_moedas()
	_atualizar_bolsa()
	if _inv_aberto:
		_alternar_inventario()
	jogador.tocar(E.MORRER)
	_hud_morte.modulate.a = 0.0
	_hud_morte.visible = true
	var tw_m := _hud_morte.create_tween()
	tw_m.tween_property(_hud_morte, "modulate:a", 1.0, 1.2)
	_mostrar_titulo("", "Seu corpo, sua bolsa e suas almas ficam aqui. A árvore dele se apaga. Outro explorador desce pela corda...")
	await jogador.acao_terminou
	await get_tree().create_timer(1.6).timeout
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.7)
	await tw.finished
	_hud_morte.visible = false
	explorador_n += 1
	arma_ativa = true
	_nova_arvore()
	jogador.reviver()
	vida = _vida_max()
	frascos = frascos_max()
	postura = 0.0
	cambaleio = 0.0
	_morto = false
	_entrar_sala(andar["inicio"], "")
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)


# --- HUD ----------------------------------------------------------------------

func _item_com_poder(poder: String) -> Dictionary:
	for slot: String in bolsa.equipado:
		if bolsa.equipado[slot].get("poder", "") == poder:
			return bolsa.equipado[slot]
	for it in bolsa.itens:
		if it.get("poder", "") == poder:
			return it
	return {}


## Escolhe a interação mais perto (item, baú, corpo, selo) e mostra o aviso.
func _avisos() -> void:
	var texto := ""
	_interacao = Callable()
	var item_perto: Dictionary = {}
	if not _morto and not _transicao and not _inv_aberto and not _loja_aberta:
		var melhor := 1.4
		for corpo in sala.corpos_com_bolsa:
			var dist := _dist_chao(corpo["pos"])
			if dist < melhor:
				melhor = dist
				texto = "[E] revirar o corpo do explorador (%d itens)" % (corpo["def"]["itens"] as Array).size()
				_interacao = _revirar_corpo.bind(corpo)
		if sala.mercador_pos != Vector3.INF and _dist_chao(sala.mercador_pos) < 2.0:
			melhor = _dist_chao(sala.mercador_pos)
			texto = "[E] negociar com o mercador"
			_interacao = _abrir_loja
		if sala.fogueira_pos != Vector3.INF and _dist_chao(sala.fogueira_pos) < minf(melhor, 1.9):
			melhor = _dist_chao(sala.fogueira_pos)
			texto = "[E] descansar na fogueira  ·  enche os frascos, mas os mortos se levantam"
			_interacao = _descansar
		for bau in sala.baus:
			var dist := _dist_chao(bau["pos"])
			if dist < melhor:
				melhor = dist
				texto = "[E] abrir o baú"
				_interacao = _abrir_bau.bind(bau)
		for entrada in sala.itens_chao:
			var dist := _dist_chao(entrada["pos"])
			if dist < minf(melhor, 1.0):
				melhor = dist
				item_perto = entrada["item"]
				_interacao = _pegar.bind(entrada)
				if Bolsa.vai_dentro(item_perto):
					texto = "Bolsa cheia  ·  [Tab] largar algo" if bolsa.cheia() else "[E] guardar na bolsa"
				else:
					texto = "[E] equipar"
		if not _alvo_fatal().is_empty():
			texto = "[Clique] GOLPE FATAL"
		if sala.def["tipo"] == "escada" and _interacao.is_null():
			var lado := "n" if not sala.tem_porta("n") else "o"
			if jogador.position.distance_to(sala.pos_porta(lado)) < 2.6:
				if sala.inimigos.is_empty():
					texto = "[E] romper o selo e descer"
					_interacao = _descer
				else:
					texto = "O guardião ainda vigia o selo."
	_hud_aviso.text = texto
	if not _inv_aberto and not _loja_aberta:
		_mostrar_cartao(item_perto)


func _dist_chao(p: Vector3) -> float:
	return Vector2(jogador.position.x - p.x, jogador.position.z - p.z).length()


func _pegar(entrada: Dictionary) -> void:
	var item: Dictionary = entrada["item"]
	var mao := _arma()
	if Itens.categoria(item) == "arma" and (mao.is_empty() or (mao["material"] == "ferro_velho" and mao["raridade"] == 0)):
		sala.pegar_item(entrada)
		bolsa.equipado["bolso"] = item
		if not mao.is_empty():
			mao["largado"] = true
			sala.largar_item(mao, jogador.position, 0.9)
		arma_ativa = true
		Som.tocar("equipar", jogador.position, -3.0)
		_avisar_item("Na mão: %s" % item["nome"])
		_atualizar_bolsa()
		return
	if Bolsa.vai_dentro(item):
		if not bolsa.adicionar(item):
			_avisar_item("A bolsa está cheia")
			return
		sala.pegar_item(entrada)
		Som.tocar("item_pegar", jogador.position, -4.0)
		_avisar_item("%s guardado na bolsa" % item["nome"])
	else:
		sala.pegar_item(entrada)
		var troca := bolsa.equipar(item)
		var antigo: Dictionary = troca["antigo"]
		if not antigo.is_empty() and not (antigo["base"] == "saco_lona" and antigo["raridade"] == 0):
			antigo["largado"] = true
			sala.largar_item(antigo, jogador.position, 0.9)
		for sobra: Dictionary in troca["sobra"]:
			sobra["largado"] = true
			sala.largar_item(sobra, jogador.position, 1.0)
		Som.tocar("equipar", jogador.position, -3.0)
		_avisar_item("Equipado: %s" % item["nome"])
	if _auto:
		print("[bot] pegou %s (%s) -> %s" % [item["nome"], Itens.RARIDADES[item["raridade"]]["nome"], bolsa.descricao_golpe()])
	var cor_el := bolsa.elementos()
	_explosao(item["pos"] if item.has("pos") else jogador.position + Vector3(0, 0.5, 0), cor_el if not cor_el.is_empty() else ["fogo"], 0.4)
	_atualizar_bolsa()


func _abrir_bau(bau: Dictionary) -> void:
	var itens := sala.abrir_bau(bau)
	for it in itens:
		sala.largar_item(it, bau["pos"], 1.0)
	sala.largar_moedas(randi_range(4, 10) + 2 * sala.def.get("andar", 1), bau["pos"])
	_explosao(bau["pos"] + Vector3(0, 0.6, 0), ["fogo"], 0.7)
	Som.tocar("bau", bau["pos"], -2.0)
	_avisar_item("O baú range e se abre: %d itens" % itens.size())
	if _auto:
		print("[bot] abriu um baú: ", itens.map(func(i): return i["nome"]))


## Os itens do corpo se espalham no chão para você escolher.
func _revirar_corpo(corpo: Dictionary) -> void:
	var moedas_corpo: int = corpo["def"].get("moedas", 0)
	corpo["def"]["moedas"] = 0
	var almas_corpo: int = corpo["def"].get("almas", 0)
	corpo["def"]["almas"] = 0
	if almas_corpo > 0:
		_soltar_almas(corpo["pos"], almas_corpo)
	var itens := sala.esvaziar_corpo(corpo)
	for it: Dictionary in itens:
		it.erase("largado")
		sala.largar_item(it, corpo["pos"], 1.0)
	sala.largar_moedas(moedas_corpo, corpo["pos"])
	_avisar_item("Você revira a bolsa do explorador caído")
	Som.tocar("item_pegar", corpo["pos"], -4.0, 0.8)
	if _auto:
		print("[bot] revirou um corpo: %d itens" % itens.size())


func _avisar_item(texto: String) -> void:
	_hud_item.text = texto
	_hud_item.modulate.a = 1.0
	var tw := _hud_item.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_hud_item, "modulate:a", 0.0, 1.0)


## Mostra uma dica uma única vez por sessão.
func _dica(chave: String, texto: String) -> void:
	if _dicas_vistas.has(chave) or not _captura.is_empty() and _acao_teste == "":
		return
	_dicas_vistas[chave] = true
	_hud_dica.text = texto
	_hud_dica.modulate.a = 0.0
	var tw := _hud_dica.create_tween()
	tw.tween_property(_hud_dica, "modulate:a", 1.0, 0.4)
	tw.tween_interval(6.0)
	tw.tween_property(_hud_dica, "modulate:a", 0.0, 1.2)


## Cartão com nome, raridade, stats, comparação e história do item.
func _mostrar_cartao(item: Dictionary, titulo_extra := "") -> void:
	if item.is_empty():
		_cartao.visible = false
		return
	_cartao.visible = true
	_cartao_icone.texture = Icones.de(item)
	var cor := Itens.cor_raridade(item["raridade"])
	(_cartao.get_theme_stylebox("panel") as StyleBoxFlat).border_color = cor
	var t := ""
	if titulo_extra != "":
		t += "[color=#7d8696]%s[/color]\n" % titulo_extra
	t += "[font_size=24][color=#%s]%s[/color][/font_size]\n" % [cor.to_html(false), item["nome"]]
	t += "[color=#%s]%s[/color] [color=#7d8696]· %s[/color]\n" % [cor.to_html(false), Itens.RARIDADES[item["raridade"]]["nome"], Itens.nome_categoria(item)]
	for linha in Itens.linhas(item):
		t += "  %s\n" % linha
	if not Bolsa.vai_dentro(item):
		var atual: Dictionary = bolsa.equipado[Itens.categoria(item)]
		if atual != item:
			if atual.is_empty():
				t += "[color=#5fe35f]Slot vazio[/color]\n"
			else:
				var dif := Itens.poder(item) - Itens.poder(atual)
				t += "[color=#%s]%s que %s[/color]\n" % ["5fe35f" if dif > 0 else "ff6a5a", "Melhor" if dif > 0 else "Pior", atual["nome"]]
	if item.get("texto", "") != "":
		t += "[i][color=#9aa3b2]\"%s\"[/color][/i]\n" % item["texto"]
	t += "[color=#d4a94a]vale ~%d moedas[/color]" % item["preco"]
	_cartao_texto.text = t


## Cartão: canto de baixo à direita (item no chão) ou ao lado do painel aberto.
func _posicionar_cartao(com_painel: bool) -> void:
	if com_painel:
		_ancorar(_cartao, Control.PRESET_TOP_RIGHT, -520, 250, -24, 260)
		_cartao.grow_vertical = Control.GROW_DIRECTION_END
	else:
		_ancorar(_cartao, Control.PRESET_BOTTOM_RIGHT, -500, -70, -24, -60)
		_cartao.grow_vertical = Control.GROW_DIRECTION_BEGIN


# --- Loja do mercador -------------------------------------------------------------

const FALAS_MERCADOR := [
	"Ouro primeiro. Conversa depois.",
	"Tudo isso veio de gente que não voltou.",
	"Não pergunte de onde. Pergunte quanto.",
	"Lá embaixo ninguém aceita fiado.",
]


var _fala_loja := ""


func _abrir_loja() -> void:
	_loja_aberta = true
	_painel.visible = true
	_posicionar_cartao(true)
	_painel.selecionar(0, 0)
	Som.ui("abrir")
	_desenhar_loja(FALAS_MERCADOR[randi() % FALAS_MERCADOR.size()])


func _fechar_loja() -> void:
	_loja_aberta = false
	_painel.visible = false
	_posicionar_cartao(false)
	_mostrar_cartao({})
	Som.ui("fechar")


func _preco_venda(item: Dictionary) -> int:
	return maxi(1, int(item["preco"] * 0.35))


func _desenhar_loja(fala := "") -> void:
	if fala != "":
		_fala_loja = fala
	var loja := sala.loja()
	var precos_c: Array = []
	for it in loja:
		precos_c.append([int(it["preco"]), int(it["preco"]) <= moedas])
	var precos_v: Array = []
	for it in bolsa.itens:
		precos_v.append([_preco_venda(it), true])
	var sub := "[i][color=#9aa3b2]\"%s\"[/color][/i]\n[color=#ffd36b]◆ %d moedas[/color]" % [_fala_loja, moedas]
	_painel.montar("MERCADOR", sub, [
		{"titulo": "À VENDA  ·  clique (ou E) para comprar", "itens": loja, "precos": precos_c, "colunas": 5},
		{"titulo": "SUA BOLSA  ·  clique (ou E) para vender por 35%", "itens": bolsa.itens.duplicate(), "precos": precos_v, "colunas": 6, "vagas": bolsa.capacidade()},
	], "[color=#7d8696]Setas ou mouse escolhem · E/clique negocia · Esc sai[/color]")
	_mostrar_cartao(_painel.item_selecionado(), "comprar" if _painel.sel_secao == 0 else "vender")


func _negociar() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if _painel.sel_secao == 1:
		bolsa.remover(it)
		moedas += _preco_venda(it)
		Som.tocar("moeda", null, -4.0)
		_avisar_item("Vendido: +%d moedas" % _preco_venda(it))
	else:
		var preco: int = it["preco"]
		if preco > moedas:
			Som.ui("nao")
			_desenhar_loja("Volte quando tiver ouro de verdade.")
			return
		if Bolsa.vai_dentro(it):
			if not bolsa.adicionar(it):
				Som.ui("nao")
				_desenhar_loja("Sua bolsa está cheia. Venda algo antes.")
				return
		else:
			var troca := bolsa.equipar(it)
			var antigo: Dictionary = troca["antigo"]
			if not antigo.is_empty() and not (antigo["base"] == "saco_lona" and antigo["raridade"] == 0):
				antigo["largado"] = true
				sala.largar_item(antigo, jogador.position, 0.9)
			for sobra: Dictionary in troca["sobra"]:
				sala.largar_item(sobra, jogador.position, 1.0)
		moedas -= preco
		sala.loja().erase(it)
		Som.tocar("comprar", null, -3.0)
		_avisar_item("Comprado: %s" % it["nome"])
	_atualizar_moedas()
	_atualizar_bolsa()
	_desenhar_loja("Bom negócio. Para mim.")


# --- Inventário (Tab) -----------------------------------------------------------

const SLOTS := ["bolsa", "capacete", "amuleto", "bolso"]
const NOMES_SLOT := {"bolsa": "Bolsa", "capacete": "Cabeça", "amuleto": "Pescoço", "bolso": "Mão"}


func _alternar_inventario() -> void:
	_inv_aberto = not _inv_aberto and not _morto
	_painel.visible = _inv_aberto
	_posicionar_cartao(_inv_aberto)
	Som.ui("abrir" if _inv_aberto else "fechar")
	if _inv_aberto:
		_painel.selecionar(1 if not bolsa.itens.is_empty() else 0, 0)
		_desenhar_inventario()
	else:
		_mostrar_cartao({})


func _desenhar_inventario() -> void:
	if not _inv_aberto:
		return
	var equip: Array = []
	var rotulos: Array = []
	for slot: String in SLOTS:
		equip.append(bolsa.equipado[slot])
		rotulos.append(NOMES_SLOT[slot])
	var dentro := bolsa.itens.duplicate()
	var rodape := "[color=#e9dfc8]%s[/color]\n" % bolsa.descricao_golpe()
	rodape += "[color=#9aa3b2]vida %d · defesa %d · luz %d · crítico %d%% · alcance %.1f[/color]\n" % [
		_vida_max(), int(bolsa.stat("defesa")), int(bolsa.stat("luz")),
		roundi(bolsa.stat("critico") * 100.0), 2.0 + bolsa.stat("alcance")]
	rodape += "[color=#7d8696]Setas ou mouse escolhem · Q pôr/tirar da mão · X largar · Tab fecha[/color]"
	var titulo_dentro := "DENTRO DA BOLSA  %d/%d" % [bolsa.itens.size(), bolsa.capacidade()]
	if bolsa.itens.is_empty():
		titulo_dentro += "  ·  vazia: o golpe é só peso"
	_painel.montar("BOLSA E EQUIPAMENTO", "", [
		{"titulo": "EQUIPADO", "itens": equip, "rotulos": rotulos, "colunas": 4},
		{"titulo": titulo_dentro, "itens": dentro, "colunas": 6, "vagas": bolsa.capacidade()},
	], rodape)
	_mostrar_cartao(_painel.item_selecionado(), "selecionado")


## Q no inventário: arma da bolsa vai para o bolso (ou volta do bolso).
func _bolso_selecionado() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if bolsa.equipado["bolso"] == it:
		if not bolsa.tirar_do_bolso():
			_avisar_item("A bolsa está cheia")
	elif bolsa.itens.has(it) and Itens.categoria(it) == "arma":
		bolsa.por_no_bolso(it)
		arma_ativa = true
		_avisar_item("Na mão: %s" % it["nome"])
	else:
		_avisar_item("Só armas vão na mão")
		return
	_atualizar_bolsa()
	_desenhar_inventario()


func _largar_selecionado() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if bolsa.itens.has(it):
		bolsa.remover(it)
	elif bolsa.equipado["bolso"] == it:
		bolsa.equipado["bolso"] = {}
	else:
		var slot := Itens.categoria(it)
		if slot == "bolsa":
			if it["base"] == "saco_lona" and it["raridade"] == 0:
				_avisar_item("Sem bolsa não dá para lutar")
				return
			var troca := bolsa.equipar(Itens.saco_inicial())
			for sobra: Dictionary in troca["sobra"]:
				sala.largar_item(sobra, jogador.position, 1.0)
		else:
			bolsa.equipado[slot] = {}
	it["largado"] = true
	sala.largar_item(it, jogador.position, 0.9)
	Som.tocar("item_pegar", jogador.position, -6.0, 0.7)
	_atualizar_bolsa()
	_desenhar_inventario()


# --- Bolsa: brilho, partículas e explosões ------------------------------------

## Atualiza a aura da bolsa, a luz, as partículas e o HUD conforme os itens.
func _atualizar_bolsa() -> void:
	var cor := bolsa.cor_aura()
	jogador.definir_aura(Color(cor.r, cor.g, cor.b, cor.a * 0.4), ["bolsa"])
	_luz_bolsa.light_color = Color(cor.r, cor.g, cor.b)
	_luz_bolsa.light_energy = cor.a * 1.8
	var no := jogador.no_parte("bolsa")
	for el: String in Bolsa.ELEMENTOS:
		var n := bolsa.nivel(el)
		if n > 0 and not _fx_bolsa.has(el):
			_fx_bolsa[el] = _fx(el, "aura")
			_fx_bolsa[el].position = CENTRO_BOLSA
			no.add_child(_fx_bolsa[el])
		elif n == 0 and _fx_bolsa.has(el):
			_fx_bolsa[el].queue_free()
			_fx_bolsa.erase(el)
		if n > 0:
			(_fx_bolsa[el] as CPUParticles3D).amount = 10 + 8 * n
	_atualizar_equipamento()
	# HUD
	for i in _hud_slots.get_child_count():
		var slot := _hud_slots.get_child(i) as PanelContainer
		var icone := slot.get_child(0) as TextureRect
		slot.visible = i < bolsa.capacidade()
		var estilo := slot.get_theme_stylebox("panel") as StyleBoxFlat
		if i < bolsa.itens.size():
			var it: Dictionary = bolsa.itens[i]
			var c := Itens.cor_raridade(it["raridade"])
			icone.texture = Icones.de(it)
			estilo.border_color = c
			estilo.bg_color = Color(c.r * 0.18, c.g * 0.18, c.b * 0.18, 0.85)
		else:
			icone.texture = null
			estilo.border_color = Color(1, 1, 1, 0.15)
			estilo.bg_color = Color(0, 0, 0, 0.45)
	var arma: Dictionary = bolsa.equipado["bolso"]
	if _usando_arma():
		_hud_golpe.text = "%s%s" % [arma["nome"], "  ·  [Q] lutar com a bolsa" if jogador.bolsa_na_mao else "  ·  a bolsa está no chão"]
		_hud_arma_icone.texture = Icones.de(arma)
	elif jogador.bolsa_na_mao:
		_hud_golpe.text = "BOLSA  ·  " + bolsa.descricao_golpe() + (("  ·  [Q] " + arma["nome"]) if not arma.is_empty() else "")
		_hud_arma_icone.texture = Icones.de(bolsa.equipado["bolsa"])
	else:
		_hud_golpe.text = "NO SOCO  ·  pegue a bolsa de volta"
		_hud_arma_icone.texture = null
	vida = mini(vida, _vida_max())
	_atualizar_vida()
	_minimapa.revelar = bolsa.tem_poder("revela_mapa")
	if andar:
		_minimapa.atualizar(andar, sala.def["id"] if sala else 0)


## Mostra o equipamento no explorador: armas saindo da bolsa, capacete,
## amuleto no peito, bolsa maior e tingida, lanterna do capacete.
func _atualizar_equipamento() -> void:
	for no in _visuais_equip:
		no.queue_free()
	_visuais_equip.clear()
	var no_bolsa := jogador.no_parte("bolsa")
	var armas: Array[Dictionary] = []
	for it in bolsa.itens:
		if Itens.categoria(it) == "arma":
			armas.append(it)
	for i in mini(armas.size(), 6):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(armas[i])
		var leque := (i - (mini(armas.size(), 6) - 1) * 0.5) * 0.45
		mi.position = CENTRO_BOLSA + Vector3(leque * 0.35, -0.05, -0.05)
		mi.rotation = Vector3(-0.55, 0, -leque)
		mi.scale = Vector3.ONE * 0.85
		no_bolsa.add_child(mi)
		_visuais_equip.append(mi)
	var b: Dictionary = bolsa.equipado["bolsa"]
	jogador.escala_partes["bolsa"] = 0.8 + 0.05 * bolsa.capacidade()
	var tinta := Color(0, 0, 0, 0)
	if b["material"] != "lona" and Itens.TECIDOS.has(b["material"]):
		var c: Color = Itens.TECIDOS[b["material"]]["cor"]
		tinta = Color(c.r, c.g, c.b, 0.75)
	jogador.definir_tinta(tinta, ["bolsa"])
	var cap: Dictionary = bolsa.equipado["capacete"]
	if not cap.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(cap)
		mi.scale = Vector3.ONE * 0.78
		mi.position = Vector3(0, -0.06, 0.48) if cap["base"] == "mascara_visor" else Vector3(0, 0.3, 0.0)
		jogador.no_parte("cabeca").add_child(mi)
		_visuais_equip.append(mi)
		if cap["base"] == "capacete_minerador" or bolsa.stat("luz") >= 3.0:
			var farol := SpotLight3D.new()
			farol.light_color = Color("#fff1c8")
			farol.light_energy = 2.0 + bolsa.stat("luz") * 0.8
			farol.spot_range = 6.0 + bolsa.stat("luz")
			farol.spot_angle = 32.0
			farol.shadow_enabled = true
			farol.position = Vector3(0, 0.6, 0.7)
			farol.rotation_degrees = Vector3(-25, 180, 0)
			jogador.no_parte("cabeca").add_child(farol)
			_visuais_equip.append(farol)
	var bolso: Dictionary = bolsa.equipado["bolso"]
	jogador.arma = ""
	if _usando_arma():
		jogador.arma = "arco" if bolso["base"] == "arco" else "corpo"
	if not bolso.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(bolso)
		if bolso["base"] == "arco" and _usando_arma():
			mi.position = Vector3(0.05, -0.62, 0.05)
			mi.rotation = Vector3(0, PI * 0.5, PI)
			mi.scale = Vector3.ONE * 0.6
			mi.position.y += 0.4
			jogador.no_parte("braco_e").add_child(mi)
		elif not _usando_arma():
			# pendurada na cintura
			mi.position = Vector3(0.42, -0.05, 0.05)
			mi.rotation = Vector3(0.2, 0, PI * 0.85)
			mi.scale = Vector3.ONE * 0.75
			jogador.no_parte("tronco").add_child(mi)
		else:
			# na mão direita, apontando para a frente
			mi.position = Vector3(-0.05, -0.62, 0.05)
			mi.rotation = Vector3(PI * 0.5, 0, 0)
			jogador.no_parte("braco_d").add_child(mi)
		_visuais_equip.append(mi)
	var amu: Dictionary = bolsa.equipado["amuleto"]
	if not amu.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(amu)
		mi.scale = Vector3.ONE * 0.3
		mi.position = Vector3(0, 0.05, 0.24)
		jogador.no_parte("tronco").add_child(mi)
		_visuais_equip.append(mi)
	# a lanterna do explorador cresce com a luz
	var lanterna := jogador.get_node_or_null("Lanterna") as OmniLight3D
	if lanterna:
		lanterna.omni_range = 3.5 + bolsa.stat("luz") * 0.8
		lanterna.light_energy = 1.0 + bolsa.stat("luz") * 0.25


## A bolsa pulsa; logo após um golpe dá um clarão.
func _animar_bolsa(delta: float) -> void:
	_brilho_golpe = move_toward(_brilho_golpe, 0.0, delta * 3.0)
	var cor := bolsa.cor_aura()
	if cor.a == 0.0:
		return
	var pulso := 1.0 + 0.2 * sin(_tempo * 5.0) + 2.5 * _brilho_golpe
	jogador.definir_aura(Color(cor.r, cor.g, cor.b, cor.a * 0.4 * pulso), ["bolsa"])
	_luz_bolsa.light_energy = cor.a * 1.8 * pulso


## Partículas de cubinhos por elemento. modo: "aura" (bolsa), "queima"
## (inimigo afetado) ou "explosao" (golpe; some sozinha).
func _fx(elemento: String, modo: String, forca := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * (0.08 if modo == "explosao" else 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cubo.material = mat
	p.mesh = cubo
	var grad := Gradient.new()
	var subir := 0.0
	match elemento:
		"fogo":
			grad.colors = PackedColorArray([Color(4.0, 2.4, 0.8), Color(3.0, 0.8, 0.15), Color(0.4, 0.05, 0.0, 0.0)])
			subir = 2.5
		"gelo":
			grad.colors = PackedColorArray([Color(3.0, 3.6, 4.0), Color(0.8, 2.4, 3.2), Color(0.5, 1.2, 2.0, 0.0)])
			subir = -1.2
		"meteoro":
			grad.colors = PackedColorArray([Color(4.0, 1.8, 0.6), Color(2.6, 0.3, 0.15), Color(0.12, 0.1, 0.1, 0.0)])
			subir = -4.0
		"poeira":
			grad.colors = PackedColorArray([Color(1.6, 1.7, 1.9), Color(0.8, 0.9, 1.0, 0.7), Color(0.5, 0.55, 0.6, 0.0)])
			subir = -1.0
		_:
			grad.colors = PackedColorArray([Color(3.0, 1.6, 4.0), Color(1.2, 0.3, 2.4), Color(0.3, 0.0, 0.6, 0.0)])
			subir = 0.8
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = grad
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.spread = 180.0
	match modo:
		"aura":
			p.amount = 18
			p.lifetime = 0.9
			p.local_coords = false
			p.emission_sphere_radius = 0.38
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.4
			p.gravity = Vector3(0, subir * 0.5, 0)
		"queima":
			p.amount = 26
			p.lifetime = 0.8
			p.local_coords = false
			p.emission_sphere_radius = 0.45
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.6
			p.gravity = Vector3(0, subir * 0.8, 0)
		_:
			p.one_shot = true
			p.explosiveness = 0.95
			p.amount = int(36 * forca) + 8
			p.lifetime = 0.9
			p.emission_sphere_radius = 0.2
			p.direction = Vector3.UP
			p.initial_velocity_min = 2.0 * forca
			p.initial_velocity_max = 5.5 * forca
			p.damping_min = 2.0
			p.damping_max = 4.0
			p.gravity = Vector3(0, minf(subir, 0.0) * 1.5 - 3.0 if elemento != "fogo" else 1.5, 0)
			if elemento == "poeira":
				p.direction = Vector3.UP
				p.spread = 80.0
				p.initial_velocity_min = 0.8 * forca
				p.initial_velocity_max = 2.4 * forca
				p.gravity = Vector3(0, -1.5, 0)
			p.emitting = true
			p.finished.connect(p.queue_free)
	return p


## Nuvem de neve/poeira (pulo, deslize, golpe sem elemento).
func _poeira(ponto: Vector3, forca: float) -> void:
	var fx := _fx("poeira", "explosao", forca)
	fx.position = Vector3(ponto.x, 0.15, ponto.z)
	sala.add_child(fx)


## Explosão de golpe: cubinhos de cada elemento + clarão. Sem elementos, só poeira.
func _explosao(ponto: Vector3, elementos: Array, forca: float) -> void:
	if elementos.is_empty():
		return
	var cor := Color(0, 0, 0)
	for el: String in elementos:
		var fx := _fx(el, "explosao", forca * (0.8 + 0.2 * bolsa.nivel(el)))
		fx.position = ponto
		sala.add_child(fx)
		cor += Bolsa.ELEMENTOS[el]["cor"]
	cor /= float(elementos.size())
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 7.0 * forca
	luz.omni_range = 4.5
	luz.position = ponto + Vector3(0, 0.4, 0)
	sala.add_child(luz)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.4)
	tw.tween_callback(luz.queue_free)


func _mostrar_titulo(titulo: String, descricao: String) -> void:
	_hud_titulo.text = titulo
	_hud_desc.text = descricao
	for l: Label in [_hud_titulo, _hud_desc]:
		l.modulate.a = 0.0
		var tw := l.create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.6)
		tw.tween_interval(4.0)
		tw.tween_property(l, "modulate:a", 0.0, 1.5)


## A vida é desenhada pelo HudCombate; aqui só garante o limite.
func _atualizar_vida() -> void:
	vida = mini(vida, _vida_max())


func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_hud = HudCombate.new(self)
	camada.add_child(_hud)
	_hud_andar = _rotulo(camada, Vector2(40, 28), 18, Color("#e9dfc8"))
	_hud_moedas = _rotulo(camada, Vector2(40, 56), 20, Color("#ffd36b"))
	_atualizar_moedas()
	_hud_almas = _rotulo(camada, Vector2(40, 84), 20, Color("#c99bff"))
	_atualizar_almas()

	# bolsa: rótulo do golpe + espaços com o ícone de cada item
	var moldura := PanelContainer.new()
	var est_m := StyleBoxFlat.new()
	est_m.bg_color = Color(0, 0, 0, 0.5)
	est_m.border_color = Color("#f07a22")
	est_m.set_border_width_all(2)
	est_m.set_corner_radius_all(6)
	est_m.set_content_margin_all(3)
	moldura.add_theme_stylebox_override("panel", est_m)
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(moldura)
	_ancorar(moldura, Control.PRESET_BOTTOM_LEFT, 40, -306, 104, -242)
	_hud_arma_icone = TextureRect.new()
	_hud_arma_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hud_arma_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hud_arma_icone.custom_minimum_size = Vector2(56, 56)
	moldura.add_child(_hud_arma_icone)
	_hud_golpe = _rotulo(camada, Vector2.ZERO, 17, Color("#e9dfc8"))
	_ancorar(_hud_golpe, Control.PRESET_BOTTOM_LEFT, 116, -290, 1000, -264)
	_hud_slots = HBoxContainer.new()
	_hud_slots.add_theme_constant_override("separation", 6)
	camada.add_child(_hud_slots)
	_ancorar(_hud_slots, Control.PRESET_BOTTOM_LEFT, 40, -208, 700, -164)
	for i in Bolsa.MAX_ESPACOS:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(44, 44)
		var est := StyleBoxFlat.new()
		est.bg_color = Color(0, 0, 0, 0.45)
		est.border_color = Color(1, 1, 1, 0.15)
		est.set_border_width_all(2)
		est.set_corner_radius_all(4)
		est.set_content_margin_all(2)
		slot.add_theme_stylebox_override("panel", est)
		var icone := TextureRect.new()
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(icone)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud_slots.add_child(slot)

	_hud_item = _rotulo(camada, Vector2.ZERO, 24, Color("#ffd36b"))
	_ancorar(_hud_item, Control.PRESET_CENTER_TOP, -500, 190, 500, 224)
	_hud_item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_hud_dica = _rotulo(camada, Vector2.ZERO, 19, Color("#9fe8ff"))
	_ancorar(_hud_dica, Control.PRESET_CENTER_TOP, -560, 236, 560, 300)
	_hud_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_dica.modulate.a = 0.0

	_cartao = PanelContainer.new()
	var est_c := StyleBoxFlat.new()
	est_c.bg_color = Color(0.025, 0.03, 0.045, 0.94)
	est_c.border_color = Color(1, 1, 1, 0.2)
	est_c.set_border_width_all(2)
	est_c.set_corner_radius_all(6)
	est_c.set_content_margin_all(16)
	est_c.shadow_color = Color(0, 0, 0, 0.5)
	est_c.shadow_size = 12
	_cartao.add_theme_stylebox_override("panel", est_c)
	_cartao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	_cartao.add_child(linha)
	_cartao_icone = TextureRect.new()
	_cartao_icone.custom_minimum_size = Vector2(132, 132)
	_cartao_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cartao_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cartao_icone.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	linha.add_child(_cartao_icone)
	_cartao_texto = RichTextLabel.new()
	_cartao_texto.bbcode_enabled = true
	_cartao_texto.fit_content = true
	_cartao_texto.scroll_active = false
	_cartao_texto.custom_minimum_size = Vector2(300, 0)
	_cartao_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cartao_texto.add_theme_font_size_override("normal_font_size", 17)
	_cartao_texto.add_theme_font_size_override("italics_font_size", 16)
	_cartao_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(_cartao_texto)
	camada.add_child(_cartao)
	_posicionar_cartao(false)
	_cartao.visible = false

	_painel = PainelItens.new()
	camada.add_child(_painel)
	_ancorar(_painel, Control.PRESET_TOP_LEFT, 40, 100, 680, 110)
	_painel.visible = false
	_painel.destacado.connect(func(_sec: int, _i: int):
		var rot := "selecionado"
		if _loja_aberta:
			rot = "comprar" if _painel.sel_secao == 0 else "vender"
		_mostrar_cartao(_painel.item_selecionado(), rot))
	_painel.escolhido.connect(func(_sec: int, _i: int):
		if _loja_aberta:
			_negociar()
		else:
			Som.ui("mover")
			_mostrar_cartao(_painel.item_selecionado(), "selecionado"))

	_hud_titulo = _rotulo(camada, Vector2.ZERO, 40, Color("#f1e6cc"))
	_ancorar(_hud_titulo, Control.PRESET_TOP_WIDE, 0, 76, 0, 126)
	_hud_desc = _rotulo(camada, Vector2.ZERO, 19, Color("#b9c0cc"))
	_ancorar(_hud_desc, Control.PRESET_TOP_WIDE, 0, 128, 0, 158)
	_hud_aviso = _rotulo(camada, Vector2.ZERO, 22, Color("#ffd9a0"))
	_ancorar(_hud_aviso, Control.PRESET_BOTTOM_WIDE, 0, -128, 0, -96)
	for l: Label in [_hud_titulo, _hud_desc, _hud_aviso]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var ajuda := _rotulo(camada, Vector2.ZERO, 14, Color("#8a93a3"))
	_hud_ajuda = ajuda
	_ancorar(ajuda, Control.PRESET_BOTTOM_LEFT, 40, -32, 1500, -12)
	ajuda.text = "WASD andar · Clique golpe (segurar = forte) · Direito guarda/aparar · Shift rolar · Q arma/bolsa · C agachar · R frasco · F arremessar bolsa · E interagir · Tab bolsa · K árvore · F1 ajuda · Esc pausa"

	_hud_narrador = _rotulo(camada, Vector2.ZERO, 14, Color("#8f7fd8"))
	_ancorar(_hud_narrador, Control.PRESET_BOTTOM_RIGHT, -420, -32, -24, -12)
	_hud_narrador.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_minimapa = Minimapa.new()
	camada.add_child(_minimapa)
	_ancorar(_minimapa, Control.PRESET_TOP_RIGHT, -252, 24, -24, 224)

	_hud_morte = _rotulo(camada, Vector2.ZERO, 96, Color("#b3261e"))
	_ancorar(_hud_morte, Control.PRESET_CENTER, -700, -120, 700, 0)
	_hud_morte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_morte.text = "VOCÊ MORREU"
	_hud_morte.add_theme_constant_override("outline_size", 14)
	_hud_morte.visible = false

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(_fade)


func _ancorar(c: Control, preset: int, esq: float, topo: float, dir: float, baixo: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = esq
	c.offset_top = topo
	c.offset_right = dir
	c.offset_bottom = baixo


func _rotulo(pai: Node, pos: Vector2, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	pai.add_child(l)
	return l


func _criar_ambiente() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#05070a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5a6f8f")
	env.ambient_light_energy = 0.45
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
	env.volumetric_fog_density = 0.025
	env.volumetric_fog_albedo = Color("#8899b0")
	env.volumetric_fog_anisotropy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var lua := DirectionalLight3D.new()
	lua.rotation_degrees = Vector3(-60, 30, 0)
	lua.light_color = Color("#7f9fd8")
	lua.light_energy = 0.15
	lua.shadow_enabled = true
	add_child(lua)
	var neve := CPUParticles3D.new()
	neve.amount = 250
	neve.lifetime = 10.0
	neve.preprocess = 10.0
	neve.position = Vector3(0, 6, 0)
	neve.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	neve.emission_box_extents = Vector3(8, 0.5, 7)
	neve.direction = Vector3.DOWN
	neve.initial_velocity_min = 0.1
	neve.initial_velocity_max = 0.3
	neve.gravity = Vector3(0.05, -0.35, 0)
	var floco := BoxMesh.new()
	floco.size = Vector3.ONE * 0.025
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#dbe8ff")
	mat.emission_enabled = true
	mat.emission = Color("#dbe8ff")
	mat.emission_energy_multiplier = 0.6
	floco.material = mat
	neve.mesh = floco
	add_child(neve)


# --- Entrada ------------------------------------------------------------------

func _unhandled_input(evento: InputEvent) -> void:
	if "--write-movie" in OS.get_cmdline_args():
		return
	if evento is InputEventMouseButton:
		var mb := evento as InputEventMouseButton
		if _inv_aberto or _morto or _loja_aberta:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_clique_t = 0.0
			else:
				_soltar_clique()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_guarda_apertar()
			else:
				_guarda_soltar()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_trocar_arma()
		return
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	var tecla := (evento as InputEventKey).keycode
	if _loja_aberta:
		match tecla:
			KEY_W, KEY_UP: _painel.mover(0, -1)
			KEY_S, KEY_DOWN: _painel.mover(0, 1)
			KEY_A, KEY_LEFT: _painel.mover(-1, 0)
			KEY_D, KEY_RIGHT: _painel.mover(1, 0)
			KEY_E, KEY_ENTER, KEY_KP_ENTER: _negociar()
			KEY_ESCAPE, KEY_TAB: _fechar_loja()
		return
	if _inv_aberto:
		match tecla:
			KEY_W, KEY_UP: _painel.mover(0, -1)
			KEY_S, KEY_DOWN: _painel.mover(0, 1)
			KEY_A, KEY_LEFT: _painel.mover(-1, 0)
			KEY_D, KEY_RIGHT: _painel.mover(1, 0)
			KEY_X: _largar_selecionado()
			KEY_Q: _bolso_selecionado()
			KEY_TAB, KEY_ESCAPE, KEY_I: _alternar_inventario()
		return
	match tecla:
		KEY_ESCAPE:
			_pausa.abrir()
		KEY_TAB, KEY_I:
			_alternar_inventario()
		KEY_SPACE:
			_pular()
		KEY_SHIFT:
			_esquivar()
		KEY_C, KEY_CTRL:
			_alternar_agachar()
		KEY_R:
			_beber()
		KEY_Q:
			_trocar_arma()
		KEY_K, KEY_P:
			_arvore_ui.abrir()
		KEY_F1:
			_ajuda_t = 25.0
		KEY_F:
			_arremessar()
		KEY_E:
			if _interacao.is_valid() and not _transicao and not _morto:
				_interacao.call()
		KEY_N:
			_nova_seed()
		KEY_F2:
			get_tree().change_scene_to_file("res://scenes/vitrine/bestiario.tscn")
		KEY_F3:
			get_tree().change_scene_to_file("res://scenes/vitrine/vitrine.tscn")


## Nova expedição: seed nova, andar 1, bolsa vazia.
func _nova_seed() -> void:
	if _transicao or _morto:
		return
	_seed = randi() % 1000000
	_numero = 1
	bolsa.esvaziar()
	moedas = 0
	almas = 0
	explorador_n += 1
	arma_ativa = true
	_nova_arvore()
	_atualizar_moedas()
	_atualizar_bolsa()
	vida = _vida_max()
	frascos = frascos_max()
	postura = 0.0
	_atualizar_vida()
	_novo_andar()


func _ler_argumentos() -> void:
	for arg in OS.get_cmdline_user_args():
		var partes := arg.trim_prefix("--").split("=", true, 1)
		if partes.size() < 2:
			continue
		match partes[0]:
			"captura": _captura = partes[1]
			"tempo": _tempo_captura = partes[1].to_float()
			"seed": _seed = partes[1].to_int()
			"sala": _sala_inicial = partes[1].to_int()
			"auto": _auto = partes[1] == "1"
			"kit": _kit = partes[1].to_int()
			"retrato": _retrato = partes[1]
			"acao": _acao_teste = partes[1]
