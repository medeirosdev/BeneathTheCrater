extends Node3D
## Exploração: um andar gerado por seed, renderizado uma sala por vez.
##
## WASD anda · clique esquerdo: combo de bolsa (segurar = golpe forte)
## clique direito: arremessa a bolsa · Espaço pula (clique no ar = mergulho)
## Shift desliza · E interage · Tab bolsa · Esc pausa
## A bolsa é a arma: itens guardados nela dão elemento ao golpe (ver Bolsa).
## F2 bestiário · F3 vitrine
## Captura: ... exploracao.tscn -- --captura=x.png [--seed=N] [--sala=ID] [--tempo=2.5]

const VELOCIDADE := 3.2
const VIDA_MAX := 10
const YAW_CAMERA := deg_to_rad(45.0)
const PITCH_CAMERA := deg_to_rad(-42.0)
const E := RigVoxel.Estado
const MAGOS := ["mago_gelo", "acolito_meteoro", "goblin_xama", "olho_abismo"]
## Centro da bolsa em relação ao pivô dela (alça no ombro).
const CENTRO_BOLSA := Vector3(0, -0.3, -0.45)
## Golpes do combo de bolsa (clique esquerdo).
const COMBO := [
	{"estado": RigVoxel.Estado.GOLPE_LADO, "impacto": 0.17, "recarga": 0.34, "area": false, "alcance": 2.2, "mult": 1.0},
	{"estado": RigVoxel.Estado.GOLPE_REVES, "impacto": 0.17, "recarga": 0.34, "area": false, "alcance": 2.2, "mult": 1.0},
	{"estado": RigVoxel.Estado.GIRO, "impacto": 0.27, "recarga": 0.55, "area": true, "alcance": 2.4, "mult": 1.4},
]
const TEMPO_SEGURAR := 0.2
const GRAVIDADE := 18.0

var andar: Dictionary
var sala: Sala
var jogador: RigVoxel
var vida := VIDA_MAX
var moedas := 0
var bolsa := Bolsa.new()

var _seed := 0
var _numero := 1
var _camera: Camera3D
var _dist_camera := 12.0
var _tremor := 0.0
var _transicao := false
var _morto := false
var _recarga_ataque := 0.0
var _tempo_na_sala := 0.0

var _hud_andar: Label
var _hud_titulo: Label
var _hud_desc: Label
var _hud_aviso: Label
var _vida: HBoxContainer
var _minimapa: Minimapa
var _fade: ColorRect
var _hud_slots: HBoxContainer
var _hud_golpe: Label
var _hud_moedas: Label
var _loja: PanelContainer
var _loja_texto: RichTextLabel
var _loja_aberta := false
var _loja_vender := false
var _loja_sel := 0
var _hud_item: Label
var _interacao := Callable()
var _luz_bolsa: OmniLight3D
var _fx_bolsa: Dictionary = {}
var _brilho_golpe := 0.0
var _cartao: PanelContainer
var _cartao_texto: RichTextLabel
var _inventario: PanelContainer
var _inventario_texto: RichTextLabel
var _inv_aberto := false
var _inv_sel := 0
## Nós visuais do equipamento no explorador (armas saindo da bolsa etc.).
var _visuais_equip: Array[Node3D] = []
var _pausa: MenuPausa
var narrador: Narrador
var _hud_narrador: Label
# combate de bolsa
var _combo := 0
var _fim_ultimo_golpe := -10.0
var _clique_t := -1.0
var _carregando := false
var _lento := 0.0
var _altura := 0.0
var _vel_y := 0.0
var _mergulho := 0  # 0 nada, 1 parado no ar, 2 descendo
var _t_mergulho := 0.0
var _dash_t := 0.0
var _dash_dir := Vector3.ZERO
var _recarga_dash := 0.0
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
## Teste: dispara um golpe logo no começo (--acao=giro, carga, mergulho...).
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
	_criar_ambiente()
	_criar_hud()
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
	_atualizar_bolsa()
	_camera = Camera3D.new()
	_camera.fov = 35.0
	_camera.far = 120.0
	add_child(_camera)
	_novo_andar()


# --- Andar e salas ------------------------------------------------------------

func _novo_andar() -> void:
	andar = GeradorAndar.gerar(_seed, _numero)
	_atualizar_hud_andar()
	narrador.narrar_andar(andar)
	if not _captura.is_empty():
		for s in andar["salas"]:
			print("sala %d: %s %dx%d portas=%s inimigos=%s" % [s["id"], s["tipo"], s["largura"], s["profundidade"], s["portas"], s["inimigos"]])
	var inicio: int = _sala_inicial if _sala_inicial >= 0 else andar["inicio"]
	_entrar_sala(inicio, "")


func _entrar_sala(id: int, porta: String) -> void:
	if _loja_aberta:
		_fechar_loja()
	_recolher_bolsa()
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	_altura = 0.0
	_vel_y = 0.0
	_mergulho = 0
	jogador.no_ar = false
	if sala != null:
		remove_child(sala)
		sala.queue_free()
	var def: Dictionary = andar["salas"][id]
	def["visitada"] = true
	sala = Sala.new()
	add_child(sala)
	sala.montar(def)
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


func _atualizar_hud_andar() -> void:
	var nome: String = andar.get("nome", "")
	_hud_andar.text = ("ANDAR %d  ·  %s  ·  seed %d" % [_numero, nome, _seed]) if nome != "" else ("ANDAR %d   ·   seed %d" % [_numero, _seed])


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
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.22)
	tw.tween_callback(func(): _entrar_sala(destino, GeradorAndar.OPOSTA[dir]))
	tw.tween_property(_fade, "color:a", 0.0, 0.3)
	tw.tween_callback(func(): _transicao = false)


func _descer() -> void:
	_transicao = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		_numero += 1
		_novo_andar())
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _transicao = false)


# --- Laço ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_tempo += delta
	_tempo_na_sala += delta
	_recarga_ataque -= delta
	_lento -= delta
	_recarga_dash -= delta
	_invulneravel -= delta
	if not _transicao and not _morto and not _inv_aberto and not _loja_aberta:
		_segurar_clique(delta)
		_mover_jogador(delta)
		_fisica_pulo(delta)
		_pegar_bolsa_do_chao()
		_pegar_moedas()
	_inimigos(delta)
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
			"deslize": _deslizar()
			"soco":
				jogador.bolsa_na_mao = false
				_atacar()
			"loja":
				moedas = 200
				_atualizar_moedas()
				_abrir_loja()
	if not _captura.is_empty() and _tempo >= _tempo_captura:
		get_viewport().get_texture().get_image().save_png(_captura)
		print("Captura salva em ", _captura)
		get_tree().quit()


func _mover_jogador(delta: float) -> void:
	var entrada := _entrada_bot() if _auto else Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	var dir := Vector3(entrada.x, 0, entrada.y).rotated(Vector3.UP, YAW_CAMERA).normalized()
	if _dash_t > 0.0:
		_dash_t -= delta
		_andar(_dash_dir * 13.0 * delta)
		_checar_portas()
		return
	if entrada.length() < 0.1:
		if not _carregando and _lento <= 0.0:
			jogador.tocar(E.PARADO)
		if (_carregando or _lento > 0.0) and not _auto:
			_virar_para_mouse(delta * 3.0)
		return
	var vel := VELOCIDADE * (1.0 + bolsa.stat("velocidade"))
	if _carregando:
		vel *= 0.4
	elif _lento > 0.0:
		vel *= 0.45
	_andar(dir * vel * delta)
	if (_carregando or _lento > 0.0) and not _auto:
		_virar_para_mouse(delta)
	else:
		jogador.rotation.y = lerp_angle(jogador.rotation.y, atan2(dir.x, dir.z), minf(1.0, 12.0 * delta))
	jogador.tocar(E.ANDAR)
	_checar_portas()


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


func _virar_para_mouse(delta := 1.0) -> void:
	var para := _ponto_mouse() - jogador.position
	para.y = 0.0
	if para.length() > 0.2:
		jogador.rotation.y = lerp_angle(jogador.rotation.y, atan2(para.x, para.z), minf(1.0, 25.0 * delta))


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
	if _recarga_ataque > 0.0 or _carregando or _altura > 0.0:
		return
	_bot_n += 1
	if not jogador.bolsa_na_mao:
		_atacar()
	elif _bot_n % 9 == 4:
		print("[bot] pulo + mergulho")
		_pular()
		get_tree().create_timer(0.25).timeout.connect(_atacar)
	elif _bot_n % 9 == 7:
		print("[bot] golpe carregado")
		_carregando = true
		jogador.carga = 0.5
		get_tree().create_timer(0.6).timeout.connect(func(): _soltar_forte(1.0))
	elif _bot_n % 6 == 5 and sala.inimigos.size() >= 2:
		_arremessar()
	else:
		_atacar()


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
	_dist_camera = 8.0 + maxf(sala.w, sala.d) * 1.6
	var alvo := Vector3.ZERO.lerp(jogador.position, 0.45) + Vector3(0, 0.4, 0)
	var desejada := alvo + off
	_camera.position = _camera.position.lerp(desejada, minf(1.0, delta * 5.0))
	_tremor = maxf(0.0, _tremor - delta * 2.5)
	if _tremor > 0.0:
		_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _tremor * 0.15
	_camera.look_at(_camera.position - off)


# --- Combate ------------------------------------------------------------------

## Clique rápido: próximo golpe do combo (lado, revés, giro). No ar vira
## mergulho; sem a bolsa, soco ou a arma do bolso.
func _atacar() -> void:
	if _recarga_ataque > 0.0 or _morto or _transicao or _inv_aberto:
		return
	if not _auto:
		_virar_para_mouse()
	if _altura > 0.05:
		_mergulhar()
		return
	if not jogador.bolsa_na_mao:
		_golpe_sem_bolsa()
		return
	if _tempo - _fim_ultimo_golpe > 0.8:
		_combo = 0
	var g: Dictionary = COMBO[_combo]
	_combo = (_combo + 1) % COMBO.size()
	var vel := maxf(0.4, 1.0 + bolsa.stat("ataque"))
	_recarga_ataque = g["recarga"] / vel
	_lento = g["recarga"] / vel + 0.1
	_fim_ultimo_golpe = _tempo + g["recarga"] / vel
	jogador.tocar(g["estado"])
	await get_tree().create_timer(g["impacto"] / vel).timeout
	if _morto or not jogador.bolsa_na_mao:
		return
	var alcance: float = g["alcance"] + bolsa.stat("alcance")
	if g["area"]:
		_aplicar_golpe(true, jogador.position, alcance, g["mult"], 1.1)
	else:
		_aplicar_golpe(false, jogador.position + _frente() * 1.1, alcance, g["mult"], 1.0)


## Sem a bolsa: corte com a arma do bolso ou soco.
func _golpe_sem_bolsa() -> void:
	var arma: Dictionary = bolsa.equipado["bolso"]
	var vel := maxf(0.4, 1.0 + bolsa.stat("ataque") + arma.get("stats", {}).get("ataque", 0.0))
	var com_arma := not arma.is_empty()
	_recarga_ataque = (0.34 if com_arma else 0.24) / vel
	_lento = _recarga_ataque
	jogador.tocar(E.CORTE if com_arma else E.SOCO)
	await get_tree().create_timer((0.13 if com_arma else 0.08) / vel).timeout
	if _morto:
		return
	var alcance: float = (1.8 + arma.get("stats", {}).get("alcance", 0.0)) if com_arma else 1.4
	_aplicar_golpe(false, jogador.position + _frente() * 0.9, alcance, 1.0, 0.5)


## Segurando o clique: depois de um instante começa a carregar o golpe forte.
func _segurar_clique(delta: float) -> void:
	if _clique_t < 0.0:
		return
	_clique_t += delta
	if not _carregando and _clique_t >= TEMPO_SEGURAR and jogador.bolsa_na_mao and _altura <= 0.0 and _recarga_ataque <= 0.0 and _dash_t <= 0.0:
		_carregando = true
	if _carregando:
		jogador.carga = clampf((_clique_t - TEMPO_SEGURAR) / 1.0, 0.01, 1.0)
		_brilho_golpe = maxf(_brilho_golpe, jogador.carga * 0.8)
		if jogador.carga >= 1.0:
			_tremor = maxf(_tremor, 0.12)


func _soltar_clique() -> void:
	if _clique_t < 0.0:
		return
	var t := _clique_t
	_clique_t = -1.0
	if _carregando:
		_soltar_forte(jogador.carga)
	elif t < TEMPO_SEGURAR + 0.3:
		_atacar()


## Golpe forte: quanto mais carregado, mais dano, área e elemento.
func _soltar_forte(carga: float) -> void:
	_carregando = false
	jogador.carga = 0.0
	if _morto or not jogador.bolsa_na_mao:
		return
	if not _auto:
		_virar_para_mouse()
	_recarga_ataque = 0.5
	_lento = 0.55
	jogador.tocar(E.FORTE)
	await get_tree().create_timer(0.14).timeout
	if _morto:
		return
	_bonus_elem = 1 if carga >= 1.0 else 0
	var centro := jogador.position + _frente() * 1.3
	_aplicar_golpe(true, centro, 1.7 + carga * 1.0 + bolsa.stat("alcance"), 1.5 + 2.0 * carga, 1.0 + carga)
	_bonus_elem = 0
	_tremor = 0.6 + carga * 0.6
	if carga >= 1.0:
		_avisar_item("GOLPE MÁXIMO!")


# --- Pulo, mergulho e deslize ---------------------------------------------------

func _pular() -> void:
	if _altura > 0.0 or _morto or _transicao or _carregando or _inv_aberto:
		return
	_vel_y = 6.2
	_altura = 0.01
	_invulneravel = 0.3
	jogador.no_ar = true


## Clique no ar: para no alto erguendo a bolsa e despenca com tudo.
func _mergulhar() -> void:
	if _mergulho != 0 or not jogador.bolsa_na_mao:
		return
	_mergulho = 1
	_t_mergulho = 0.0
	_vel_y = 0.0
	_recarga_ataque = 0.7
	jogador.tocar(E.MERGULHO)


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
		if _mergulho != 0:
			_mergulho = 0
			_lento = 0.35
			_bonus_elem = 1
			_aplicar_golpe(true, jogador.position, 2.4 + bolsa.stat("alcance"), 2.0, 1.6)
			_bonus_elem = 0
			_tremor = 1.0
			_poeira(jogador.position, 1.5)
	jogador.position.y = 0.2 + _altura


func _deslizar() -> void:
	if _recarga_dash > 0.0 or _morto or _transicao or _altura > 0.0 or _inv_aberto:
		return
	var entrada := Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	_dash_dir = Vector3(entrada.x, 0, entrada.y).rotated(Vector3.UP, YAW_CAMERA).normalized() if entrada.length() > 0.1 else _frente()
	jogador.rotation.y = atan2(_dash_dir.x, _dash_dir.z)
	_dash_t = 0.17
	_recarga_dash = 0.55
	_invulneravel = 0.25
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	jogador.tocar(E.DESLIZE)
	_poeira(jogador.position, 0.6)


# --- Arremesso da bolsa ---------------------------------------------------------

## Clique direito: a bolsa voa até o mouse e explode ativando todos os itens.
## Ela fica no chão; até pegar de volta, soco ou arma do bolso.
func _arremessar() -> void:
	if not jogador.bolsa_na_mao or _morto or _transicao or _inv_aberto or _recarga_ataque > 0.0:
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
	_recarga_ataque = 0.45
	_lento = 0.45
	jogador.tocar(E.ARREMESSO)
	await get_tree().create_timer(0.2).timeout
	if _morto or not jogador.bolsa_na_mao:
		return
	jogador.bolsa_na_mao = false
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
	_aplicar_golpe(true, pos, 2.4 + 0.25 * n_el + bolsa.stat("alcance"), 2.0, 2.2)
	_bonus_elem = 0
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


## Aplica um golpe: `area` = círculo em volta de `centro`; senão, cone à frente
## do jogador até `alcance`. Usa os elementos da bolsa (ou da arma do bolso).
func _aplicar_golpe(area: bool, centro: Vector3, alcance: float, mult: float, forca_fx: float) -> bool:
	var frente := _frente()
	var critico := randf() < bolsa.stat("critico")
	var dano := maxi(1, roundi(_dano_base() * mult * (2.0 if critico else 1.0)))
	var acertou := false
	for e in sala.inimigos.duplicate():
		var rig: RigVoxel = e["rig"]
		var para := rig.position - (centro if area else jogador.position)
		para.y = 0.0
		var dist := para.length()
		if dist > alcance:
			continue
		if not area and dist > 0.4 and frente.dot(para.normalized()) < 0.05:
			continue
		acertou = true
		_ferir(e, para.normalized() if dist > 0.01 else frente, dano, true)
	if acertou and critico:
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
				_ferir(e, para.normalized(), 1, false)
		_tremor = maxf(_tremor, 0.5 + 0.15 * met)
	_brilho_golpe = 1.0
	var els := _elementos_atuais()
	if els.is_empty():
		_poeira(centro + Vector3(0, 0.2, 0), 0.5 * forca_fx)
	else:
		_explosao(centro + Vector3(0, 0.25, 0), els, forca_fx * (1.0 if acertou else 0.6))
	return acertou


func _dano_base() -> float:
	if jogador.bolsa_na_mao:
		return bolsa.dano()
	var arma: Dictionary = bolsa.equipado["bolso"]
	return 1.0 + arma.get("stats", {}).get("dano", 0.0)


## Nível de um elemento no golpe atual (bolsa na mão, ou arma do bolso).
func _nivel(el: String) -> int:
	if jogador.bolsa_na_mao or _bolsa_voando:
		var n := bolsa.nivel(el)
		return n + _bonus_elem if n > 0 else 0
	return int(bolsa.equipado["bolso"].get("stats", {}).get(el, 0.0))


func _combo_ativo(a: String, b: String) -> bool:
	return _nivel(a) > 0 and _nivel(b) > 0


func _elementos_atuais() -> Array:
	var lista := []
	for el: String in Bolsa.ELEMENTOS:
		if _nivel(el) > 0:
			lista.append(el)
	return lista


## Dano + efeitos dos elementos. `direto` = acertado pelo golpe (falso = pego
## pela onda do meteoro).
func _ferir(e: Dictionary, direcao: Vector3, dano: int, direto: bool) -> void:
	var rig: RigVoxel = e["rig"]
	e["_atingido_em"] = _tempo
	_tremor = maxf(_tremor, 0.4)
	var empurrao := rig.position + direcao * (0.35 + 0.2 * _nivel("meteoro"))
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


func _dano_inimigo(e: Dictionary, dano: int) -> void:
	if not sala.inimigos.has(e):
		return
	var rig: RigVoxel = e["rig"]
	e["hp"] -= dano
	if e["hp"] <= 0:
		_matar(e)
	else:
		rig.tocar(E.DANO)


func _matar(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	rig.definir_aura(Color(0, 0, 0, 0))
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
	rig.definir_aura(aura)
	return fator


func _inimigos(delta: float) -> void:
	if _tempo_na_sala < 1.2:
		return
	for e in sala.inimigos.duplicate():
		var rig: RigVoxel = e["rig"]
		var fator := _estados(e, delta)
		if not sala.inimigos.has(e):
			continue
		e["recarga"] -= delta * fator
		var para := jogador.position - rig.position
		para.y = 0.0
		var dist := para.length()
		if _morto or dist > 7.5:
			rig.tocar(E.PARADO)
			continue
		if fator == 0.0:
			continue
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(para.x, para.z), minf(1.0, 5.0 * delta * fator))
		var mago: bool = e["nome"] in MAGOS
		var alcance := 4.5 if mago else 1.5
		if dist > alcance:
			var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
			var vel := _velocidade(e["nome"]) * fator * delta
			var nova := rig.position + para.normalized() * vel
			if sala.pode_andar(nova, 0.4, flutua) and not _perto_de_outro(e, nova):
				rig.position = nova
				e.erase("caminho")
			else:
				_contornar(e, vel, flutua, delta)
			rig.tocar(E.ANDAR)
		else:
			rig.tocar(E.PARADO)
			if e["recarga"] <= 0.0:
				e["recarga"] = 2.0 if mago else 1.6
				if mago:
					rig.tocar(E.MAGIA)
					_projetil(rig)
				else:
					rig.tocar(E.ATACAR)
					_golpe_inimigo(e)


## Caminho bloqueado: segue um caminho da grade até o jogador (recalcula a
## cada 0,7 s), como o bot faz.
func _contornar(e: Dictionary, vel: float, flutua: bool, delta: float) -> void:
	var rig: RigVoxel = e["rig"]
	e["t_caminho"] = e.get("t_caminho", 0.0) - delta
	if e["t_caminho"] <= 0.0 or not e.has("caminho"):
		e["t_caminho"] = 0.7
		e["caminho"] = sala.caminho(rig.position, jogador.position, 0.4)
	var cam: PackedVector3Array = e["caminho"]
	while cam.size() > 1 and Vector2(cam[0].x - rig.position.x, cam[0].z - rig.position.z).length() < 0.3:
		cam.remove_at(0)
	e["caminho"] = cam
	if cam.is_empty():
		return
	var passo := cam[0] - rig.position
	passo.y = 0.0
	if passo.length() < 0.01:
		return
	var nova := rig.position + passo.normalized() * vel
	if sala.pode_andar(nova, 0.38, flutua) and not _perto_de_outro(e, nova):
		rig.position = nova
	rig.rotation.y = lerp_angle(rig.rotation.y, atan2(passo.x, passo.z), minf(1.0, 8.0 * delta))


func _golpe_inimigo(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	await get_tree().create_timer(0.45 / rig.velocidade).timeout
	if not is_instance_valid(rig) or rig.morto or _morto:
		return
	var para := jogador.position - rig.position
	para.y = 0.0
	if para.length() < 2.0:
		_levar_dano(2 if CriaturasVoxel.INFO[e["nome"]]["grupo"] == "Golens" else 1)


## Bola de magia que voa do conjurador até o jogador.
func _projetil(rig: RigVoxel) -> void:
	await get_tree().create_timer(0.5).timeout
	if not is_instance_valid(rig) or rig.morto or _morto:
		return
	var bola := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.14
	esfera.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = rig.cor_magia
	mat.emission_enabled = true
	mat.emission = rig.cor_magia
	mat.emission_energy_multiplier = 6.0
	esfera.material = mat
	bola.mesh = esfera
	var luz := OmniLight3D.new()
	luz.light_color = rig.cor_magia
	luz.light_energy = 2.0
	luz.omni_range = 2.5
	bola.add_child(luz)
	sala.add_child(bola)
	bola.global_position = rig.global_position + Vector3(0, 1.3, 0)
	var alvo := jogador.global_position + Vector3(0, 0.9, 0)
	var tw := bola.create_tween()
	tw.tween_property(bola, "global_position", alvo, 0.4)
	tw.tween_callback(func():
		if not _morto and jogador.global_position.distance_to(alvo - Vector3(0, 0.9, 0)) < 1.2:
			_levar_dano(1)
		bola.queue_free())


func _levar_dano(qtd: int) -> void:
	if _morto:
		return
	if _invulneravel > 0.0:
		return
	if randf() < minf(0.6, 0.08 * bolsa.stat("defesa")):
		_avisar_item("Bloqueado!")
		jogador.tocar(E.DANO)
		return
	vida = maxi(0, vida - qtd)
	if _auto:
		print("[bot] levou %d de dano (vida %d)" % [qtd, vida])
	_tremor = 0.7
	_atualizar_vida()
	if vida == 0:
		var amuleto := _item_com_poder("segunda_chance")
		if not amuleto.is_empty():
			amuleto["poder"] = ""
			amuleto["nome"] += " (gasto)"
			vida = maxi(1, _vida_max() / 2)
			_atualizar_vida()
			_explosao(jogador.position + Vector3(0, 0.8, 0), ["abismo", "fogo"], 1.5)
			_mostrar_titulo("A morte foi recusada", "O medalhão se apaga. Não vai acontecer de novo.")
			return
		_morrer()
	else:
		jogador.tocar(E.DANO)


## O explorador se despedaça; o corpo fica na sala e outro desce pela corda.
func _morrer() -> void:
	_morto = true
	if _auto:
		print("[bot] morreu na sala ", sala.def["id"])
	_recolher_bolsa()
	_carregando = false
	jogador.carga = 0.0
	var deixados := bolsa.esvaziar()
	sala.def["corpos"].append({"pos": Vector3(jogador.position.x, 0, jogador.position.z), "itens": deixados, "moedas": moedas})
	moedas = 0
	_atualizar_moedas()
	_atualizar_bolsa()
	_inv_aberto = false
	_inventario.visible = false
	jogador.tocar(E.MORRER)
	_mostrar_titulo("Você morreu", "Seu corpo e sua bolsa ficam aqui. Outro explorador desce pela corda...")
	await jogador.acao_terminou
	await get_tree().create_timer(1.2).timeout
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.5)
	await tw.finished
	jogador.reviver()
	vida = _vida_max()
	_atualizar_vida()
	_morto = false
	_entrar_sala(andar["inicio"], "")
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)


func _velocidade(nome: String) -> float:
	match CriaturasVoxel.INFO[nome]["grupo"]:
		"Golens": return 0.8
		"Aranhas": return 2.0
		"Goblins": return 1.8
	return 1.3


func _perto_de_outro(e: Dictionary, p: Vector3) -> bool:
	for outro in sala.inimigos:
		if outro != e and (outro["rig"] as RigVoxel).position.distance_to(p) < 0.9:
			return true
	return false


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
	if Bolsa.vai_dentro(item):
		if not bolsa.adicionar(item):
			_avisar_item("A bolsa está cheia")
			return
		sala.pegar_item(entrada)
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
	_avisar_item("O baú range e se abre: %d itens" % itens.size())
	if _auto:
		print("[bot] abriu um baú: ", itens.map(func(i): return i["nome"]))


## Os itens do corpo se espalham no chão para você escolher.
func _revirar_corpo(corpo: Dictionary) -> void:
	var moedas_corpo: int = corpo["def"].get("moedas", 0)
	corpo["def"]["moedas"] = 0
	var itens := sala.esvaziar_corpo(corpo)
	for it: Dictionary in itens:
		it.erase("largado")
		sala.largar_item(it, corpo["pos"], 1.0)
	sala.largar_moedas(moedas_corpo, corpo["pos"])
	_avisar_item("Você revira a bolsa do explorador caído")
	if _auto:
		print("[bot] revirou um corpo: %d itens" % itens.size())


func _avisar_item(texto: String) -> void:
	_hud_item.text = texto
	_hud_item.modulate.a = 1.0
	var tw := _hud_item.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_hud_item, "modulate:a", 0.0, 1.0)


## Cartão com nome, raridade, stats, comparação e história do item.
func _mostrar_cartao(item: Dictionary, titulo_extra := "") -> void:
	if item.is_empty():
		_cartao.visible = false
		return
	_cartao.visible = true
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


# --- Loja do mercador -------------------------------------------------------------

const FALAS_MERCADOR := [
	"Ouro primeiro. Conversa depois.",
	"Tudo isso veio de gente que não voltou.",
	"Não pergunte de onde. Pergunte quanto.",
	"Lá embaixo ninguém aceita fiado.",
]


func _abrir_loja() -> void:
	_loja_aberta = true
	_loja_vender = false
	_loja_sel = 0
	_loja.visible = true
	_desenhar_loja(FALAS_MERCADOR[randi() % FALAS_MERCADOR.size()])


func _fechar_loja() -> void:
	_loja_aberta = false
	_loja.visible = false
	_mostrar_cartao({})


func _preco_venda(item: Dictionary) -> int:
	return maxi(1, int(item["preco"] * 0.35))


func _lista_loja() -> Array:
	return bolsa.itens.duplicate() if _loja_vender else sala.loja()


func _desenhar_loja(fala := "") -> void:
	var lista := _lista_loja()
	_loja_sel = clampi(_loja_sel, 0, maxi(0, lista.size() - 1))
	var t := "[font_size=26]MERCADOR[/font_size]   [color=#d4a94a]◆ %d moedas[/color]\n" % moedas
	if fala != "":
		t += "[i][color=#9aa3b2]\"%s\"[/color][/i]\n" % fala
	t += "[color=#7d8696]%s · Tab: %s · W/S escolher · Esc sair[/color]\n\n" % [
		"Enter/E vender" if _loja_vender else "Enter/E comprar", "comprar" if _loja_vender else "vender"]
	t += "[color=#9aa3b2]%s[/color]\n" % ("SUA BOLSA (vende por 35%)" if _loja_vender else "À VENDA")
	if lista.is_empty():
		t += "[color=#5a6270]   (nada)[/color]\n"
	for i in lista.size():
		var it: Dictionary = lista[i]
		var cor := Itens.cor_raridade(it["raridade"]).to_html(false)
		var marca := "[color=#ffd36b]▶[/color] " if i == _loja_sel else "   "
		var preco := _preco_venda(it) if _loja_vender else int(it["preco"])
		var cor_preco := "d4a94a" if _loja_vender or preco <= moedas else "ff6a5a"
		t += "%s[color=#%s]%s[/color]  [color=#%s]◆ %d[/color]\n" % [marca, cor, it["nome"], cor_preco, preco]
	_loja_texto.text = t
	if not lista.is_empty():
		_mostrar_cartao(lista[_loja_sel], "vender" if _loja_vender else "comprar")
	else:
		_mostrar_cartao({})


func _negociar() -> void:
	var lista := _lista_loja()
	if lista.is_empty():
		return
	var it: Dictionary = lista[_loja_sel]
	if _loja_vender:
		bolsa.remover(it)
		moedas += _preco_venda(it)
		_avisar_item("Vendido: +%d moedas" % _preco_venda(it))
	else:
		var preco: int = it["preco"]
		if preco > moedas:
			_desenhar_loja("Volte quando tiver ouro de verdade.")
			return
		if Bolsa.vai_dentro(it):
			if not bolsa.adicionar(it):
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
		_avisar_item("Comprado: %s" % it["nome"])
	_atualizar_moedas()
	_atualizar_bolsa()
	_desenhar_loja("Bom negócio. Para mim.")


# --- Inventário (Tab) -----------------------------------------------------------

const SLOTS := ["bolsa", "capacete", "amuleto", "bolso"]
const NOMES_SLOT := {"bolsa": "Bolsa", "capacete": "Cabeça", "amuleto": "Pescoço", "bolso": "Bolso"}


func _lista_inventario() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for slot: String in SLOTS:
		if not bolsa.equipado[slot].is_empty():
			lista.append(bolsa.equipado[slot])
	lista.append_array(bolsa.itens)
	return lista


func _alternar_inventario() -> void:
	_inv_aberto = not _inv_aberto and not _morto
	_inventario.visible = _inv_aberto
	_inv_sel = 0
	_desenhar_inventario()


func _desenhar_inventario() -> void:
	if not _inv_aberto:
		return
	var lista := _lista_inventario()
	_inv_sel = clampi(_inv_sel, 0, maxi(0, lista.size() - 1))
	var t := "[font_size=26]BOLSA E EQUIPAMENTO[/font_size]\n"
	t += "[color=#7d8696]W/S escolher · X largar · Q pôr/tirar do bolso · Tab fechar[/color]\n\n"
	var n_equip := 0
	var slots_lista: Array[String] = []
	for slot: String in SLOTS:
		if not bolsa.equipado[slot].is_empty():
			n_equip += 1
			slots_lista.append(slot)
	for i in lista.size():
		if i == 0:
			t += "[color=#9aa3b2]EQUIPADO[/color]\n"
		if i == n_equip:
			t += "\n[color=#9aa3b2]DENTRO DA BOLSA (%d/%d)[/color]\n" % [bolsa.itens.size(), bolsa.capacidade()]
		var it := lista[i]
		var cor := Itens.cor_raridade(it["raridade"]).to_html(false)
		var marca := "[color=#ffd36b]▶[/color] " if i == _inv_sel else "   "
		var slot_txt := ("[color=#5a6270]%s:[/color] " % NOMES_SLOT[slots_lista[i]]) if i < n_equip else ""
		t += "%s%s[color=#%s]%s[/color]\n" % [marca, slot_txt, cor, it["nome"]]
	if bolsa.itens.is_empty():
		t += "\n[color=#5a6270]   (vazia: o golpe é só peso)[/color]\n"
	t += "\n[color=#e9dfc8]%s[/color]\n" % bolsa.descricao_golpe()
	t += "[color=#9aa3b2]vida %d · defesa %d · luz %d · crítico %d%% · alcance %.1f[/color]" % [
		_vida_max(), int(bolsa.stat("defesa")), int(bolsa.stat("luz")),
		roundi(bolsa.stat("critico") * 100.0), 2.0 + bolsa.stat("alcance")]
	_inventario_texto.text = t
	if not lista.is_empty():
		_mostrar_cartao(lista[_inv_sel], "selecionado")
	else:
		_mostrar_cartao({})


## Q no inventário: arma da bolsa vai para o bolso (ou volta do bolso).
func _bolso_selecionado() -> void:
	var lista := _lista_inventario()
	if lista.is_empty():
		return
	var it := lista[_inv_sel]
	if bolsa.equipado["bolso"] == it:
		if not bolsa.tirar_do_bolso():
			_avisar_item("A bolsa está cheia")
	elif bolsa.itens.has(it) and Itens.categoria(it) == "arma":
		bolsa.por_no_bolso(it)
		_avisar_item("%s no bolso: usada quando a bolsa estiver longe" % it["nome"])
	else:
		_avisar_item("Só armas cabem no bolso")
		return
	_atualizar_bolsa()
	_desenhar_inventario()


func _largar_selecionado() -> void:
	var lista := _lista_inventario()
	if lista.is_empty():
		return
	var it := lista[_inv_sel]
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
		var slot := _hud_slots.get_child(i) as ColorRect
		var miolo := slot.get_child(0) as ColorRect
		slot.visible = i < bolsa.capacidade()
		if i < bolsa.itens.size():
			var it: Dictionary = bolsa.itens[i]
			var c := Itens.cor_raridade(it["raridade"])
			if Itens.categoria(it) == "essencia":
				miolo.color = Bolsa.ELEMENTOS[it["stats"].keys()[0]]["cor"]
			elif Itens.MATERIAIS.has(it["material"]):
				miolo.color = Itens.MATERIAIS[it["material"]]["cor"]
			slot.color = c
		else:
			miolo.color = Color(1, 1, 1, 0.06)
			slot.color = Color(1, 1, 1, 0.15)
	if jogador.bolsa_na_mao:
		_hud_golpe.text = bolsa.descricao_golpe()
	else:
		var arma: Dictionary = bolsa.equipado["bolso"]
		_hud_golpe.text = "SEM A BOLSA  ·  %s  ·  pegue a bolsa de volta" % (("arma do bolso: " + arma["nome"]) if not arma.is_empty() else "no soco")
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
		mi.position = Vector3(0, -0.12, 0.62) if cap["base"] == "mascara_visor" else Vector3(0, 0.38, 0.02)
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
	if not bolso.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(bolso)
		if jogador.bolsa_na_mao:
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


func _atualizar_vida() -> void:
	for i in _vida.get_child_count():
		var c := _vida.get_child(i) as ColorRect
		c.visible = i < _vida_max()
		c.color = Color("#f07a22") if i < vida else Color(1, 1, 1, 0.12)


func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_hud_andar = _rotulo(camada, Vector2(32, 24), 18, Color("#e9dfc8"))
	_vida = HBoxContainer.new()
	_vida.position = Vector2(32, 56)
	_vida.add_theme_constant_override("separation", 4)
	camada.add_child(_vida)
	for i in VIDA_MAX + 20:
		var c := ColorRect.new()
		c.custom_minimum_size = Vector2(16, 16)
		_vida.add_child(c)
	_atualizar_vida()

	_hud_moedas = _rotulo(camada, Vector2(260, 52), 18, Color("#ffd36b"))
	_atualizar_moedas()
	var titulo_bolsa := _rotulo(camada, Vector2(32, 82), 13, Color("#9aa3b2"))
	titulo_bolsa.text = "BOLSA"
	_hud_slots = HBoxContainer.new()
	_hud_slots.position = Vector2(32, 102)
	_hud_slots.add_theme_constant_override("separation", 6)
	camada.add_child(_hud_slots)
	for i in Bolsa.MAX_ESPACOS:
		var slot := ColorRect.new()
		slot.custom_minimum_size = Vector2(26, 26)
		var miolo := ColorRect.new()
		miolo.position = Vector2(3, 3)
		miolo.size = Vector2(20, 20)
		slot.add_child(miolo)
		_hud_slots.add_child(slot)
	_hud_golpe = _rotulo(camada, Vector2(32, 134), 15, Color("#e9dfc8"))
	_hud_item = _rotulo(camada, Vector2.ZERO, 22, Color("#ffd36b"))
	_ancorar(_hud_item, Control.PRESET_CENTER_TOP, -500, 180, 500, 212)
	_hud_item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_cartao = _painel(camada)
	_ancorar(_cartao, Control.PRESET_BOTTOM_RIGHT, -460, -70, -24, -60)
	_cartao.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cartao_texto = _cartao.get_child(0)
	_cartao.visible = false
	_loja = _painel(camada)
	_ancorar(_loja, Control.PRESET_TOP_LEFT, 24, 180, 560, 190)
	_loja_texto = _loja.get_child(0)
	_loja.visible = false
	_inventario = _painel(camada)
	_ancorar(_inventario, Control.PRESET_TOP_LEFT, 24, 180, 540, 190)
	_inventario_texto = _inventario.get_child(0)
	_inventario.visible = false

	_hud_titulo = _rotulo(camada, Vector2.ZERO, 40, Color("#f1e6cc"))
	_ancorar(_hud_titulo, Control.PRESET_TOP_WIDE, 0, 70, 0, 120)
	_hud_desc = _rotulo(camada, Vector2.ZERO, 19, Color("#b9c0cc"))
	_ancorar(_hud_desc, Control.PRESET_TOP_WIDE, 0, 122, 0, 152)
	_hud_aviso = _rotulo(camada, Vector2.ZERO, 22, Color("#59e1ff"))
	_ancorar(_hud_aviso, Control.PRESET_BOTTOM_WIDE, 0, -120, 0, -88)
	for l: Label in [_hud_titulo, _hud_desc, _hud_aviso]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var ajuda := _rotulo(camada, Vector2.ZERO, 14, Color("#7d8696"))
	_ancorar(ajuda, Control.PRESET_BOTTOM_LEFT, 32, -44, 900, -20)
	ajuda.text = "WASD andar · Clique golpe (segurar = forte) · Direito arremessa a bolsa · Espaço pula · Shift desliza · E pegar · Tab bolsa · Esc pausa"

	_hud_narrador = _rotulo(camada, Vector2.ZERO, 14, Color("#8f7fd8"))
	_ancorar(_hud_narrador, Control.PRESET_BOTTOM_RIGHT, -420, -44, -24, -20)
	_hud_narrador.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_minimapa = Minimapa.new()
	camada.add_child(_minimapa)
	_ancorar(_minimapa, Control.PRESET_TOP_RIGHT, -252, 24, -24, 224)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(_fade)


func _painel(pai: Node) -> PanelContainer:
	var painel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.03, 0.04, 0.06, 0.88)
	estilo.border_color = Color(1, 1, 1, 0.2)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(4)
	estilo.set_content_margin_all(16)
	painel.add_theme_stylebox_override("panel", estilo)
	var texto := RichTextLabel.new()
	texto.bbcode_enabled = true
	texto.fit_content = true
	texto.scroll_active = false
	texto.add_theme_font_size_override("normal_font_size", 17)
	texto.add_theme_font_size_override("italics_font_size", 16)
	texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(texto)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(painel)
	return painel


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
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_arremessar()
		return
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	var tecla := (evento as InputEventKey).keycode
	if _loja_aberta:
		match tecla:
			KEY_W, KEY_UP:
				_loja_sel -= 1
				_desenhar_loja()
			KEY_S, KEY_DOWN:
				_loja_sel += 1
				_desenhar_loja()
			KEY_E, KEY_ENTER, KEY_KP_ENTER:
				_negociar()
			KEY_TAB:
				_loja_vender = not _loja_vender
				_loja_sel = 0
				_desenhar_loja()
			KEY_ESCAPE:
				_fechar_loja()
		return
	if _inv_aberto:
		match tecla:
			KEY_W, KEY_UP:
				_inv_sel -= 1
				_desenhar_inventario()
			KEY_S, KEY_DOWN:
				_inv_sel += 1
				_desenhar_inventario()
			KEY_X:
				_largar_selecionado()
			KEY_Q:
				_bolso_selecionado()
			KEY_TAB, KEY_ESCAPE, KEY_I:
				_alternar_inventario()
		return
	match tecla:
		KEY_ESCAPE:
			_pausa.abrir()
		KEY_TAB, KEY_I:
			_alternar_inventario()
		KEY_SPACE:
			_pular()
		KEY_SHIFT:
			_deslizar()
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
	_atualizar_moedas()
	_atualizar_bolsa()
	vida = _vida_max()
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
