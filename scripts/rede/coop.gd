class_name Coop
extends Node
## Co-op em rede local dentro da exploração.
##
## Quem manda em quê:
##   - cada jogador controla o próprio explorador (movimento, defesa, vida);
##   - o ANFITRIÃO roda a IA dos inimigos, decide para que sala o grupo vai,
##     a descida e os eventos do andar;
##   - os outros veem cópias dos inimigos (posição, animação, vida) e mandam
##     os golpes que deram para o anfitrião aplicar;
##   - o saque é de cada um: baús, itens e almas são separados por jogador.

const TAXA_ESTADO := 1.0 / 20.0
const TAXA_INIMIGOS := 1.0 / 15.0
## Mais gente, mais vida nos inimigos.
const VIDA_POR_JOGADOR := 0.6

var m: Node
## Avatares dos outros: id -> {"rig", "pos", "rot", "vel", "sala", "morto", "vida", "vida_max", "visual"}
var avatares: Dictionary = {}
## Anfitrião: quem já carregou a cena e pode receber dados.
var _prontos: Dictionary = {}
var _t_estado := 0.0
var _t_inimigos := 0.0
var _proximo_nid := 1
## Cliente: inimigos por nid e spawns que chegaram antes da sala.
var _por_nid: Dictionary = {}
var _pendentes: Array = []
var _visual_enviado := ""
## Projéteis visuais no cliente: rid -> {no, vel, vida}
var _projeteis: Dictionary = {}
var _proximo_rid := 1
var _fantasma: RigVoxel
var _pedido_cd := 0.0
var _ola_t := 0.0


func _init(mundo: Node) -> void:
	m = mundo
	name = "Coop"


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_ao_sair)
	Rede.desconectado.connect(func(motivo: String):
		m._mostrar_titulo("Conexão perdida", motivo)
		get_tree().create_timer(2.5).timeout.connect(func(): get_tree().change_scene_to_file("res://scenes/menu/menu.tscn")))
	m.jogador.acao_rede.connect(func(tipo: int, estado: int):
		_enviar(&"_acao_jogador", [tipo, estado]))


func host() -> bool:
	return Rede.anfitriao()


func cliente() -> bool:
	return not Rede.anfitriao()


func meu_id() -> int:
	return Rede.meu_id()


## Posição de cada um na fila (para não nascer todo mundo no mesmo ponto).
func indice_local() -> int:
	var ids: Array = Rede.jogadores.keys()
	ids.sort()
	return maxi(0, ids.find(meu_id()))


func _sala_id() -> int:
	return m.sala.def["id"] if m.sala else -1


# --- Laço --------------------------------------------------------------------------

func processar(delta: float) -> void:
	_pedido_cd = maxf(0.0, _pedido_cd - delta)
	# até ouvir todo mundo, avisa que carregou (os outros podem estar carregando ainda)
	_ola_t -= delta
	if _ola_t <= 0.0 and _prontos.size() < Rede.jogadores.size() - 1:
		_ola_t = 1.0
		for id in Rede.jogadores:
			if id != meu_id() and not _prontos.has(id):
				_ola.rpc_id(id)
	_t_estado -= delta
	if _t_estado <= 0.0:
		_t_estado = TAXA_ESTADO
		_enviar_estado()
	_mover_avatares(delta)
	if host():
		_registrar_inimigos()
		_t_inimigos -= delta
		if _t_inimigos <= 0.0:
			_t_inimigos = TAXA_INIMIGOS
			_enviar_inimigos()
	else:
		_mover_copias(delta)
		_mover_projeteis(delta)


# --- Jogadores ---------------------------------------------------------------------

func _enviar_estado() -> void:
	var j: RigVoxel = m.jogador
	var flags := 0
	if j.andando: flags |= 1
	if j.guarda: flags |= 2
	if j.agachado: flags |= 4
	if j.no_ar: flags |= 8
	if j.bolsa_na_mao: flags |= 16
	if m._morto: flags |= 32
	var extra := PackedFloat32Array([j.carga, j.cadencia, j.corrida, m.vida, m._vida_max(), m._vel.x, m._vel.z])
	_enviar(&"_estado", [_sala_id(), j.position, j.rotation.y, flags, extra])
	# equipamento visível (arma, escudo): só quando muda
	var visual := {"arma": j.arma, "duas": j.duas_maos, "bolso": m._arma(), "escudo": m._escudo(), "usando": m._usando_arma(), "escudo_braco": m._escudo_ativo()}
	var chave := str(visual)
	if chave != _visual_enviado:
		_visual_enviado = chave
		_enviar(&"_visual", [visual])


@rpc("any_peer", "unreliable_ordered")
func _estado(sala_id: int, pos: Vector3, rot: float, flags: int, extra: PackedFloat32Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	var a := _avatar(id)
	a["sala"] = sala_id
	a["pos"] = pos
	a["rot"] = rot
	a["vel"] = Vector3(extra[5], 0, extra[6])
	a["morto"] = (flags & 32) != 0
	a["vida"] = extra[3]
	a["vida_max"] = extra[4]
	var rig: RigVoxel = a["rig"]
	rig.andando = (flags & 1) != 0
	rig.guarda = (flags & 2) != 0
	rig.agachado = (flags & 4) != 0
	rig.no_ar = (flags & 8) != 0
	rig.bolsa_na_mao = (flags & 16) != 0
	rig.carga = extra[0]
	rig.cadencia = extra[1]
	rig.corrida = extra[2]
	if rig.morto and not a["morto"]:
		rig.reviver()


@rpc("any_peer", "reliable")
func _visual(v: Dictionary) -> void:
	var a := _avatar(multiplayer.get_remote_sender_id())
	a["visual"] = v
	var rig: RigVoxel = a["rig"]
	for no in a.get("equip", []):
		if is_instance_valid(no):
			no.queue_free()
	a["equip"] = []
	rig.arma = v.get("arma", "")
	rig.duas_maos = v.get("duas", false)
	var bolso: Dictionary = v.get("bolso", {})
	if not bolso.is_empty() and Itens.BASES.has(bolso.get("base", "")):
		a["equip"].append(ModelosItens.prender(rig, bolso, v.get("usando", false)))
	var esc: Dictionary = v.get("escudo", {})
	if not esc.is_empty() and Itens.BASES.has(esc.get("base", "")):
		a["equip"].append(ModelosItens.prender_escudo(rig, esc, v.get("escudo_braco", false)))


@rpc("any_peer", "reliable")
func _acao_jogador(tipo: int, estado: int) -> void:
	var a := _avatar(multiplayer.get_remote_sender_id())
	_aplicar_acao(a["rig"], tipo, estado)


func _aplicar_acao(rig: RigVoxel, tipo: int, estado: int) -> void:
	if not is_instance_valid(rig):
		return
	match tipo:
		0: rig.tocar(estado)
		1: rig.preparar(estado)
		2: rig.soltar()
		3: rig.parar_acao()


func _avatar(id: int) -> Dictionary:
	if avatares.has(id):
		return avatares[id]
	var rig := ModelosVoxel.rig("explorador")
	m.add_child(rig)
	var cor := Rede.cor_de(id)
	rig.definir_tinta(Color(cor.r, cor.g, cor.b, 0.85), ["cabeca"])
	# luz própria fraca: no breu dá para ver o companheiro
	var luz := OmniLight3D.new()
	luz.light_color = cor.lightened(0.3)
	luz.light_energy = 0.6
	luz.omni_range = 2.2
	luz.position = Vector3(0, 1.8, 0.3)
	rig.add_child(luz)
	# farol do capacete do companheiro também ilumina o breu
	var farol := SpotLight3D.new()
	farol.light_color = Color("#fff0d0")
	farol.spot_angle = 28.0
	farol.spot_range = 9.0
	farol.light_energy = 5.0
	farol.rotation = Vector3(deg_to_rad(-17), PI, 0)
	var cabeca := rig.no_parte("cabeca")
	if cabeca:
		cabeca.add_child(farol)
		farol.position = Vector3(0, 0.25, 0.45)
	var a := {"rig": rig, "pos": Vector3.ZERO, "rot": 0.0, "vel": Vector3.ZERO, "sala": -1, "morto": false,
		"vida": 10.0, "vida_max": 10.0, "equip": [], "farol": farol}
	avatares[id] = a
	return a


func _mover_avatares(delta: float) -> void:
	var minha := _sala_id()
	for id in avatares:
		var a: Dictionary = avatares[id]
		var rig: RigVoxel = a["rig"]
		var aqui: bool = a["sala"] == minha and not m._transicao
		rig.visible = aqui
		(a["farol"] as SpotLight3D).visible = aqui and m.sala and m.sala.escuro
		if not aqui:
			continue
		var alvo: Vector3 = a["pos"]
		if rig.position.distance_to(alvo) > 3.0:
			rig.position = alvo
		else:
			rig.position = rig.position.lerp(alvo, minf(1.0, delta * 14.0))
		rig.rotation.y = lerp_angle(rig.rotation.y, a["rot"], minf(1.0, delta * 14.0))
		if a["morto"] and not rig.morto:
			rig.tocar(RigVoxel.Estado.MORRER)


func _ao_sair(id: int) -> void:
	_prontos.erase(id)
	if avatares.has(id):
		(avatares[id]["rig"] as Node).queue_free()
		avatares.erase(id)
	m._avisar_item("%s saiu da expedição" % Rede.jogadores.get(id, {}).get("nome", "Um explorador"))


# --- Alvos (a IA do anfitrião escolhe quem caçar) ----------------------------------

## Todos os exploradores nesta sala: [{id, no, morto}] (id 0 = eu).
func alvos() -> Array:
	var lista: Array = [{"id": 0, "no": m.jogador, "morto": m._morto}]
	var minha := _sala_id()
	for id in avatares:
		var a: Dictionary = avatares[id]
		if a["sala"] == minha:
			lista.append({"id": id, "no": a["rig"], "morto": a["morto"]})
	return lista


func no_de(id: int) -> Node3D:
	if id == 0 or not avatares.has(id):
		return m.jogador
	return avatares[id]["rig"]


func vel_de(id: int) -> Vector3:
	if id == 0 or not avatares.has(id):
		return m._vel
	return avatares[id]["vel"]


func frente_de(id: int) -> Vector3:
	if id == 0 or not avatares.has(id):
		return m._frente()
	var r: float = avatares[id]["rot"]
	return Vector3(sin(r), 0, cos(r))


func todos_mortos() -> bool:
	for a in alvos():
		if not a["morto"]:
			return false
	return true


## Golpe inimigo chegando em alguém. O dono do explorador decide se aparou,
## bloqueou ou esquivou; para os outros a resposta volta depois (_aparou).
func golpe_em(id: int, g: Dictionary) -> String:
	if id == 0 or not avatares.has(id):
		return m.receber_golpe(g)
	if avatares[id]["morto"]:
		return "esquivou"
	var dono: Dictionary = g.get("dono", {})
	var limpo := g.duplicate()
	limpo["dono"] = {"titulo": String(dono.get("titulo", dono.get("nome", "algo"))), "nome": String(dono.get("nome", ""))}
	limpo["nid"] = int(dono.get("nid", -1))
	_levar_golpe.rpc_id(id, limpo)
	return "acertou"


## Quem está dentro do raio no chão (id do primeiro achado, -1 se ninguém).
func jogador_em(chao: Vector3, raio: float) -> int:
	for a in alvos():
		if a["morto"]:
			continue
		var p: Vector3 = (a["no"] as Node3D).position
		if Vector2(p.x - chao.x, p.z - chao.z).length() < raio:
			return a["id"]
	return -1


## Área: acerta todo mundo dentro.
func golpe_area(centro: Vector3, raio: float, g: Dictionary) -> void:
	for a in alvos():
		if a["morto"]:
			continue
		var p: Vector3 = (a["no"] as Node3D).position
		if Vector2(p.x - centro.x, p.z - centro.z).length() <= raio:
			golpe_em(a["id"], g)


@rpc("authority", "reliable")
func _levar_golpe(g: Dictionary) -> void:
	var r: String = m.receber_golpe(g)
	if r == "aparado" and g.get("nid", -1) >= 0:
		_aparou.rpc_id(1, g["nid"], int(g["dano"]))


@rpc("any_peer", "reliable")
func _aparou(nid: int, dano: int) -> void:
	var e := _inimigo(nid)
	if not e.is_empty():
		m.ia.foi_aparado(e, dano)


func curar(id: int, qtd: int) -> void:
	if avatares.has(id):
		_curar.rpc_id(id, qtd)


@rpc("authority", "reliable")
func _curar(qtd: int) -> void:
	m._curar(qtd)
	m.flutuante(m.jogador.position + Vector3(0, 2.0, 0), "+%d" % qtd, Color("#7aff9a"))


# --- Inimigos: anfitrião -----------------------------------------------------------

@rpc("any_peer", "reliable")
func _ola() -> void:
	var id := multiplayer.get_remote_sender_id()
	_novo_pronto(id)
	_ola_ok.rpc_id(id)


@rpc("any_peer", "reliable")
func _ola_ok() -> void:
	_novo_pronto(multiplayer.get_remote_sender_id())


func _novo_pronto(id: int) -> void:
	if _prontos.has(id):
		return
	_prontos[id] = true
	_visual_enviado = ""
	if host():
		_enviar_sala_para(id)


func _enviar_sala_para(id: int) -> void:
	_ir_sala.rpc_id(id, _sala_id(), "", m._numero)
	for e in m.sala.inimigos:
		if e.has("nid"):
			_spawn.rpc_id(id, _sala_id(), _dados_spawn(e))


func _enviar(metodo: StringName, args: Array) -> void:
	for id in _prontos:
		callv("rpc_id", [id, metodo] + args)


## Dá número de rede aos inimigos novos da sala e avisa os outros.
func _registrar_inimigos() -> void:
	var n := maxi(1, Rede.jogadores.size())
	for e in m.sala.inimigos:
		if e.has("nid"):
			continue
		m.ia.iniciar(e)
		if n > 1 and not e.has("_escala_coop"):
			e["_escala_coop"] = true
			e["hp_max"] = roundi(e["hp_max"] * (1.0 + VIDA_POR_JOGADOR * (n - 1)))
			e["hp"] = e["hp_max"]
		e["nid"] = _proximo_nid
		_proximo_nid += 1
		var nid: int = e["nid"]
		(e["rig"] as RigVoxel).acao_rede.connect(func(tipo: int, estado: int):
			_enviar(&"_acao_inimigo", [_sala_id(), nid, tipo, estado]))
		_enviar(&"_spawn", [_sala_id(), _dados_spawn(e)])


func _dados_spawn(e: Dictionary) -> Dictionary:
	var rig: RigVoxel = e["rig"]
	return {"nid": e["nid"], "nome": e["nome"], "pos": rig.position, "rot": rig.rotation.y, "hp": e["hp"], "hp_max": e["hp_max"],
		"afixo": e.get("afixo", ""), "chefe": e.get("chefe", false), "titulo": e.get("titulo", ""), "postura_max": e.get("postura_max", 10.0),
		"espolio": e.get("espolio", 0), "indice": e.get("indice", -1), "escala": rig.scale.x, "invasor": e.get("invasor", false)}


func _enviar_inimigos() -> void:
	if _prontos.is_empty():
		return
	var dados := PackedFloat32Array()
	for e in m.sala.inimigos:
		if not e.has("nid"):
			continue
		var rig: RigVoxel = e["rig"]
		var flags := 0
		if rig.andando: flags |= 1
		if rig.guarda: flags |= 2
		if rig.atordoado: flags |= 4
		if e.get("perigo_vis", false): flags |= 8
		if e.get("estado_ia", "") == "combate": flags |= 16
		if rig.visible: flags |= 32
		dados.append_array([e["nid"], rig.position.x, rig.position.y, rig.position.z, rig.rotation.y,
			e["hp"], e["hp_max"], flags, float(e.get("postura", 0.0)) / maxf(1.0, e.get("postura_max", 1.0))])
	_enviar(&"_inimigos", [_sala_id(), dados])


## Anfitrião, antes de matar: avisa os outros (cada um solta o próprio saque).
func enviar_morte(e: Dictionary) -> void:
	if e.has("nid"):
		_enviar(&"_morte", [_sala_id(), e["nid"], e.get("_um_golpe", false), e.get("_dir_golpe", Vector3.ZERO)])


func _inimigo(nid: int) -> Dictionary:
	for e in m.sala.inimigos:
		if e.get("nid", -1) == nid:
			return e
	return {}


@rpc("any_peer", "reliable")
func _ferir_pedido(nid: int, dir: Vector3, dano: int, direto: bool, pm: float, pesado: bool, ex: Dictionary) -> void:
	var e := _inimigo(nid)
	var quem := multiplayer.get_remote_sender_id()
	if e.is_empty():
		return
	var r: String = m.aplicar_ferida(e, dir, dano, direto, pm, pesado, ex, quem)
	if r != "ok":
		_resultado.rpc_id(quem, r)


@rpc("any_peer", "reliable")
func _dano_pedido(nid: int, dano: int) -> void:
	var e := _inimigo(nid)
	if not e.is_empty():
		m._dano_inimigo(e, dano)


@rpc("any_peer", "reliable")
func _fatal_pedido(nid: int) -> void:
	var e := _inimigo(nid)
	if e.is_empty():
		return
	var dano: int = m.ia.dano_fatal(e)
	e["hp"] -= dano
	if e["hp"] <= 0:
		m._matar(e)
	else:
		m.ia.pos_fatal(e)


@rpc("any_peer", "reliable")
func _invocar_pedido(nome: String, pos: Vector3, extra: Dictionary) -> void:
	var e: Dictionary = m.invocar(nome, pos)
	for k in extra:
		e[k] = extra[k]


@rpc("any_peer", "reliable")
func _pedir_sala(destino: int, porta: String) -> void:
	if m._transicao:
		return
	m.ir_para_sala(destino, porta)


@rpc("any_peer", "reliable")
func _pedir_descer() -> void:
	if not m._transicao:
		m._descer()


@rpc("authority", "reliable")
func _resultado(r: String) -> void:
	m.resultado_golpe(r)


# --- Cliente: pedidos ---------------------------------------------------------------

func ferir_remoto(e: Dictionary, dir: Vector3, dano: int, direto: bool, pm: float, pesado: bool, ex: Dictionary) -> void:
	if e.has("nid"):
		_ferir_pedido.rpc_id(1, e["nid"], dir, dano, direto, pm, pesado, ex)


func dano_remoto(e: Dictionary, dano: int) -> void:
	if e.has("nid"):
		_dano_pedido.rpc_id(1, e["nid"], dano)


func fatal_remoto(e: Dictionary) -> void:
	if e.has("nid"):
		_fatal_pedido.rpc_id(1, e["nid"])


func pedir_invocar(nome: String, pos: Vector3, extra := {}) -> Dictionary:
	_invocar_pedido.rpc_id(1, nome, pos, extra)
	if _fantasma == null:
		_fantasma = ModelosVoxel.rig("goblin_catador")
		_fantasma.visible = false
		_fantasma.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(_fantasma)
	return {"rig": _fantasma}


## Cliente cruzou uma porta: o grupo inteiro vai (quem decide é o anfitrião).
func pedir_sala(destino: int, porta: String) -> void:
	if _pedido_cd > 0.0:
		return
	_pedido_cd = 1.0
	_pedir_sala.rpc_id(1, destino, porta)


func pedir_descer() -> void:
	if _pedido_cd > 0.0:
		return
	_pedido_cd = 1.5
	_pedir_descer.rpc_id(1)


# --- Anfitrião: anúncios -------------------------------------------------------------

func anunciar_sala(destino: int, porta: String) -> void:
	_enviar(&"_ir_sala", [destino, porta, m._numero])


func anunciar_descida() -> void:
	_enviar(&"_descer_grupo", [])


func enviar_evento(nome: String) -> void:
	_enviar(&"_evento", [nome])


@rpc("authority", "reliable")
func _ir_sala(destino: int, porta: String, numero: int) -> void:
	if numero != m._numero:
		m._numero = numero
		m._novo_andar()
	if _sala_id() != destino:
		m.ir_para_sala(destino, porta)


@rpc("authority", "reliable")
func _descer_grupo() -> void:
	m._descida_autorizada = true
	m._descer()


@rpc("authority", "reliable")
func _evento(nome: String) -> void:
	m.eventos.forcar(nome)


# --- Cliente: cópias dos inimigos ---------------------------------------------------

## Cliente: a sala acabou de ser montada; os inimigos de verdade vêm do anfitrião.
func sala_montada() -> void:
	if host():
		return
	for e in m.sala.inimigos:
		(e["rig"] as Node).queue_free()
	m.sala.inimigos.clear()
	_por_nid.clear()
	for rid in _projeteis:
		var p: Dictionary = _projeteis[rid]
		if is_instance_valid(p["no"]):
			(p["no"] as Node).queue_free()
	_projeteis.clear()
	var resto: Array = []
	for pend: Array in _pendentes:
		if pend[0] == _sala_id():
			_criar_copia(pend[1])
		elif pend[0] > -1:
			resto.append(pend)
	_pendentes = resto


@rpc("authority", "reliable")
func _spawn(sala_id: int, d: Dictionary) -> void:
	if sala_id != _sala_id():
		_pendentes.append([sala_id, d])
		return
	_criar_copia(d)


func _criar_copia(d: Dictionary) -> void:
	var nid: int = d["nid"]
	if _por_nid.has(nid):
		return
	var rig := ModelosVoxel.rig(d["nome"])
	rig.position = d["pos"]
	rig.rotation.y = d["rot"]
	m.sala.add_child(rig)
	var e := {"rig": rig, "nome": d["nome"], "indice": d.get("indice", -1), "nid": nid, "invasor": d.get("invasor", false)}
	m.ia.iniciar(e)
	e["afixo"] = d["afixo"]
	e["chefe"] = d["chefe"]
	e["hp"] = d["hp"]
	e["hp_max"] = d["hp_max"]
	e["titulo"] = d["titulo"]
	e["postura_max"] = d["postura_max"]
	if int(d.get("espolio", 0)) > 0:
		e["espolio"] = d["espolio"]
	rig.scale = Vector3.ONE * float(d.get("escala", 1.0))
	if e["afixo"] != "":
		rig.definir_aura(m.ia.cor_afixo(e))
	e["_rede_pos"] = rig.position
	e["_rede_rot"] = rig.rotation.y
	m.sala.inimigos.append(e)
	_por_nid[nid] = e


@rpc("authority", "unreliable_ordered")
func _inimigos(sala_id: int, dados: PackedFloat32Array) -> void:
	if sala_id != _sala_id():
		return
	var vivos := {}
	var i := 0
	while i + 8 < dados.size():
		var nid := int(dados[i])
		vivos[nid] = true
		var e: Dictionary = _por_nid.get(nid, {})
		if not e.is_empty():
			var rig: RigVoxel = e["rig"]
			e["_rede_pos"] = Vector3(dados[i + 1], dados[i + 2], dados[i + 3])
			e["_rede_rot"] = dados[i + 4]
			e["hp"] = int(dados[i + 5])
			e["hp_max"] = int(dados[i + 6])
			var flags := int(dados[i + 7])
			e["postura"] = dados[i + 8] * float(e.get("postura_max", 1.0))
			rig.andando = (flags & 1) != 0
			rig.guarda = (flags & 2) != 0
			rig.atordoado = (flags & 4) != 0
			e["atordoado_t"] = 1.0 if rig.atordoado else 0.0
			var perigo := (flags & 8) != 0
			if perigo != e.get("perigo_vis", false):
				e["perigo_vis"] = perigo
				var c: Color = IAInimigos.COR_PERIGO
				rig.definir_aura(Color(c.r, c.g, c.b, 1.4) if perigo else m.ia.cor_afixo(e))
			e["estado_ia"] = "combate" if (flags & 16) != 0 else "dormindo"
			rig.visible = (flags & 32) != 0
		i += 9
	# quem sumiu sem morrer (patrulha saiu, mímico voltou...) some daqui também
	for nid in _por_nid.keys():
		if not vivos.has(nid):
			var e: Dictionary = _por_nid[nid]
			_por_nid.erase(nid)
			m.sala.inimigos.erase(e)
			if is_instance_valid(e["rig"]):
				(e["rig"] as Node).queue_free()


func _mover_copias(delta: float) -> void:
	for e in m.sala.inimigos:
		if not e.has("_rede_pos"):
			continue
		var rig: RigVoxel = e["rig"]
		var alvo: Vector3 = e["_rede_pos"]
		if rig.position.distance_to(alvo) > 4.0:
			rig.position = alvo
		else:
			rig.position = rig.position.lerp(alvo, minf(1.0, delta * 12.0))
		rig.rotation.y = lerp_angle(rig.rotation.y, e["_rede_rot"], minf(1.0, delta * 12.0))


@rpc("authority", "reliable")
func _acao_inimigo(sala_id: int, nid: int, tipo: int, estado: int) -> void:
	if sala_id != _sala_id() or not _por_nid.has(nid):
		return
	_aplicar_acao(_por_nid[nid]["rig"], tipo, estado)


@rpc("authority", "reliable")
func _morte(sala_id: int, nid: int, um_golpe: bool, dir: Vector3) -> void:
	if sala_id != _sala_id() or not _por_nid.has(nid):
		return
	var e: Dictionary = _por_nid[nid]
	_por_nid.erase(nid)
	e["_um_golpe"] = um_golpe
	e["_dir_golpe"] = dir
	m.matar_copia(e)


# --- Avisos visuais (marcas, projéteis, ondas) -------------------------------------

func enviar_marca(linha: bool, pos: Vector3, raio_ou_dir: Variant, comp: float, tempo: float, perigo: bool) -> void:
	_enviar(&"_marca", [_sala_id(), linha, pos, raio_ou_dir, comp, tempo, perigo])


@rpc("authority", "reliable")
func _marca(sala_id: int, linha: bool, pos: Vector3, raio_ou_dir: Variant, comp: float, tempo: float, perigo: bool) -> void:
	if sala_id != _sala_id():
		return
	var no: Node3D
	if linha:
		no = m.ia._marca_linha(pos, raio_ou_dir, comp, tempo, perigo)
	else:
		no = m.ia._marca_chao(pos, raio_ou_dir, tempo, perigo)
	var ref: WeakRef = weakref(no)
	get_tree().create_timer(tempo + 0.25).timeout.connect(func():
		var n := ref.get_ref() as Node
		if n:
			n.queue_free())


func enviar_projetil(p: Dictionary, origem: Vector3, tam: float) -> int:
	var rid := _proximo_rid
	_proximo_rid += 1
	_enviar(&"_projetil", [_sala_id(), rid, origem, p["vel"], p["elemento"], tam, p["perigo"], p["vida"]])
	return rid


func fim_projetil(rid: int) -> void:
	_enviar(&"_projetil_fim", [_sala_id(), rid])


@rpc("authority", "reliable")
func _projetil(sala_id: int, rid: int, origem: Vector3, vel: Vector3, el: String, tam: float, perigo: bool, vida: float) -> void:
	if sala_id != _sala_id():
		return
	var cor: Color = IAInimigos.COR_ELEM.get(el, IAInimigos.COR_ELEM[""])
	var no := Node3D.new()
	var bola := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.13 * tam
	esfera.height = 0.26 * tam
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = 7.0
	esfera.material = mat
	bola.mesh = esfera
	no.add_child(bola)
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 2.2
	luz.omni_range = 2.6
	no.add_child(luz)
	if perigo:
		var anel := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.22 * tam
		tor.outer_radius = 0.28 * tam
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = IAInimigos.COR_PERIGO * 3.0
		tor.material = mt
		anel.mesh = tor
		no.add_child(anel)
	m.sala.add_child(no)
	no.global_position = origem
	_projeteis[rid] = {"no": no, "vel": vel, "vida": vida}
	Som.tocar("projetil_" + (el if el in ["fogo", "gelo"] else "lanca"), origem, -3.0)


@rpc("authority", "reliable")
func _projetil_fim(sala_id: int, rid: int) -> void:
	if sala_id != _sala_id() or not _projeteis.has(rid):
		return
	var p: Dictionary = _projeteis[rid]
	_projeteis.erase(rid)
	if is_instance_valid(p["no"]):
		var pos: Vector3 = (p["no"] as Node3D).global_position
		m._explosao(pos, ["fogo"], 0.4)
		Som.tocar("projetil_impacto", pos, -5.0)
		(p["no"] as Node).queue_free()


func _mover_projeteis(delta: float) -> void:
	for rid in _projeteis.keys():
		var p: Dictionary = _projeteis[rid]
		var no: Node3D = p["no"]
		p["vida"] -= delta
		if not is_instance_valid(no) or p["vida"] <= 0.0:
			if is_instance_valid(no):
				no.queue_free()
			_projeteis.erase(rid)
			continue
		no.global_position += p["vel"] * delta


func enviar_onda(centro: Vector3, at: Dictionary) -> void:
	_enviar(&"_onda", [_sala_id(), centro, {"elemento": at.get("elemento", ""), "raio": at.get("raio", 1.0), "dano": at.get("dano", 1)}])


@rpc("authority", "reliable")
func _onda(sala_id: int, centro: Vector3, at: Dictionary) -> void:
	if sala_id == _sala_id():
		m.ia._onda(centro, at)
