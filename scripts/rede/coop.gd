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
const TAXA_INIMIGOS := 1.0 / 20.0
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
## Tocha do grupo: id de quem carrega (-1 = ninguém).
var tocha_id := -1
## Baú do grupo (cópia em todos; quem manda é o anfitrião).
var bau: Array = []
## Votos de porta (anfitrião): id -> {"destino", "porta", "t"}
var votos: Dictionary = {}
var _luzes_voto: Array = []
## Aparos recentes por inimigo (anfitrião): nid -> {id: tempo}
var _aparos: Dictionary = {}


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
		if not votos.is_empty():
			_votos_vencidos()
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
	var armas_bolsa: Array = []
	for it: Dictionary in m.bolsa.itens:
		if Itens.categoria(it) == "arma" and armas_bolsa.size() < 6:
			armas_bolsa.append(it)
	var visual := {"arma": j.arma, "duas": j.duas_maos, "bolso": m._arma(), "escudo": m._escudo(), "usando": m._usando_arma(), "escudo_braco": m._escudo_ativo(),
		"capacete": m.bolsa.equipado["capacete"], "amuleto": m.bolsa.equipado["amuleto"], "bolsa_eq": m.bolsa.equipado["bolsa"], "armas_bolsa": armas_bolsa}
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
	if (rig.morto or rig.deitado) and not a["morto"]:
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
	rig.escudo_braco = false
	var bolso: Dictionary = v.get("bolso", {})
	if not bolso.is_empty() and Itens.BASES.has(bolso.get("base", "")):
		a["equip"].append(ModelosItens.prender(rig, bolso, v.get("usando", false)))
	var esc: Dictionary = v.get("escudo", {})
	if not esc.is_empty() and Itens.BASES.has(esc.get("base", "")):
		a["equip"].append(ModelosItens.prender_escudo(rig, esc, v.get("escudo_braco", false)))
	# o resto do que o amigo usa também aparece nele
	var cap: Dictionary = v.get("capacete", {})
	if not cap.is_empty() and Itens.BASES.has(cap.get("base", "")) and rig.no_parte("cabeca"):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(cap)
		mi.scale = Vector3.ONE * 0.78
		mi.position = Vector3(0, -0.06, 0.48) if cap["base"] == "mascara_visor" else Vector3(0, 0.3, 0.0)
		rig.no_parte("cabeca").add_child(mi)
		a["equip"].append(mi)
	var amu: Dictionary = v.get("amuleto", {})
	if not amu.is_empty() and Itens.BASES.has(amu.get("base", "")) and rig.no_parte("tronco"):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(amu)
		mi.scale = Vector3.ONE * 0.3
		mi.position = Vector3(0, 0.05, 0.24)
		rig.no_parte("tronco").add_child(mi)
		a["equip"].append(mi)
	var armas: Array = v.get("armas_bolsa", [])
	if rig.no_parte("bolsa"):
		for i in armas.size():
			var it: Dictionary = armas[i]
			if not Itens.BASES.has(it.get("base", "")):
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = ModelosItens.malha(it)
			var leque := (i - (armas.size() - 1) * 0.5) * 0.45
			mi.position = Vector3(0, -0.25, -0.3) + Vector3(leque * 0.35, -0.05, -0.05)
			mi.rotation = Vector3(-0.55, 0, -leque)
			mi.scale = Vector3.ONE * 0.85
			rig.no_parte("bolsa").add_child(mi)
			a["equip"].append(mi)


## Amigo embaixo do ponteiro (id, ou 0): mostra o que ele tem equipado.
func colega_sob_mouse(ponto: Vector3) -> int:
	for id in avatares:
		var a: Dictionary = avatares[id]
		if a["sala"] != _sala_id():
			continue
		var p: Vector3 = (a["rig"] as Node3D).position
		if Vector2(p.x - ponto.x, p.z - ponto.z).length() < 0.8:
			return id
	return 0


func texto_equipamento(id: int) -> String:
	var a: Dictionary = avatares.get(id, {})
	var v: Dictionary = a.get("visual", {})
	var linhas: Array[String] = ["[b]%s[/b]  [color=#9aa3b2]vida %d/%d[/color]" % [Rede.jogadores.get(id, {}).get("nome", "Companheiro"), int(a.get("vida", 0)), int(a.get("vida_max", 0))]]
	for par: Array in [["Mão", "bolso"], ["Escudo", "escudo"], ["Cabeça", "capacete"], ["Pescoço", "amuleto"], ["Bolsa", "bolsa_eq"]]:
		var it: Dictionary = v.get(par[1], {})
		if it.is_empty():
			linhas.append("[color=#6a7080]%s: —[/color]" % par[0])
		else:
			linhas.append("[color=#9aa3b2]%s:[/color] [color=#%s]%s[/color]" % [par[0], Itens.cor_raridade(int(it.get("raridade", 0))).to_html(false), it.get("nome", "?")])
	var armas: Array = v.get("armas_bolsa", [])
	if not armas.is_empty():
		var nomes: Array[String] = []
		for it: Dictionary in armas:
			nomes.append("[color=#%s]%s[/color]" % [Itens.cor_raridade(int(it.get("raridade", 0))).to_html(false), it.get("nome", "?")])
		linhas.append("[color=#9aa3b2]Na bolsa:[/color] " + ", ".join(nomes))
	return "\n".join(linhas)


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
		4: rig.passo_golpe = estado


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
		var farol_a: SpotLight3D = a["farol"]
		farol_a.visible = aqui and m.sala and m.sala.escuro and not a["morto"]
		farol_a.spot_range = 15.0 if tocha_id == id else (5.0 if tocha_id != -1 else 9.0)
		farol_a.light_energy = 7.5 if tocha_id == id else (2.8 if tocha_id != -1 else 5.0)
		if not aqui:
			continue
		var alvo: Vector3 = a["pos"]
		if rig.position.distance_to(alvo) > 3.0:
			rig.position = alvo
		else:
			rig.position = rig.position.lerp(alvo, minf(1.0, delta * 14.0))
		rig.rotation.y = lerp_angle(rig.rotation.y, a["rot"], minf(1.0, delta * 14.0))
		# caído: o corpo fica no chão, visível, para carregar até a fogueira
		rig.deitar(a["morto"])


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
		registrar_aparo(e, multiplayer.get_remote_sender_id())


# --- Golpe em dupla: dois aparos no mesmo bicho quase juntos ------------------------

func registrar_aparo(e: Dictionary, id: int) -> void:
	if not host() or not e.has("nid"):
		return
	var nid: int = e["nid"]
	var agora: float = m._tempo
	var lista: Dictionary = _aparos.get(nid, {})
	lista[id] = agora
	_aparos[nid] = lista
	var outros := 0
	for quem in lista:
		if quem != id and agora - float(lista[quem]) < 0.9:
			outros += 1
	if outros == 0:
		return
	_aparos.erase(nid)
	var rig: RigVoxel = e["rig"]
	var dano := maxi(6, roundi(float(e["hp_max"]) * 0.35))
	m.ia.ganhar_postura(e, 999.0)
	m.aplicar_ferida(e, Vector3.FORWARD, dano, true, 3.0, true, {}, 0)
	_dupla(rig.position)
	_enviar(&"_dupla", [rig.position])


@rpc("authority", "reliable")
func _dupla(pos: Vector3) -> void:
	m.flutuante(pos + Vector3(0, 2.8, 0), "GOLPE EM DUPLA!", Color("#ffd27a"))
	m._explosao(pos + Vector3(0, 1.0, 0), ["fogo", "gelo"], 1.8)
	m.tremer(0.8)
	Som.tocar("postura_quebrada", pos, 0.0, 0.8)


# --- Rio de lava -------------------------------------------------------------------

func enviar_lava(k: String, estado: String) -> void:
	_enviar(&"_lava", [_sala_id(), k, estado])


@rpc("any_peer", "reliable")
func _lava(sala_id: int, k: String, estado: String) -> void:
	if sala_id == _sala_id():
		m.ideias.lava_remota(k, estado)


# --- Caído: carregar até a fogueira ------------------------------------------------------

func carregar(id: int, sim: bool) -> void:
	if avatares.has(id):
		_carregar.rpc_id(id, sim)


@rpc("any_peer", "reliable")
func _carregar(sim: bool) -> void:
	if sim:
		m.ideias.ser_carregado(multiplayer.get_remote_sender_id())
	else:
		m.ideias.ser_largado()


func reviver(id: int) -> void:
	if avatares.has(id):
		_reviver.rpc_id(id)


@rpc("any_peer", "reliable")
func _reviver() -> void:
	m.ideias.ser_revivido()


# --- Baú do grupo -----------------------------------------------------------------------

func bau_por(it: Dictionary) -> void:
	if host():
		_bau_add(it)
	else:
		_bau_por_req.rpc_id(1, it)


@rpc("any_peer", "reliable")
func _bau_por_req(it: Dictionary) -> void:
	if host():
		_bau_add(it)


func _bau_add(it: Dictionary) -> void:
	bau.append(it)
	_enviar(&"_bau_sync", [bau])
	m.ideias.bau_mudou()


func bau_tirar(i: int, nome: String) -> void:
	if host():
		var it := _bau_remover(i, nome)
		if not it.is_empty():
			m.ideias.receber_item(it)
	else:
		_bau_tirar_req.rpc_id(1, i, nome)


@rpc("any_peer", "reliable")
func _bau_tirar_req(i: int, nome: String) -> void:
	if not host():
		return
	var it := _bau_remover(i, nome)
	if not it.is_empty():
		_bau_entregar.rpc_id(multiplayer.get_remote_sender_id(), it)


func _bau_remover(i: int, nome: String) -> Dictionary:
	if i < 0 or i >= bau.size() or bau[i].get("nome", "") != nome:
		return {}
	var it: Dictionary = bau[i]
	bau.remove_at(i)
	_enviar(&"_bau_sync", [bau])
	m.ideias.bau_mudou()
	return it


@rpc("authority", "reliable")
func _bau_entregar(it: Dictionary) -> void:
	m.ideias.receber_item(it)


@rpc("authority", "reliable")
func _bau_sync(lista: Array) -> void:
	bau = lista
	m.ideias.bau_mudou()


# --- Tocha do grupo ----------------------------------------------------------------------

func alternar_tocha() -> void:
	var eu := meu_id()
	if tocha_id != -1 and tocha_id != eu:
		m._avisar_item("%s está com a tocha" % Rede.jogadores.get(tocha_id, {}).get("nome", "Alguém"))
		return
	var novo := -1 if tocha_id == eu else eu
	if host():
		_definir_tocha(novo)
	else:
		_pedir_tocha.rpc_id(1, novo)


@rpc("any_peer", "reliable")
func _pedir_tocha(novo: int) -> void:
	var quem := multiplayer.get_remote_sender_id()
	if novo != -1 and novo != quem:
		return
	if tocha_id != -1 and tocha_id != quem:
		return
	_definir_tocha(novo)


func _definir_tocha(novo: int) -> void:
	_tocha(novo)
	_enviar(&"_tocha", [novo])


@rpc("authority", "call_remote", "reliable")
func _tocha(novo: int) -> void:
	tocha_id = novo
	for id in avatares:
		var a: Dictionary = avatares[id]
		if a.has("tocha_luz") and is_instance_valid(a["tocha_luz"]):
			(a["tocha_luz"] as Node).queue_free()
			a.erase("tocha_luz")
		if id == novo:
			var l := OmniLight3D.new()
			l.light_color = Color("#ffb060")
			l.light_energy = 2.4
			l.omni_range = 6.5
			l.position = Vector3(0.3, 2.0, 0.2)
			(a["rig"] as Node3D).add_child(l)
			a["tocha_luz"] = l
	var nome: String = Rede.jogadores.get(novo, {}).get("nome", "")
	if novo == -1:
		m._avisar_item("A tocha do grupo foi largada")
	elif novo == meu_id():
		m._avisar_item("Você carrega a tocha: luz grande, golpes mais fracos (-30%)")
	else:
		m._avisar_item("%s carrega a tocha: seu farol fraco, seus golpes mais fortes (+15%%)" % nome)
	m.ideias.tocha_mudou(novo == meu_id())


# --- Votação de porta ------------------------------------------------------------------------

## Alguém entrou numa porta. Quando todos que estão de pé votarem, a mais votada abre.
func votar(id: int, destino: int, porta: String) -> void:
	if not host():
		return
	if votos.has(id) and votos[id]["destino"] == destino:
		votos[id]["visto"] = m._tempo
	else:
		votos[id] = {"destino": destino, "porta": porta, "t": m._tempo, "visto": m._tempo}
	_contar_votos()


## Grupo de 3+ com alguém enrolando: depois de 15 s, a MAIORIA basta.
## Em dupla nunca força: ninguém é puxado de sala sem ir até a porta.
func _votos_vencidos() -> void:
	var mais_velho := 0.0
	for id in votos:
		mais_velho = maxf(mais_velho, m._tempo - float(votos[id]["t"]))
	if mais_velho < 15.0:
		return
	var de_pe := 0
	for a in alvos():
		if not a["morto"]:
			de_pe += 1
	if de_pe >= 3 and votos.size() * 2 > de_pe:
		_contar_votos(true)


func _contar_votos(forcar := false) -> void:
	var de_pe := 0
	for a in alvos():
		if not a["morto"]:
			de_pe += 1
	for id in votos.keys():
		# voto some se a pessoa saiu da porta faz tempo
		if m._tempo - float(votos[id].get("visto", votos[id]["t"])) > 6.0:
			votos.erase(id)
	var contagem: Dictionary = {}
	for id in votos:
		var d: int = votos[id]["destino"]
		contagem[d] = int(contagem.get(d, 0)) + 1
	_mostrar_votos(contagem)
	_enviar(&"_votos", [contagem, de_pe])
	if votos.size() < maxi(1, de_pe) and not forcar:
		var falta := maxi(1, de_pe) - votos.size()
		m._avisar_item("Esperando o grupo na porta  ·  falta%s %d" % ["m" if falta > 1 else "", falta])
		return
	var melhor := -1
	var mais := -1
	for d in contagem:
		if int(contagem[d]) > mais:
			mais = int(contagem[d])
			melhor = d
	var porta := ""
	for id in votos:
		if votos[id]["destino"] == melhor:
			porta = votos[id]["porta"]
	votos.clear()
	_mostrar_votos({})
	_enviar(&"_votos", [{}, de_pe])
	m.ir_para_sala(melhor, porta)


@rpc("authority", "reliable")
func _votos(contagem: Dictionary, de_pe: int) -> void:
	_mostrar_votos(contagem)
	var total := 0
	for d in contagem:
		total += int(contagem[d])
	if total > 0 and total < de_pe:
		if m.sala and m.sala.saida(m.jogador.position) != "":
			m._avisar_item("Esperando o grupo na porta  ·  %d de %d" % [total, de_pe])
		else:
			m._avisar_item("Seu grupo está esperando na porta das brasas  ·  %d de %d" % [total, de_pe])


## Brasas na porta mais votada (sinal no mundo, sem texto).
func _mostrar_votos(contagem: Dictionary) -> void:
	for l in _luzes_voto:
		if is_instance_valid(l):
			(l as Node).queue_free()
	_luzes_voto.clear()
	if m.sala == null:
		return
	for dir: String in Sala.DIRS:
		if not m.sala.tem_porta(dir):
			continue
		var destino: int = m.sala.def["portas"][dir]
		var n := int(contagem.get(destino, 0))
		if n == 0:
			continue
		var luz := OmniLight3D.new()
		luz.light_color = Color("#ffb347")
		luz.light_energy = 1.5 + 1.5 * n
		luz.omni_range = 3.5
		luz.position = m.sala.pos_porta(dir) + Vector3(0, 1.4, 0)
		m.sala.add_child(luz)
		var fx: CPUParticles3D = m._fx("fogo", "aura", 0.6 + 0.4 * n)
		fx.position = m.sala.pos_porta(dir) + Vector3(0, 0.5, 0)
		m.sala.add_child(fx)
		_luzes_voto.append(luz)
		_luzes_voto.append(fx)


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
	_tocha.rpc_id(id, tocha_id)
	_bau_sync.rpc_id(id, bau)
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
	if porta == "":
		# elevador: vai direto
		m.ir_para_sala(destino, porta)
	else:
		votar(multiplayer.get_remote_sender_id(), destino, porta)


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
	votos.clear()
	_luzes_voto.clear()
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
			var nova := Vector3(dados[i + 1], dados[i + 2], dados[i + 3])
			# velocidade estimada entre pacotes: prevê o caminho até o próximo
			if e.has("_rede_pos"):
				var dt := maxf(0.02, m._tempo - float(e.get("_rede_t", m._tempo - TAXA_INIMIGOS)))
				var v: Vector3 = (nova - (e["_rede_pos"] as Vector3)) / dt
				v.y = 0.0
				if v.length() > 12.0:
					v = Vector3.ZERO
				e["_rede_vel"] = (e.get("_rede_vel", Vector3.ZERO) as Vector3).lerp(v, 0.6)
			e["_rede_t"] = m._tempo
			e["_rede_pos"] = nova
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
		# posição do anfitrião + um pouco da velocidade (pacote atrasado ou perdido
		# não faz o bicho parar e depois pular)
		var atraso := clampf(m._tempo - float(e.get("_rede_t", m._tempo)), 0.0, 0.2)
		var alvo: Vector3 = (e["_rede_pos"] as Vector3) + (e.get("_rede_vel", Vector3.ZERO) as Vector3) * atraso
		var dist := rig.position.distance_to(alvo)
		if dist > 6.0:
			rig.position = alvo
		else:
			# longe: alcança mais rápido, mas sempre deslizando
			rig.position = rig.position.lerp(alvo, minf(1.0, delta * (10.0 + dist * 6.0)))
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
	_enviar(&"_projetil", [_sala_id(), rid, origem, p["vel"], p["elemento"], tam, p["perigo"], p["vida"], String(p.get("forma", "bola"))])
	return rid


func fim_projetil(rid: int) -> void:
	_enviar(&"_projetil_fim", [_sala_id(), rid])


@rpc("authority", "reliable")
func _projetil(sala_id: int, rid: int, origem: Vector3, vel: Vector3, el: String, tam: float, perigo: bool, vida: float, forma: String) -> void:
	if sala_id != _sala_id():
		return
	var no: Node3D = m.ia.variados.visual_projetil(forma, el, tam, perigo)
	m.sala.add_child(no)
	no.global_position = origem
	if forma in ["lamina", "agulha", "lanca", "cometa", "cranio", "onda", "lingote"]:
		no.rotation.y = atan2(vel.x, vel.z)
	_projeteis[rid] = {"no": no, "vel": vel, "vida": vida}
	Som.tocar("projetil_" + (el if el in ["fogo", "gelo"] else "lanca"), origem, -3.0)


func projetil_vel(rid: int, pos: Vector3, vel: Vector3) -> void:
	_enviar(&"_projetil_vel", [_sala_id(), rid, pos, vel])


@rpc("authority", "reliable")
func _projetil_vel(sala_id: int, rid: int, pos: Vector3, vel: Vector3) -> void:
	if sala_id != _sala_id() or not _projeteis.has(rid):
		return
	var p: Dictionary = _projeteis[rid]
	p["vel"] = vel
	p["vida"] = maxf(float(p["vida"]), 2.5)
	if is_instance_valid(p["no"]):
		(p["no"] as Node3D).global_position = pos
		if vel.length() > 0.1:
			(p["no"] as Node3D).rotation.y = atan2(vel.x, vel.z)


## Parede secreta quebrada: abre para todo mundo (na sala ou no mapa do andar).
func enviar_secreta(dir: String) -> void:
	_enviar(&"_secreta", [_sala_id(), dir])


@rpc("any_peer", "reliable")
func _secreta(sala_id: int, dir: String) -> void:
	if m.sala and sala_id == _sala_id():
		for ps: Dictionary in m.sala.paredes_secretas:
			if ps["dir"] == dir:
				m._quebrar_secreta(dir, true)
				return
		return
	var salas: Array = m.andar.get("salas", [])
	if sala_id < 0 or sala_id >= salas.size():
		return
	var sd: Dictionary = salas[sala_id]
	if not sd.has("secretas_abertas"):
		sd["secretas_abertas"] = {}
	sd["secretas_abertas"][dir] = true
	var outro: int = sd["portas"].get(dir, -1)
	if outro >= 0 and outro < salas.size():
		var od: Dictionary = salas[outro]
		if not od.has("secretas_abertas"):
			od["secretas_abertas"] = {}
		od["secretas_abertas"][GeradorAndar.OPOSTA[dir]] = true


## Caixote quebrado: quebra para todos (cada um sorteia o próprio saque).
func enviar_caixote(k: int) -> void:
	_enviar(&"_caixote", [_sala_id(), k])


@rpc("any_peer", "reliable")
func _caixote(sala_id: int, k: int) -> void:
	if m.sala and sala_id == _sala_id():
		for cx: Dictionary in m.sala.caixotes:
			if int(cx["k"]) == k:
				m._quebrar_caixote(cx, true)
				return
		return
	var salas: Array = m.andar.get("salas", [])
	if sala_id >= 0 and sala_id < salas.size():
		var sd: Dictionary = salas[sala_id]
		if not sd.has("caixotes_quebrados"):
			sd["caixotes_quebrados"] = []
		if not (sd["caixotes_quebrados"] as Array).has(k):
			sd["caixotes_quebrados"].append(k)


func enviar_fx_var(nome: String, d: Dictionary) -> void:
	_enviar(&"_fx_var", [_sala_id(), nome, d])


@rpc("authority", "reliable")
func _fx_var(sala_id: int, nome: String, d: Dictionary) -> void:
	if sala_id == _sala_id():
		m.ia.variados.fx_local(nome, d)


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
