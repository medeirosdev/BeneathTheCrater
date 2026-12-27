class_name IAInimigos
extends Node
## IA dos inimigos no combate de postura: percepção (furtividade), distância,
## golpes com aviso, projéteis, áreas marcadas no chão, guarda e postura.
##
## Cada inimigo é o Dictionary de Sala.inimigos; esta classe acrescenta os
## campos de combate (hp_max, postura, estado_ia, fase...). A Exploracao chama
## processar() a cada quadro e golpe_do_jogador() quando acerta alguém.

const E := RigVoxel.Estado
const COR_PERIGO := Color(1.0, 0.12, 0.08)
const COR_AVISO := Color(1.0, 0.75, 0.25)
const COR_ELEM := {
	"fogo": Color(1.0, 0.45, 0.1), "gelo": Color(0.45, 0.85, 1.0),
	"meteoro": Color(1.0, 0.35, 0.15), "abismo": Color(0.7, 0.3, 1.0), "": Color(1.0, 0.85, 0.5),
	"agua": Color(0.3, 0.9, 0.85), "esporo": Color(0.8, 0.6, 1.0), "eletrico": Color(1.0, 0.3, 0.2),
}
const VEL_INVESTIDA := 9.0
## Campeões: inimigos de elite com um poder extra (nome, cor da aura).
const AFIXOS := {
	"veloz": {"nome": "Veloz", "cor": Color(0.4, 1.0, 0.55), "texto": "anda e ataca mais rápido"},
	"blindado": {"nome": "Blindado", "cor": Color(0.75, 0.8, 0.95), "texto": "postura de pedra, ergue a guarda"},
	"furioso": {"nome": "Furioso", "cor": Color(1.0, 0.25, 0.1), "texto": "fica selvagem com pouca vida"},
	"vampirico": {"nome": "Vampírico", "cor": Color(0.85, 0.1, 0.35), "texto": "cura quando te fere"},
	"gelido": {"nome": "Gélido", "cor": Color(0.45, 0.85, 1.0), "texto": "cada golpe te deixa lento"},
	"explosivo": {"nome": "Explosivo", "cor": Color(1.0, 0.6, 0.1), "texto": "explode ao morrer"},
	"sombrio": {"nome": "Sombrio", "cor": Color(0.6, 0.3, 1.0), "texto": "some e reaparece nas suas costas"},
}

## A cena de exploração (jogador, sala, receber_golpe, efeitos).
var m: Node
var projeteis: Array[Dictionary] = []
var _marcas: Array[Node3D] = []
var _ultimo_corpo := -10.0
## Raios, fissuras, sopros, anéis, minas, saltos... (AtaquesVariados)
var variados: AtaquesVariados


## Desaceleração do empurrão dos golpes (m/s²).
const FREIO_KB := 16.0
## Os inimigos andam mais rápido para acompanhar o explorador ágil.
const ESCALA_VEL := 1.35


func _init(mundo: Node) -> void:
	variados = AtaquesVariados.new(self, mundo)
	add_child(variados)
	m = mundo


# --- Alvo (co-op: cada inimigo caça o explorador vivo mais perto) -------------------

var _alvo: Node3D
var _alvo_id := 0


func mirar_id(id: int) -> void:
	_alvo_id = id
	_alvo = m.coop.no_de(id) if m.coop else m.jogador


func _mirar(e: Dictionary) -> void:
	if m.coop == null:
		_alvo = m.jogador
		_alvo_id = 0
		return
	if m._tempo >= e.get("alvo_ate", 0.0):
		var rig: RigVoxel = e["rig"]
		var melhor := INF
		var escolhido := 0
		for a in m.coop.alvos():
			if a["morto"]:
				continue
			var d: float = (a["no"] as Node3D).position.distance_to(rig.position)
			if d < melhor:
				melhor = d
				escolhido = a["id"]
		e["alvo_id"] = escolhido
		e["alvo_ate"] = m._tempo + 1.2
	mirar_id(e.get("alvo_id", 0))


func _pos_alvo() -> Vector3:
	return (_alvo if is_instance_valid(_alvo) else m.jogador).position


func _alvo_morto() -> bool:
	if _alvo_id == 0 or m.coop == null:
		return m._morto
	return m.coop.avatares.get(_alvo_id, {}).get("morto", true)


func _alvo_agachado() -> bool:
	if _alvo_id == 0 or m.coop == null:
		return m.agachado
	return is_instance_valid(_alvo) and (_alvo as RigVoxel).agachado


func _todos_mortos() -> bool:
	return m.coop.todos_mortos() if m.coop else m._morto


func _golpe_id(id: int, g: Dictionary) -> String:
	return m.coop.golpe_em(id, g) if m.coop else m.receber_golpe(g)


func _golpe_area(centro: Vector3, raio: float, g: Dictionary) -> void:
	if m.coop:
		m.coop.golpe_area(centro, raio, g)
	elif Vector2(m.jogador.position.x - centro.x, m.jogador.position.z - centro.z).length() <= raio:
		m.receber_golpe(g)


func _quem_em(chao: Vector3, raio: float) -> int:
	if m.coop:
		return m.coop.jogador_em(chao, raio)
	return 0 if Vector2(m.jogador.position.x - chao.x, m.jogador.position.z - chao.z).length() < raio else -1


## Golpe de área: acerta cada explorador dentro do raio.
func _acertar_area(e: Dictionary, at: Dictionary, centro: Vector3) -> void:
	if m.coop == null:
		if _dist_jogador(centro) <= at["raio"]:
			_acertar(e, at)
		return
	for a in m.coop.alvos():
		var p: Vector3 = (a["no"] as Node3D).position
		if not a["morto"] and Vector2(p.x - centro.x, p.z - centro.z).length() <= at["raio"]:
			mirar_id(a["id"])
			_acertar(e, at)


# --- Preparação --------------------------------------------------------------------

func iniciar(e: Dictionary) -> void:
	if e.has("perfil"):
		return
	var p := PerfisInimigos.de(e["nome"])
	var n: int = m.sala.def.get("andar", 1)
	var invasor: bool = e.get("invasor", false)
	var chefe: bool = (m.sala.def["tipo"] == "escada" and e.get("indice", -1) == 0) or invasor
	var esc_hp := 1.75 * (1.0 + 0.35 * (n - 1))
	p = p.duplicate(true)
	p["vel"] = p.get("vel", 1.4) * ESCALA_VEL
	e["perfil"] = p
	e["chefe"] = chefe
	e["hp_max"] = roundi(p["hp"] * esc_hp * (1.0 if invasor else (2.2 if chefe else 1.0)))
	e["postura_max"] = p["postura"] * 1.2 * (1.0 + 0.08 * (n - 1)) * (1.4 if chefe else 1.0)
	e["postura"] = 0.0
	e["t_postura"] = 0.0
	e["mult_dano"] = 1.5 * (1.0 + 0.2 * (n - 1))
	e["mult_aviso"] = maxf(0.72, 1.0 - 0.045 * (n - 1))
	e["mult_recarga"] = maxf(0.65, 1.0 - 0.06 * (n - 1))
	e["afixo"] = ""
	# campeões: mais comuns a cada andar (o andar de elite também conta)
	var chance := 0.1 + 0.07 * (n - 1) + (0.25 if m.sala.def.get("elite", false) else 0.0)
	if not chefe and _rng_elite(e) < chance:
		var chaves := AFIXOS.keys()
		var afixo: String = chaves[int(_rng_elite(e, 7) * chaves.size()) % chaves.size()]
		e["afixo"] = afixo
		e["hp_max"] = roundi(e["hp_max"] * 1.7)
		e["postura_max"] *= 1.3
		e["mult_dano"] *= 1.25
		match afixo:
			"veloz":
				p["vel"] = p.get("vel", 1.4) * 1.45
				e["mult_recarga"] *= 0.65
				e["mult_aviso"] *= 0.88
			"blindado":
				e["postura_max"] *= 1.6
				p["guarda"] = minf(0.85, p.get("guarda", 0.0) + 0.4)
				p["apara"] = minf(0.5, p.get("apara", 0.0) + 0.2)
				p["leve"] = false
			"sombrio":
				p["ataques"] = p["ataques"] + [{"nome": "passo sombrio", "tipo": "teleporte", "aviso": 0.55, "dist_min": 2.5, "dano": 3, "alcance": 1.7, "recarga": 3.5, "peso": 2}]
		var rig0: RigVoxel = e["rig"]
		rig0.scale = Vector3.ONE * 1.15
	e["hp"] = e["hp_max"]
	e["estado_ia"] = "dormindo"
	e["suspeita"] = 0.0
	e["alerta_t"] = 0.0
	e["fase"] = ""
	e["t_fase"] = 0.0
	e["recarga"] = randf_range(0.6, 1.4)
	e["lado"] = 1.0 if randf() < 0.5 else -1.0
	e["t_lado"] = randf_range(1.5, 3.0)
	e["guarda_t"] = 0.0
	e["atordoado_t"] = 0.0
	e["flinch_t"] = 0.0
	e["perigo_vis"] = false
	e["ataque_visto"] = -1
	e["titulo"] = CriaturasVoxel.INFO[e["nome"]]["titulo"]
	if e["afixo"] != "":
		e["titulo"] += " " + AFIXOS[e["afixo"]]["nome"]
	e["furia"] = false
	e["fase_chefe"] = 1
	e["invuln_t"] = 0.0
	e["covarde"] = CriaturasVoxel.INFO[e["nome"]]["grupo"] == "Goblins" and not chefe
	e["fugindo"] = ""
	e["finta_t"] = 0.0
	e["salto_t"] = randf_range(1.0, 3.0)
	e["grupo"] = CriaturasVoxel.INFO[e["nome"]]["grupo"]
	# astúcia: chance de ler o jogador (esquivar, punir, quebrar combo); sobe com o andar
	e["astucia"] = clampf(0.3 + 0.07 * (n - 1) + (0.2 if chefe else 0.0) + (0.15 if e["afixo"] != "" else 0.0), 0.0, 0.85)
	e["esquiva_cd"] = randf_range(1.0, 2.5)
	e["dash_cd"] = randf_range(0.8, 2.0)
	e["esquiva_t"] = 0.0
	e["hits"] = 0
	e["t_hit"] = -10.0
	e["preso_t"] = 0.0
	e["tiro_visto"] = -1
	e["contorna_t"] = 0.0
	e["olhar_t"] = randf_range(2.0, 5.0)


## Sorteio fixo por inimigo (mesma seed = mesmos campeões).
func _rng_elite(e: Dictionary, sal := 0) -> float:
	var h := hash([m._seed, m.sala.def["id"], e.get("indice", 0), sal])
	return float(abs(h) % 10000) / 10000.0


func cor_afixo(e: Dictionary) -> Color:
	if e.get("afixo", "") == "":
		return Color(0, 0, 0, 0)
	return AFIXOS[e["afixo"]]["cor"]


## Chamado pela Exploracao quando o inimigo morre (afixo explosivo).
func ao_morrer(e: Dictionary) -> void:
	var fim: Dictionary = e.get("perfil", {}).get("ao_morrer", {})
	if fim.has("divide"):
		var onde: Vector3 = (e["rig"] as RigVoxel).position
		for i in fim.get("n", 2):
			m.invocar(fim["divide"], onde)
	if fim.has("explode"):
		_explodir_corpo(e, fim["explode"], fim.get("dano", 3), fim.get("elemento", "fogo"), fim.get("efeitos", {}))
	if e.get("afixo", "") != "explosivo":
		return
	var rig: RigVoxel = e["rig"]
	var centro := Vector3(rig.position.x, 0, rig.position.z)
	var at := {"tipo": "area_proprio", "raio": 2.2, "dano": 4, "perigo": true, "elemento": "fogo"}
	var marca := _marca_chao(centro, 2.2, 1.1, true)
	Som.tocar("perigo", centro, 0.0)
	get_tree().create_timer(1.1).timeout.connect(func():
		if is_instance_valid(marca):
			marca.queue_free()
		if m.sala == null or _todos_mortos():
			return
		_golpe_area(centro, 2.2, {"dano": maxi(1, ceili(4 * e["mult_dano"])), "perigo": true, "origem": centro,
			"dono": {}, "tipo": "area_proprio", "elemento": "fogo", "lento": 0.0})
		m._explosao(centro + Vector3(0, 0.5, 0), ["fogo", "meteoro"], 1.3)
		Som.tocar("explosao_bolsa", centro, 0.0)
		m.tremer(0.5)
		_onda(centro, at))


## Corpo que estoura (esporos, tanque de gás, barriga em brasa): marca no chão e explode.
func _explodir_corpo(e: Dictionary, raio: float, dano: int, el: String, efeitos: Dictionary) -> void:
	var centro := Vector3((e["rig"] as RigVoxel).position.x, 0, (e["rig"] as RigVoxel).position.z)
	var marca := _marca_chao(centro, raio, 0.8, true)
	get_tree().create_timer(0.8).timeout.connect(func():
		if is_instance_valid(marca):
			marca.queue_free()
		if m.sala == null or _todos_mortos():
			return
		_golpe_area(centro, raio, {"dano": maxi(1, ceili(dano * e["mult_dano"])), "perigo": true, "origem": centro,
			"dono": e, "tipo": "area_proprio", "elemento": el, "lento": 0.0, "efeitos": efeitos})
		m._explosao(centro + Vector3(0, 0.5, 0), [el], 1.1)
		Som.tocar("explosao_bolsa", centro, -3.0)
		m.tremer(0.3))


func limpar() -> void:
	for p in projeteis:
		if is_instance_valid(p["no"]):
			(p["no"] as Node).queue_free()
	projeteis.clear()
	for mc in _marcas:
		if is_instance_valid(mc):
			mc.queue_free()
	_marcas.clear()
	variados.limpar()


func em_combate() -> bool:
	for e in m.sala.inimigos:
		if e.get("estado_ia", "") == "combate":
			return true
	return false


func chefe_ativo() -> Dictionary:
	for e in m.sala.inimigos:
		if e.get("chefe", false) and e.get("estado_ia", "") == "combate":
			return e
	return {}


# --- Laço --------------------------------------------------------------------------

func processar(delta: float) -> void:
	_projeteis(delta)
	variados.processar(delta)
	if m.sala == null:
		return
	for e in m.sala.inimigos.duplicate():
		iniciar(e)
		_mirar(e)
		var fator: float = m._estados(e, delta)
		if not m.sala.inimigos.has(e):
			_limpar_inimigo(e)
			continue
		_postura(e, delta)
		if not e["furia"] and e["estado_ia"] == "combate" and float(e["hp"]) / maxf(1.0, e["hp_max"]) < (0.5 if e["afixo"] == "furioso" else 0.3):
			_enfurecer(e)
		e["salto_t"] = maxf(0.0, e["salto_t"] - delta)
		e["esquiva_cd"] = maxf(0.0, e["esquiva_cd"] - delta)
		e["dash_cd"] = maxf(0.0, e.get("dash_cd", 1.0) - delta)
		if e.has("aura_dash_ate") and m._tempo > e["aura_dash_ate"]:
			e.erase("aura_dash_ate")
			(e["rig"] as RigVoxel).definir_aura(Color(0, 0, 0, 0))
		if not e.has("mente"):
			e["esquiva_t"] = maxf(0.0, e["esquiva_t"] - delta)
		e["contorna_t"] = maxf(0.0, e["contorna_t"] - delta)
		e["invuln_t"] = maxf(0.0, e["invuln_t"] - delta)
		if e["chefe"] and e["perfil"].has("fases") and e["estado_ia"] == "combate":
			var frac := float(e["hp"]) / maxf(1.0, e["hp_max"])
			var fase := 1
			for limiar: float in e["perfil"]["fases"]:
				if frac <= limiar:
					fase += 1
			if fase > e["fase_chefe"]:
				_mudar_fase(e, fase)
		e["alerta_t"] = maxf(0.0, e["alerta_t"] - delta)
		e["guarda_t"] = maxf(0.0, e["guarda_t"] - delta)
		var rig: RigVoxel = e["rig"]
		if e.has("kb"):
			var kb: Vector3 = e["kb"]
			var nova := rig.position + kb * delta
			if m.sala.pode_andar(nova, 0.4, rig.locomocao == RigVoxel.Locomocao.FLUTUANTE):
				rig.position = nova
				kb = kb.move_toward(Vector3.ZERO, FREIO_KB * delta)
				if m.armadilhas.perigosa_perto(rig.position, 0.7) != Vector3.INF:
					m.ideias.contra_parede(e, kb)
			else:
				m.ideias.contra_parede(e, kb)
				kb = Vector3.ZERO
			if kb.length() < 0.05:
				e.erase("kb")
			else:
				e["kb"] = kb
		rig.guarda = e["guarda_t"] > 0.0 and e["fase"] == ""
		if e["atordoado_t"] > 0.0:
			e["atordoado_t"] -= delta
			rig.atordoado = e["atordoado_t"] > 0.0
			if not rig.atordoado:
				e["postura"] = e["postura_max"] * 0.5
			rig.tocar(E.PARADO)
			continue
		if e["flinch_t"] > 0.0:
			e["flinch_t"] -= delta
			continue
		if _todos_mortos():
			if e["fase"] == "":
				rig.tocar(E.PARADO)
			_cancelar(e)
			continue
		if fator == 0.0:
			continue
		if e["estado_ia"] != "combate":
			_perceber(e, delta)
			continue
		if e.has("mente"):
			if (e["mente"] as Corrompido).pensar(delta, fator):
				continue
			if e["fase"] != "":
				_fase(e, delta * fator)
			continue
		if e["fase"] == "" and m.ideias.luz_ia(e, delta):
			continue
		if e["fase"] != "":
			_fase(e, delta * fator)
		else:
			_decidir(e, delta, fator)


## Chefe troca de fase: ruge (empurra), fica imune um instante, chama ajuda
## e libera golpes novos.
func _mudar_fase(e: Dictionary, fase: int) -> void:
	var rig: RigVoxel = e["rig"]
	e["fase_chefe"] = fase
	_cancelar(e)
	e["fase"] = "recuo"
	e["t_fase"] = 1.4
	e["invuln_t"] = 1.4
	e["atordoado_t"] = 0.0
	rig.atordoado = false
	e["postura"] = 0.0
	e["mult_recarga"] *= 0.85
	e["mult_aviso"] *= 0.93
	e["mult_dano"] *= 1.1
	rig.tocar(E.MAGIA)
	Som.tocar("alerta", rig.position, 2.0, 0.6)
	Som.tocar("explosao_bolsa", rig.position, -2.0, 0.6)
	_grunhido(e)
	m.tremer(1.0)
	var el: String = ""
	for at: Dictionary in e["perfil"]["ataques"]:
		if at.get("elemento", "") != "":
			el = at["elemento"]
			break
	m._explosao(rig.position + Vector3(0, 1.2, 0), [el if el != "" else "abismo"], 2.0)
	m.flutuante(rig.position + Vector3(0, 3.2, 0), "FASE %d" % fase if fase < 3 else "FÚRIA FINAL", Color(1, 0.35, 0.2))
	# rugido: empurra quem estiver perto
	var para: Vector3 = _pos_alvo() - rig.position
	para.y = 0.0
	if para.length() < 3.6:
		m._andar(para.normalized() * (3.6 - para.length()) * 0.8)
		m.tremer(0.6)
	# chama ajuda
	var lista: Array = e["perfil"].get("invoca", [])
	for i in mini(lista.size(), 1 + fase - 1):
		m.invocar(lista[i % lista.size()], rig.position)


func _enfurecer(e: Dictionary) -> void:
	e["furia"] = true
	var forte: bool = e["afixo"] == "furioso" or e["chefe"]
	e["mult_recarga"] *= 0.6 if forte else 0.8
	e["mult_aviso"] *= 0.85 if forte else 0.93
	e["mult_dano"] *= 1.3 if forte else 1.1
	e["perfil"]["vel"] = e["perfil"].get("vel", 1.4) * (1.3 if forte else 1.12)
	var rig: RigVoxel = e["rig"]
	Som.tocar("alerta", rig.position, 0.0, 0.7)
	_grunhido(e)
	m._explosao(rig.position + Vector3(0, 1.0, 0), ["fogo"] if forte else ["abismo"], 0.7)
	if forte:
		m.flutuante(rig.position + Vector3(0, 2.4, 0), "ENFURECIDO", Color(1, 0.3, 0.15))


## O jogador está vulnerável agora? (bebendo, atordoado, se recuperando)
func _jogador_aberto() -> bool:
	return m._bebendo or m.cambaleio > 0.0 or (m._acao_t > 0.25 and m._rolando <= 0.0)


# --- Percepção (furtividade) -------------------------------------------------------

func _perceber(e: Dictionary, delta: float) -> void:
	var rig: RigVoxel = e["rig"]
	var para: Vector3 = _pos_alvo() - rig.position
	para.y = 0.0
	var dist := para.length()
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	var visao: float = e["perfil"].get("visao", 6.0) * 1.4 * (0.6 if _alvo_agachado() else 1.0) * m.mult_visao()
	var ganho := 0.0
	if dist < visao and frente.dot(para.normalized()) > 0.05 and not _alvo_morto():
		ganho += (4.5 if dist < visao * 0.5 else 2.4) * (0.45 if _alvo_agachado() else 1.0)
	elif dist < 3.2 and not _alvo_agachado() and not _alvo_morto():
		# sente quem chega perto mesmo pelas costas (passos, respiração)
		ganho += 1.6
	if dist < m.ruido * 1.3:
		ganho += 5.0
	if ganho > 0.0:
		e["suspeita"] = minf(1.0, e["suspeita"] + ganho * delta)
		if e["estado_ia"] == "dormindo":
			e["estado_ia"] = "suspeito"
			Som.tocar("suspeita", rig.position, -8.0)
		# vira devagar na direção do que ouviu/viu
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(para.x, para.z), minf(1.0, delta * (2.0 + 5.0 * e["suspeita"])))
	elif e.has("patrulha") and e["suspeita"] < 0.3:
		_patrulhar(e, delta)
		return
	else:
		e["suspeita"] = maxf(0.0, e["suspeita"] - delta * 0.12)
		if e["suspeita"] == 0.0:
			e["estado_ia"] = "dormindo"
		# olha em volta de vez em quando
		e["olhar_t"] -= delta
		if e["olhar_t"] <= 0.0:
			e["olhar_t"] = randf_range(2.5, 6.0)
			e["olhar_alvo"] = rig.rotation.y + randf_range(-1.6, 1.6)
		if e.has("olhar_alvo"):
			rig.rotation.y = lerp_angle(rig.rotation.y, e["olhar_alvo"], minf(1.0, delta * 1.5))
	rig.tocar(E.PARADO)
	if e["suspeita"] >= 1.0:
		alertar(e)


## Patrulha: anda devagar entre pontos (e sai pela porta quando o grupo muda de sala).
func _patrulhar(e: Dictionary, delta: float) -> void:
	var rig: RigVoxel = e["rig"]
	e["suspeita"] = maxf(0.0, e["suspeita"] - delta * 0.25)
	if not e.has("rumo"):
		e["rumo"] = m.sala.ponto_livre() + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	var rumo: Vector3 = e["rumo"] - rig.position
	rumo.y = 0.0
	if rumo.length() < 0.6:
		if e.has("saindo"):
			m.patrulha_saiu(e)
			return
		e["rumo"] = m.sala.ponto_livre() + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		return
	_virar(e, rumo.normalized(), 3.0, delta)
	var antes := rig.position
	_mover(e, rumo.normalized(), e["perfil"].get("vel", 1.4) * 0.45 * delta, delta, false)
	if rig.position.distance_to(antes) < 0.0001:
		e["rumo"] = m.sala.ponto_livre() + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	rig.tocar(E.ANDAR)


## Entra em combate (e avisa os vizinhos).
func alertar(e: Dictionary, propagar := true) -> void:
	if e.get("estado_ia", "") == "combate":
		return
	iniciar(e)
	e["estado_ia"] = "combate"
	e["suspeita"] = 1.0
	e["alerta_t"] = 1.2
	e["recarga"] = maxf(e["recarga"], 0.7)
	var rig: RigVoxel = e["rig"]
	Som.tocar("alerta", rig.position, -4.0)
	_grunhido(e)
	if propagar:
		for outro in m.sala.inimigos:
			if outro != e and (outro["rig"] as RigVoxel).position.distance_to(rig.position) < 9.0:
				var o: Dictionary = outro
				get_tree().create_timer(0.35).timeout.connect(func():
					if m.sala.inimigos.has(o):
						alertar(o, false))


## Pode levar golpe furtivo: não está em combate e o jogador está perto
## (pelas costas, ou sem ter sido notado).
func furtivo(e: Dictionary) -> bool:
	if e.get("estado_ia", "dormindo") == "combate" or e.get("chefe", false):
		return false
	var rig: RigVoxel = e["rig"]
	var para: Vector3 = _pos_alvo() - rig.position
	para.y = 0.0
	if para.length() > 1.9:
		return false
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	return frente.dot(para.normalized()) < 0.2 or e.get("suspeita", 0.0) < 0.3


func pode_fatal(e: Dictionary) -> bool:
	return e.get("atordoado_t", 0.0) > 0.0 or furtivo(e)


# --- Decisão em combate --------------------------------------------------------------

func _decidir(e: Dictionary, delta: float, fator: float) -> void:
	var rig: RigVoxel = e["rig"]
	var p: Dictionary = e["perfil"]
	var para: Vector3 = _pos_alvo() - rig.position
	para.y = 0.0
	var dist := para.length()
	var dir := para.normalized() if dist > 0.01 else Vector3.FORWARD
	_virar(e, dir, p.get("giro", 4.0) * fator, delta)
	e["recarga"] -= delta * fator
	# reage ao golpe do jogador: esquiva (ágeis) ou ergue a guarda
	if m.ataque_id != e["ataque_visto"]:
		e["ataque_visto"] = m.ataque_id
		if dist < 2.9:
			if e["esquiva_cd"] <= 0.0 and randf() < e["astucia"] * (0.75 if p.get("leve", false) else 0.4) * (0.5 if e["chefe"] else 1.0):
				if _esquivar(e, dir):
					return
			if randf() < p.get("guarda", 0.0):
				e["guarda_t"] = randf_range(0.8, 1.6)
	# flecha/magia vindo na direção dele: passo para o lado
	if _tiro_vindo(e) and e["esquiva_cd"] <= 0.0 and randf() < e["astucia"]:
		if _esquivar(e, dir, true):
			return
	# carga do golpe forte: os espertos interrompem, os outros saem de perto
	if m._carregando and dist < 3.6 and not e["chefe"]:
		if e["recarga"] < 0.8 and randf() < e["astucia"] * delta * 6.0:
			e["recarga"] = minf(e["recarga"], 0.05)
		elif e["recarga"] >= 0.8 and p.get("leve", false):
			_mover(e, -dir, p.get("vel", 1.4) * fator * delta, delta, false)
			rig.tocar(E.ANDAR)
			return
	# de costas para mim? ataco antes
	var frente_j: Vector3 = m.coop.frente_de(_alvo_id) if m.coop else m._frente()
	if dist < 4.0 and frente_j.dot(-dir) < -0.35 and e["recarga"] > 0.2:
		e["recarga"] -= delta * fator * 1.5
	# isca no chão: os bichos (não os chefes) correm até ela e ficam comendo
	if m.isca_t > 0.0 and not e["chefe"] and rig.position.distance_to(m.isca_pos) < 10.0:
		var rumo: Vector3 = m.isca_pos - rig.position
		rumo.y = 0.0
		if rumo.length() > 0.8:
			_virar(e, rumo.normalized(), 8.0, delta)
			_mover(e, rumo.normalized(), p.get("vel", 1.4) * 1.3 * fator * delta, delta, false)
			rig.tocar(E.ANDAR)
		else:
			rig.tocar(E.PARADO)
			e["recarga"] = maxf(e["recarga"], 0.6)
		return
	# goblins feridos fogem para chamar reforços
	if e["fugindo"] != "":
		_fugir(e, delta, fator)
		return
	if e["covarde"] and not e.get("fuga_decidida", false) and float(e["hp"]) / maxf(1.0, e["hp_max"]) < 0.45:
		e["fuga_decidida"] = true
		if randf() < 0.55 and _comecar_fuga(e):
			return
	# armadilheiro: se você está numa placa pronta, ele corre para pisar nela
	if not e["chefe"] and rig.locomocao != RigVoxel.Locomocao.FLUTUANTE:
		var placa: Vector3 = m.armadilhas.placa_para(_pos_alvo(), rig.position)
		if placa != Vector3.INF:
			var rumo := placa - rig.position
			rumo.y = 0.0
			if rumo.length() > 0.2:
				_mover(e, rumo.normalized(), p.get("vel", 1.4) * 1.3 * fator * delta, delta, false)
				rig.tocar(E.ANDAR)
				return
	# pune quem bebe frasco / fica aberto: corta a espera
	if _jogador_aberto() and e["recarga"] > 0.15 and dist < 6.0 and e["guarda_t"] <= 0.0:
		e["recarga"] = minf(e["recarga"], randf_range(0.05, 0.3))
	# magos e atiradores saltam para trás quando você chega perto
	var fugir0: float = p.get("fugir", 0.0)
	if fugir0 > 0.0 and dist < fugir0 * 0.75 and e["salto_t"] <= 0.0:
		if _saltar_para_tras(e, dir):
			return
	# escolhe um golpe
	if e["recarga"] <= 0.0 and e["guarda_t"] <= 0.0:
		var at := _escolher(e, dist)
		if not at.is_empty():
			_comecar(e, at)
			return
	# golpe pronto e o jogador um pouco longe: avança decidido
	var alcance_corpo := _alcance_corpo(e)
	if e["recarga"] <= 0.35 and alcance_corpo > 0.0 and e.get("dash_cd", 0.0) <= 0.0 and dist > alcance_corpo + 0.9 and dist < alcance_corpo + 5.0 and e["guarda_t"] <= 0.0:
		if _investida(e, dir, dist, alcance_corpo):
			return
	if e["recarga"] <= 0.25 and alcance_corpo > 0.0 and dist > alcance_corpo and dist < alcance_corpo + 3.0 and e["guarda_t"] <= 0.0:
		_mover(e, dir, p.get("vel", 1.4) * 1.7 * fator * delta, delta, true)
		rig.tocar(E.ANDAR)
		return
	# movimento: mantém a distância preferida e anda de lado
	var pref: float = p.get("dist", 1.5)
	var fugir: float = p.get("fugir", 0.0)
	e["t_lado"] -= delta
	if e["t_lado"] <= 0.0:
		e["t_lado"] = randf_range(1.2, 3.0)
		e["lado"] = -e["lado"]
	var radial := 0.0
	if fugir > 0.0 and dist < fugir:
		radial = -1.0
	elif dist > pref + 0.4:
		radial = 1.0
	elif dist < pref - 0.5:
		radial = -0.6
	# cerco: se outro aliado já está do mesmo lado, contorna para o outro
	var lateral := 0.55 if dist < pref + 2.0 else 0.0
	var meu_ang := atan2(-dir.x, -dir.z)
	for outro in m.sala.inimigos:
		if outro == e or outro.get("estado_ia", "") != "combate":
			continue
		var op: Vector3 = (outro["rig"] as RigVoxel).position - _pos_alvo()
		op.y = 0.0
		if op.length() > pref + 2.5:
			continue
		var dif := angle_difference(atan2(op.x, op.z), meu_ang)
		if absf(dif) < 1.0:
			e["lado"] = -1.0 if dif > 0.0 else 1.0
			e["t_lado"] = maxf(e["t_lado"], 0.8)
			lateral = 0.9
			break
	var tang: Vector3 = Vector3(-dir.z, 0, dir.x) * float(e["lado"])
	var mov: Vector3 = dir * radial + tang * lateral
	var vel: float = p.get("vel", 1.4) * fator * (0.4 if e["guarda_t"] > 0.0 else 1.0)
	if radial < 0.0:
		vel *= 0.7
	# atirador sem linha de visão: contorna (lateral forte) até enxergar
	if p.get("fugir", 0.0) > 0.0 and not _ve_jogador(e):
		lateral = 1.0
		radial = maxf(radial, 0.3)
		mov = dir * radial + tang * lateral
	if mov.length() > 0.1:
		var antes := rig.position
		_mover(e, mov.normalized(), vel * delta, delta, radial > 0.0 or e["contorna_t"] > 0.0)
		if rig.position.distance_to(antes) < vel * delta * 0.2:
			e["preso_t"] += delta
			if e["preso_t"] > 0.5:
				e["preso_t"] = 0.0
				e["lado"] = -e["lado"]
				e["contorna_t"] = 1.2
		else:
			e["preso_t"] = 0.0
		rig.tocar(E.ANDAR)
	else:
		rig.tocar(E.PARADO)


## Passo rápido para trás/para o lado (invulnerável no meio). `lateral`
## prefere os lados (para sair da linha de um tiro).
func _esquivar(e: Dictionary, dir: Vector3, lateral := false) -> bool:
	var rig: RigVoxel = e["rig"]
	if e["fase"] != "" or e["atordoado_t"] > 0.0:
		return false
	var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
	var angs := [PI * 0.5, -PI * 0.5, PI * 0.75, -PI * 0.75] if lateral else [0.0, 0.7, -0.7, 1.3, -1.3]
	if randf() < 0.5:
		angs.reverse()
	for ang: float in angs:
		var destino: Vector3 = rig.position - dir.rotated(Vector3.UP, ang) * 1.7
		if m.sala.pode_andar(destino, 0.4, flutua) and m.sala.pode_andar(rig.position.lerp(destino, 0.5), 0.4, flutua):
			e["esquiva_cd"] = randf_range(2.2, 4.0) / maxf(0.5, e["astucia"] + 0.5)
			e["esquiva_t"] = 0.25
			e["recarga"] = minf(e["recarga"], randf_range(0.1, 0.45))
			m._poeira(rig.position, 0.5)
			Som.tocar("esquiva", rig.position, -7.0, 1.3)
			var tw := rig.create_tween()
			tw.tween_property(rig, "position", Vector3(destino.x, rig.position.y, destino.z), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			return true
	e["esquiva_cd"] = 0.8
	return false


## Dash para frente: fecha a distância de uma vez (um piscar de aviso antes).
func _investida(e: Dictionary, dir: Vector3, dist: float, alcance: float) -> bool:
	var rig: RigVoxel = e["rig"]
	if e["fase"] != "" or e["atordoado_t"] > 0.0:
		return false
	var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
	var pesado: bool = not e["perfil"].get("leve", false)
	var passo := minf(dist - alcance * 0.75, 2.4 if pesado else 3.4)
	var destino: Vector3 = rig.position + dir * passo
	if not (m.sala.pode_andar(destino, 0.4, flutua) and m.sala.pode_andar(rig.position.lerp(destino, 0.5), 0.4, flutua)):
		e["dash_cd"] = 0.6
		return false
	e["dash_cd"] = randf_range(2.6, 4.5) / maxf(0.5, e["astucia"] + 0.5) * (1.4 if pesado else 1.0)
	e["esquiva_t"] = 0.0
	e["recarga"] = minf(e["recarga"], 0.12)
	rig.definir_aura(Color(1.0, 0.85, 0.6, 0.5))
	e["aura_dash_ate"] = m._tempo + 0.45
	Som.tocar("esquiva", rig.position, -5.0, 0.9)
	var tw := rig.create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(func(): m._poeira(rig.position, 0.6))
	tw.tween_property(rig, "position", Vector3(destino.x, rig.position.y, destino.z), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): rig.definir_aura(Color(0, 0, 0, 0)))
	rig.tocar(E.ANDAR)
	return true


## Um tiro do jogador vem na direção dele (e perto)?
func _tiro_vindo(e: Dictionary) -> bool:
	var rig: RigVoxel = e["rig"]
	for tiro: Dictionary in m._tiros:
		var no: Node3D = tiro["no"]
		if not is_instance_valid(no) or tiro.get("visto_por", []).has(e["rig"]):
			continue
		var rel := rig.position - no.global_position
		rel.y = 0.0
		var v: Vector3 = tiro["vel"]
		v.y = 0.0
		if rel.length() > 4.5 or v.length() < 0.1 or rel.normalized().dot(v.normalized()) < 0.9:
			continue
		if not tiro.has("visto_por"):
			tiro["visto_por"] = []
		tiro["visto_por"].append(e["rig"])
		return true
	return false


## Alcance do golpe corpo a corpo mais longo (0 se não tiver).
func _alcance_corpo(e: Dictionary) -> float:
	var maior := 0.0
	for at: Dictionary in e["perfil"]["ataques"]:
		if at["tipo"] == "corpo":
			maior = maxf(maior, at["alcance"])
		elif at["tipo"] == "corpo_area":
			maior = maxf(maior, at["frente"] + at["raio"] * 0.6)
	return maior


## Linha de visão até o jogador (recalculada a cada 0,25 s).
func _ve_jogador(e: Dictionary) -> bool:
	if m._tempo - e.get("los_t", -1.0) > 0.25:
		e["los_t"] = m._tempo
		e["los"] = _linha_livre((e["rig"] as RigVoxel).position, _pos_alvo())
	return e["los"]


## Nada sólido entre os dois pontos (pilares, paredes)?
func _linha_livre(de: Vector3, ate: Vector3) -> bool:
	var d := ate - de
	d.y = 0.0
	var n := int(d.length() / 0.45)
	for i in range(1, n):
		var q := de + d * (float(i) / n)
		if not m.sala.pode_andar(Vector3(q.x, 0, q.z), 0.05, true):
			return false
	return true


func _comecar_fuga(e: Dictionary) -> bool:
	var rig: RigVoxel = e["rig"]
	var melhor := ""
	var maior := -1.0
	for d: String in Sala.DIRS:
		if not m.sala.tem_porta(d):
			continue
		var porta: Vector3 = m.sala.pos_porta(d)
		var valor: float = porta.distance_to(_pos_alvo()) - porta.distance_to(rig.position) * 0.6
		if valor > maior:
			maior = valor
			melhor = d
	if melhor == "":
		return false
	e["fugindo"] = melhor
	_cancelar(e)
	Som.tocar("alerta", rig.position, -2.0, 1.4)
	_grunhido(e)
	m.flutuante(rig.position + Vector3(0, 2.0, 0), "foge para chamar ajuda!", Color(1, 0.8, 0.3))
	return true


func _fugir(e: Dictionary, delta: float, fator: float) -> void:
	var rig: RigVoxel = e["rig"]
	var alvo: Vector3 = m.sala.pos_porta(e["fugindo"])
	var rumo := alvo - rig.position
	rumo.y = 0.0
	if rumo.length() < 1.0:
		m.inimigo_fugiu(e)
		return
	_virar(e, rumo.normalized(), 8.0, delta)
	_mover(e, rumo.normalized(), e["perfil"].get("vel", 1.4) * 1.45 * fator * delta, delta, false)
	rig.tocar(E.ANDAR)


func _saltar_para_tras(e: Dictionary, dir: Vector3) -> bool:
	var rig: RigVoxel = e["rig"]
	var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
	for ang in [0.0, 0.6, -0.6, 1.1, -1.1]:
		var destino: Vector3 = rig.position - dir.rotated(Vector3.UP, ang) * 2.4
		if m.sala.pode_andar(destino, 0.4, flutua) and m.sala.pode_andar(rig.position.lerp(destino, 0.5), 0.4, flutua):
			e["salto_t"] = randf_range(3.5, 6.0)
			e["recarga"] = minf(e["recarga"], 0.35)
			m._poeira(rig.position, 0.6)
			Som.tocar("esquiva", rig.position, -6.0, 1.2)
			var tw := rig.create_tween()
			tw.tween_property(rig, "position", destino, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			return true
	e["salto_t"] = 1.5
	return false


func _escolher(e: Dictionary, dist: float) -> Dictionary:
	var validos: Array = []
	var total := 0.0
	var ocupados := 0
	for outro in m.sala.inimigos:
		if outro != e and outro.get("fase", "") in ["aviso", "golpe"] and (outro.get("ataque", {}).get("tipo", "") in ["corpo", "corpo_area", "investida", "teleporte"] or outro.get("ataque", {}).get("tipo", "") in AtaquesVariados.PERTO):
			ocupados += 1
	for at: Dictionary in e["perfil"]["ataques"]:
		if at.get("so_chefe", false) and not e["chefe"]:
			continue
		if at.get("fase_min", 1) > e.get("fase_chefe", 1):
			continue
		var ok := false
		match at["tipo"]:
			"corpo": ok = dist <= at["alcance"] + 0.15
			"corpo_area": ok = dist <= at["frente"] + at["raio"] * 0.6
			"investida": ok = dist >= at.get("dist_min", 0.0) and dist <= at["alcance"]
			"projetil": ok = dist <= 9.5 and _ve_jogador(e)
			"area_alvo": ok = dist <= 9.5
			"area_proprio": ok = dist <= at.get("dist_max", at["raio"])
			"teleporte": ok = dist >= at.get("dist_min", 2.0)
			_: ok = variados.cuida(at["tipo"]) and variados.pode(e, at, dist)
		# no máximo dois atacando de perto ao mesmo tempo, e um começo por vez
		if ok and (at["tipo"] in ["corpo", "corpo_area", "investida", "teleporte"] or at["tipo"] in AtaquesVariados.PERTO):
			if ocupados >= 2 or m._tempo - _ultimo_corpo < 0.45:
				ok = false
		if ok:
			validos.append(at)
			total += at.get("peso", 1)
	if validos.is_empty():
		return {}
	var r := randf() * total
	for at: Dictionary in validos:
		r -= at.get("peso", 1)
		if r <= 0.0:
			return at
	return validos[-1]


# --- Golpes ----------------------------------------------------------------------------

func _comecar(e: Dictionary, at: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	e["ataque"] = at
	e["golpes"] = at.get("golpes", at.get("n", 1) if at.has("seq") else 1)
	e["perigo_vis"] = at.get("perigo", false)
	e["marcas"] = []
	if at["tipo"] in ["corpo", "corpo_area", "investida", "teleporte"]:
		_ultimo_corpo = m._tempo
	if at["tipo"] == "teleporte":
		_sumir(e)
		return
	e["fase"] = "aviso"
	e["t_fase"] = at["aviso"] * e["mult_aviso"]
	e["aviso_total"] = e["t_fase"]
	e["finta_t"] = 0.0
	if at["tipo"] in ["corpo", "corpo_area"] and randf() < 0.18 + 0.03 * (m.sala.def.get("andar", 1) - 1):
		e["finta_t"] = randf_range(0.3, 0.6)
		e["t_fase"] += e["finta_t"]
	e["anim"] = E.MAGIA if at["tipo"] in ["projetil", "area_alvo", "area_proprio"] else E.ATACAR
	if variados.cuida(at["tipo"]):
		e["anim"] = variados.anim(at)
	rig.preparar(e["anim"])
	if e["perigo_vis"]:
		Som.tocar("perigo", rig.position, -2.0)
		rig.definir_aura(Color(COR_PERIGO.r, COR_PERIGO.g, COR_PERIGO.b, 1.4))
	else:
		Som.tocar("inimigo_aviso", rig.position, -6.0, 1.0 / maxf(0.3, at["aviso"]) * 0.5)
	if randf() < 0.5:
		_grunhido(e)
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	match at["tipo"]:
		"corpo_area":
			e["marcas"] = [_marca_chao(rig.position + frente * at["frente"], at["raio"], e["t_fase"], e["perigo_vis"])]
		"area_proprio":
			e["marcas"] = [_marca_chao(rig.position, at["raio"], e["t_fase"], true)]
		"investida":
			e["dir"] = (_pos_alvo() - rig.position).normalized()
			e["dir"].y = 0.0
			e["marcas"] = [_marca_linha(rig.position, e["dir"], at["alcance"], e["t_fase"], e["perigo_vis"])]
		_ when variados.cuida(at["tipo"]):
			variados.comecar(e, at)
		"area_alvo":
			e["alvos"] = []
			for i in at.get("n", 1):
				var off := Vector3.ZERO if i == 0 else Vector3(randf_range(-1.8, 1.8), 0, randf_range(-1.8, 1.8))
				var alvo: Vector3 = _pos_alvo() + off
				alvo.y = 0.0
				e["alvos"].append(alvo)
				e["marcas"].append(_marca_chao(alvo, at["raio"], e["t_fase"], true))
			var atraso := maxf(0.0, e["t_fase"] - 1.0)
			var pos0: Vector3 = e["alvos"][0]
			get_tree().create_timer(atraso).timeout.connect(func(): Som.tocar("meteoro_cai", pos0, -1.0))


func _fase(e: Dictionary, delta: float) -> void:
	var rig: RigVoxel = e["rig"]
	var at: Dictionary = e.get("ataque", {})
	e["t_fase"] -= delta
	match e["fase"]:
		"aviso":
			var para: Vector3 = _pos_alvo() - rig.position
			para.y = 0.0
			var giro: float = e["perfil"].get("giro", 4.0) * 0.6
			match at.get("tipo", ""):
				"corpo", "corpo_area", "projetil":
					if para.length() > 0.05:
						_virar(e, para.normalized(), giro, delta)
				"investida":
					# mira até um instante antes de soltar, depois trava
					if e["t_fase"] > 0.25 and para.length() > 0.05:
						_virar(e, para.normalized(), giro * 1.5, delta)
						e["dir"] = Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
				"area_alvo":
					# o círculo segue o jogador nos primeiros 60% do aviso
					if e["t_fase"] > e["aviso_total"] * 0.4:
						var base: Vector3 = Vector3(_pos_alvo().x, 0, _pos_alvo().z)
						var delta_alvo: Vector3 = base - e["alvos"][0]
						for i in e["alvos"].size():
							e["alvos"][i] += delta_alvo
					if e["t_fase"] < 0.45:
						_meteoro_caindo(e)
				var tipo_v when variados.cuida(tipo_v):
					variados.aviso(e, at, delta)
			_atualizar_marcas(e)
			if e["t_fase"] <= 0.0:
				_soltar(e)
		"golpe":
			if at.get("tipo", "") == "investida":
				_investir(e, delta)
			if e["t_fase"] <= 0.0:
				_impacto(e)
		"recuo":
			rig.tocar(E.PARADO)
			if e["t_fase"] <= 0.0:
				e["fase"] = ""


func _soltar(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var at: Dictionary = e["ataque"]
	rig.soltar()
	e["fase"] = "golpe"
	match at["tipo"]:
		"investida":
			e["t_fase"] = at["alcance"] / VEL_INVESTIDA
			e["acertou"] = false
			Som.tocar("golpe_pesado" if e["perigo_vis"] else "golpe", rig.position, -2.0)
		"area_alvo":
			e["t_fase"] = 0.0
		_:
			e["t_fase"] = rig.tempo_ate_impacto(e["anim"])
			if at["tipo"] in ["corpo", "corpo_area"]:
				Som.tocar("golpe_pesado" if at["dano"] >= 4 else "golpe", rig.position, -3.0, 0.85 if e["grupo"] == "Golens" else 1.05)


func _investir(e: Dictionary, delta: float) -> void:
	var rig: RigVoxel = e["rig"]
	var dir: Vector3 = e["dir"]
	var nova := rig.position + dir * VEL_INVESTIDA * delta
	var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
	if m.sala.pode_andar(nova, 0.38, flutua):
		rig.position = nova
	else:
		e["t_fase"] = 0.0
	if not e["acertou"] and _dist_jogador(rig.position) < 0.85:
		e["acertou"] = true
		var r := _acertar(e, e["ataque"])
		if r == "aparado":
			e["t_fase"] = 0.0


func _impacto(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var at: Dictionary = e["ataque"]
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	var aparado := false
	match at["tipo"]:
		"corpo":
			var para: Vector3 = _pos_alvo() - rig.position
			para.y = 0.0
			if para.length() <= at.get("alcance", 1.7) + 0.2 and (para.length() < 0.4 or frente.dot(para.normalized()) >= at.get("arco", 0.35)):
				var res := _acertar(e, at)
				aparado = res == "aparado"
				if res == "bloqueado" and e["golpes"] <= 1 and not e.get("emendou", false) and randf() < 0.45:
					e["golpes"] += 1
					e["emendou"] = true
			else:
				Som.tocar("golpe", rig.position, -10.0)
			variados.corte(rig, at)
			if at.get("lamina", false):
				_disparar(e, {"vel": 9.0, "dano": at.get("dano_lamina", 2), "forma": "lamina", "elemento": at.get("elemento", ""), "tamanho": 1.3}, 0.0)
		"corpo_area":
			var centro: Vector3 = rig.position + frente * at["frente"]
			centro.y = 0.0
			_acertar_area(e, at, centro)
			_onda(centro, at)
		"area_proprio":
			var centro := Vector3(rig.position.x, 0, rig.position.z)
			_acertar_area(e, at, centro)
			_onda(centro, at)
			Som.tocar("nova_gelo", centro, 0.0)
		"area_alvo":
			for alvo: Vector3 in e["alvos"]:
				_acertar_area(e, at, alvo)
				_onda(alvo, at)
				variados.queda_impacto(alvo, at)
				if at.has("poca"):
					variados.poca(e, at, alvo, at["raio"])
			for q in e.get("rochas", []):
				if is_instance_valid(q):
					(q as Node).queue_free()
			e["rochas"] = []
		"projetil":
			var padrao := variados.desvios(e, at)
			if not padrao.is_empty():
				for desvio: float in padrao:
					_disparar(e, at, desvio)
			else:
				var n: int = 1 if at.has("seq") else at.get("n", 1)
				for i in n:
					var desvio: float = (i - (n - 1) * 0.5) * float(at.get("espalha", 0.0))
					_disparar(e, at, desvio)
		var tipo_v when variados.cuida(tipo_v):
			variados.impacto(e, at)
	_limpar_marcas(e)
	e["golpes"] -= 1
	if e["golpes"] > 0 and not aparado:
		e["fase"] = "aviso"
		if at.has("seq"):
			e["t_fase"] = at["seq"]
			rig.tocar(E.MAGIA)
		else:
			e["t_fase"] = at.get("intervalo", 0.4)
			rig.preparar(e["anim"])
			Som.tocar("inimigo_aviso", rig.position, -8.0, 1.3)
		e["aviso_total"] = e["t_fase"]
		return
	_terminar(e, at)


func _terminar(e: Dictionary, at: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	e["emendou"] = false
	e["fase"] = "recuo"
	e["t_fase"] = (0.9 if e["grupo"] == "Golens" else 0.55) + float(e.get("travado", 0.0))
	e["travado"] = 0.0
	e["recarga"] = at.get("recarga", 1.5) * randf_range(0.8, 1.25) * e["mult_recarga"]
	e["perigo_vis"] = false
	rig.definir_aura(Color(0, 0, 0, 0))
	if e["perfil"].get("recua", false):
		e["t_lado"] = 0.0


## Golpe chegou no jogador: devolve o resultado ("aparado", "bloqueado"...).
func _acertar(e: Dictionary, at: Dictionary) -> String:
	var rig: RigVoxel = e["rig"]
	var g := {
		"dano": maxi(1, ceili(at["dano"] * e["mult_dano"])),
		"perigo": at.get("perigo", false),
		"origem": rig.position,
		"dono": e,
		"tipo": at["tipo"],
		"elemento": at.get("elemento", ""),
		"lento": at.get("lento", 0.0),
		"efeitos": at.get("efeitos", {}),
	}
	if e.get("afixo", "") == "gelido":
		g["lento"] = maxf(g["lento"], 1.6)
	var r: String = _golpe_id(_alvo_id, g)
	if r == "acertou" and _alvo_id == 0 and at["tipo"] in ["corpo", "corpo_area"] and randf() < 0.6:
		var arm: Vector3 = m.armadilhas.perigosa_perto(_pos_alvo(), 2.6)
		if arm != Vector3.INF:
			var rumo: Vector3 = arm - _pos_alvo()
			rumo.y = 0.0
			m._andar(rumo.normalized() * minf(1.2, rumo.length()))
			m.flutuante(_pos_alvo() + Vector3(0, 2.0, 0), "empurrado!", Color(1, 0.5, 0.3))
	if r == "aparado":
		foi_aparado(e, g["dano"])
	elif r == "acertou" and e.get("afixo", "") == "vampirico" and m.sala.inimigos.has(e):
		e["hp"] = mini(e["hp_max"], e["hp"] + g["dano"] + 1)
		m._explosao((e["rig"] as RigVoxel).position + Vector3(0, 1.0, 0), ["abismo"], 0.4)
	return r


## O jogador aparou: postura do inimigo sobe muito e ele recua (abertura).
func foi_aparado(e: Dictionary, dano: int) -> void:
	if not m.sala.inimigos.has(e):
		return
	var rig: RigVoxel = e["rig"]
	ganhar_postura(e, dano * 12.0 + 15.0)
	if e["atordoado_t"] > 0.0:
		return
	_cancelar(e)
	rig.tocar(E.RECUO)
	e["fase"] = "recuo"
	e["t_fase"] = 0.7
	e["recarga"] = maxf(e["recarga"], 0.9)


## Interrompe o golpe em andamento (inimigo leve levou um golpe no aviso).
func _cancelar(e: Dictionary) -> void:
	_limpar_marcas(e)
	for q in e.get("rochas", []):
		if is_instance_valid(q):
			(q as Node).queue_free()
	e["rochas"] = []
	if e.get("fase", "") in ["aviso", "golpe"]:
		e["fase"] = ""
		(e["rig"] as RigVoxel).parar_acao()
	e["perigo_vis"] = false
	(e["rig"] as RigVoxel).definir_aura(Color(0, 0, 0, 0))


# --- Golpes do jogador no inimigo ----------------------------------------------------

## O jogador acertou `e`. Devolve "bloqueado", "aparado" (o inimigo aparou o
## jogador) ou "ok" (dano entra). Cuida da postura e do recuo.
func golpe_do_jogador(e: Dictionary, dano: int, postura_mult: float, pesado: bool) -> String:
	iniciar(e)
	var rig: RigVoxel = e["rig"]
	var p: Dictionary = e["perfil"]
	if e.get("esquiva_t", 0.0) > 0.0:
		return "esquivou"
	if e.get("invuln_t", 0.0) > 0.0:
		return "imune"
	if e["estado_ia"] != "combate":
		alertar(e)
	var para: Vector3 = _pos_alvo() - rig.position
	para.y = 0.0
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	var de_frente := para.length() < 0.3 or frente.dot(para.normalized()) > 0.3
	if e["guarda_t"] > 0.0 and e["fase"] == "" and de_frente and e["atordoado_t"] <= 0.0:
		if randf() < p.get("apara", 0.0) and not pesado:
			ganhar_postura(e, dano * 3.0)
			if e.has("mente"):
				(e["mente"] as Corrompido).aparou_jogador()
			return "aparado"
		ganhar_postura(e, (dano * 10.0 + 8.0) * postura_mult)
		e["guarda_t"] = maxf(e["guarda_t"], 0.4)
		return "bloqueado"
	ganhar_postura(e, (dano * 6.0 + 4.0) * postura_mult)
	if m._tempo - e.get("t_hit", -10.0) < 1.3:
		e["hits"] = e.get("hits", 0) + 1
	else:
		e["hits"] = 1
	e["t_hit"] = m._tempo
	if e["hits"] >= 3 and e["fase"] == "" and e["atordoado_t"] <= 0.0 and randf() < e.get("astucia", 0.3):
		e["hits"] = 0
		var dir_j := para.normalized() if para.length() > 0.01 else frente
		if e.get("esquiva_cd", 0.0) <= 0.0:
			_esquivar.call_deferred(e, dir_j)
		else:
			e["guarda_t"] = randf_range(0.7, 1.2)
			m.flutuante(rig.position + Vector3(0, 2.1, 0), "guarda!", Color(0.8, 0.85, 1.0))
	# inimigos leves perdem o golpe se apanharem durante o aviso
	if e["atordoado_t"] <= 0.0:
		if p.get("leve", false) and (e["fase"] != "golpe" or pesado):
			_cancelar(e)
			e["fase"] = "recuo"
			e["t_fase"] = 0.45 if not pesado else 0.8
			e["recarga"] = maxf(e["recarga"], 0.6)
			rig.tocar(E.DANO)
		elif pesado and e["fase"] == "":
			rig.tocar(E.DANO)
	return "ok"


func ganhar_postura(e: Dictionary, qtd: float) -> void:
	if e.get("atordoado_t", 0.0) > 0.0:
		return
	e["postura"] = minf(e["postura_max"], e["postura"] + qtd)
	e["t_postura"] = 0.0
	if e["postura"] >= e["postura_max"]:
		quebrar_postura(e)


func quebrar_postura(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	_cancelar(e)
	e["fase"] = ""
	e["guarda_t"] = 0.0
	e["atordoado_t"] = 3.0 if e["grupo"] == "Golens" or e["chefe"] else 2.4
	rig.atordoado = true
	rig.parar_acao()
	Som.tocar("postura_quebrada", rig.position, 0.0)
	m.ao_quebrar_postura(e)


func _postura(e: Dictionary, delta: float) -> void:
	e["t_postura"] += delta
	if e["t_postura"] > 2.0 and e["atordoado_t"] <= 0.0 and e["postura"] > 0.0:
		var vida := float(e["hp"]) / maxf(1.0, e["hp_max"])
		var guarda := 1.6 if e["guarda_t"] > 0.0 else 1.0
		e["postura"] = maxf(0.0, e["postura"] - e["postura_max"] * 0.12 * (0.35 + 0.65 * vida) * guarda * delta)


## Golpe fatal (furtivo ou com a postura quebrada): devolve o dano.
func dano_fatal(e: Dictionary) -> int:
	if e.get("chefe", false):
		return ceili(e["hp_max"] * 0.5)
	return e["hp"]


## Depois de um golpe fatal que não matou (chefe): volta a lutar.
func pos_fatal(e: Dictionary) -> void:
	e["atordoado_t"] = 0.0
	e["postura"] = 0.0
	(e["rig"] as RigVoxel).atordoado = false
	e["fase"] = "recuo"
	e["t_fase"] = 1.0


# --- Teleporte --------------------------------------------------------------------------

func _sumir(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	e["fase"] = "golpe_espera"
	Som.tocar("teleporte", rig.position, -2.0)
	m._explosao(rig.position + Vector3(0, 0.8, 0), ["abismo"], 0.6)
	var tw := rig.create_tween()
	tw.tween_property(rig, "scale", Vector3(0.2, 1.6, 0.2), 0.25)
	tw.tween_callback(func():
		if not m.sala.inimigos.has(e):
			return
		rig.visible = false
		var frente: Vector3 = m.coop.frente_de(_alvo_id) if m.coop else m._frente()
		var destino: Vector3 = _pos_alvo() - frente * 1.4
		destino.y = rig.position.y
		var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
		if not m.sala.pode_andar(destino, 0.4, flutua):
			destino = _pos_alvo() + Vector3(frente.z, 0, -frente.x) * 1.4
			destino.y = rig.position.y
		if m.sala.pode_andar(destino, 0.4, flutua):
			rig.position = destino)
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		if not m.sala.inimigos.has(e):
			return
		rig.visible = true
		var para: Vector3 = _pos_alvo() - rig.position
		rig.rotation.y = atan2(para.x, para.z)
		Som.tocar("teleporte", rig.position, -4.0, 1.3)
		m._explosao(rig.position + Vector3(0, 0.8, 0), ["abismo"], 0.6))
	tw.tween_property(rig, "scale", Vector3.ONE, 0.15)
	tw.tween_callback(func():
		if not m.sala.inimigos.has(e) or e["atordoado_t"] > 0.0:
			return
		var at: Dictionary = e["ataque"].duplicate()
		if at.get("tipo", "") != "teleporte":
			return
		at["tipo"] = "corpo"
		e["ataque"] = at
		e["golpes"] = 1
		e["fase"] = "aviso"
		e["t_fase"] = at["aviso"] * e["mult_aviso"]
		e["aviso_total"] = e["t_fase"]
		e["anim"] = E.ATACAR
		rig.preparar(E.ATACAR)
		Som.tocar("inimigo_aviso", rig.position, -4.0))


# --- Projéteis ------------------------------------------------------------------------------

func _disparar(e: Dictionary, at: Dictionary, desvio: float) -> void:
	var rig: RigVoxel = e["rig"]
	var origem := rig.position + Vector3(0, 1.0, 0)
	var foco := rig.no_parte("foco")
	if foco:
		origem = foco.global_position
	var alvo: Vector3 = _pos_alvo() + Vector3(0, 0.8, 0)
	# antecipa: mira onde você vai estar (com um pouco de erro)
	var precisao: float = 0.55 + 0.08 * (m.sala.def.get("andar", 1) - 1)
	var tempo_voo: float = (alvo - origem).length() / maxf(1.0, at["vel"])
	alvo += (m.coop.vel_de(_alvo_id) if m.coop else m._vel) * tempo_voo * minf(1.0, precisao) * randf_range(0.6, 1.1)
	var dir := (alvo - origem)
	dir.y = 0.0
	dir = dir.normalized().rotated(Vector3.UP, desvio)
	var el: String = at.get("elemento", "")
	var tam: float = at.get("tamanho", 1.0)
	var no := variados.visual_projetil(at.get("forma", "bola"), el, tam, at.get("perigo", false))
	m.sala.add_child(no)
	no.global_position = origem
	projeteis.append({
		"no": no, "vel": dir * at["vel"], "dano": maxi(1, ceili(at["dano"] * e["mult_dano"])), "dono": e,
		"elemento": el, "lento": at.get("lento", 0.0), "perigo": at.get("perigo", false),
		"teleguiado": at.get("teleguiado", 0.0), "vida": 4.5, "refletido": false, "efeitos": at.get("efeitos", {}), "raio": 0.45 * maxf(1.0, tam * 0.8),
	})
	variados.extras_projetil(projeteis.back(), at, desvio)
	if m.coop and m.coop.host():
		projeteis.back()["rid"] = m.coop.enviar_projetil(projeteis.back(), origem, tam)
	Som.tocar("projetil_" + (el if el in ["fogo", "gelo"] else "lanca"), origem, -3.0)


func _projeteis(delta: float) -> void:
	for p in projeteis.duplicate():
		var no: Node3D = p["no"]
		if not is_instance_valid(no):
			projeteis.erase(p)
			continue
		p["vida"] -= delta
		var vel: Vector3 = p["vel"]
		if p["teleguiado"] > 0.0 and not p["refletido"]:
			p["teleguiado"] -= delta
			var para: Vector3 = _pos_alvo() + Vector3(0, 0.8, 0) - no.global_position
			para.y = 0.0
			vel = vel.slerp(para.normalized() * vel.length(), minf(1.0, delta * 2.2))
			p["vel"] = vel
		if not p["refletido"]:
			vel = m.ideias.curvar(vel, no.global_position, false, delta)
			p["vel"] = vel
		if not p["refletido"] and variados.atualizar_projetil(p, delta):
			continue
		vel = p["vel"]
		var pos := no.global_position + vel * delta
		no.global_position = pos
		var chao := Vector3(pos.x, 0, pos.z)
		if p["vida"] <= 0.0:
			_estourar(p)
			continue
		if not m.sala.pode_andar(chao, 0.05, true):
			if not variados.quicar(p, pos):
				_estourar(p)
			continue
		if p["refletido"]:
			for e in m.sala.inimigos.duplicate():
				if (e["rig"] as RigVoxel).position.distance_to(Vector3(pos.x, 0.2, pos.z)) < 0.7:
					m.projetil_refletido_acertou(e, p)
					_estourar(p)
					break
			continue
		var quem := _quem_em(chao, p["raio"])
		if quem >= 0:
			var g := {
				"dano": p["dano"], "perigo": p["perigo"], "origem": pos - vel.normalized(), "dono": p["dono"],
				"tipo": "projetil", "elemento": p["elemento"], "lento": p["lento"], "efeitos": p.get("efeitos", {}),
			}
			var r: String = _golpe_id(quem, g)
			match r:
				"aparado":
					# devolve o projétil para quem atirou
					p["refletido"] = true
					p["vida"] = 3.0
					var dono: Dictionary = p["dono"]
					var dir := -vel.normalized()
					if m.sala.inimigos.has(dono):
						dir = ((dono["rig"] as RigVoxel).position + Vector3(0, 1.0, 0) - pos)
						dir.y = 0.0
						dir = dir.normalized()
					p["vel"] = dir * vel.length() * 1.4
				"esquivou":
					pass
				_:
					_estourar(p)


func _estourar(p: Dictionary) -> void:
	var no: Node3D = p["no"]
	projeteis.erase(p)
	if p.has("rid") and m.coop and m.coop.host():
		m.coop.fim_projetil(p["rid"])
	if not is_instance_valid(no):
		return
	var pos := no.global_position
	var el: String = p["elemento"]
	m._explosao(pos, [el] if el in Bolsa.ELEMENTOS else ["fogo"], 0.5)
	Som.tocar("projetil_impacto", pos, -5.0)
	no.queue_free()


# --- Marcas no chão ----------------------------------------------------------------------

func _mat_marca(cor: Color, alfa: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(cor.r * 2.5, cor.g * 2.5, cor.b * 2.5, alfa)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


## Círculo no chão: anel cheio do tamanho da área e um disco que cresce até
## preencher no instante do golpe.
func _marca_chao(pos: Vector3, raio: float, tempo: float, perigo: bool) -> Node3D:
	var cor := COR_PERIGO if perigo else COR_AVISO
	var no := Node3D.new()
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = raio - 0.06
	tor.outer_radius = raio
	tor.rings = 48
	tor.ring_segments = 4
	tor.material = _mat_marca(cor, 0.9)
	anel.mesh = tor
	anel.scale = Vector3(1, 0.05, 1)
	no.add_child(anel)
	var disco := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = raio
	cil.bottom_radius = raio
	cil.height = 0.01
	cil.radial_segments = 40
	cil.material = _mat_marca(cor, 0.28)
	disco.mesh = cil
	disco.scale = Vector3(0.05, 1, 0.05)
	no.add_child(disco)
	var fundo := MeshInstance3D.new()
	var cil2 := CylinderMesh.new()
	cil2.top_radius = raio
	cil2.bottom_radius = raio
	cil2.height = 0.005
	cil2.radial_segments = 40
	cil2.material = _mat_marca(cor, 0.08)
	fundo.mesh = cil2
	no.add_child(fundo)
	m.sala.add_child(no)
	no.position = Vector3(pos.x, 0.06, pos.z)
	var tw := disco.create_tween()
	tw.tween_property(disco, "scale", Vector3.ONE, maxf(0.05, tempo))
	_marcas.append(no)
	if m.coop and m.coop.host():
		m.coop.enviar_marca(false, pos, raio, 0.0, tempo, perigo)
	return no


## Faixa no chão mostrando o caminho de uma investida.
func _marca_linha(pos: Vector3, dir: Vector3, comp: float, tempo: float, perigo: bool) -> Node3D:
	var cor := COR_PERIGO if perigo else COR_AVISO
	var no := Node3D.new()
	var faixa := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.7, 0.01, comp)
	caixa.material = _mat_marca(cor, 0.22)
	faixa.mesh = caixa
	faixa.position = Vector3(0, 0, comp * 0.5)
	no.add_child(faixa)
	var cheia := MeshInstance3D.new()
	var caixa2 := BoxMesh.new()
	caixa2.size = Vector3(0.7, 0.012, comp)
	caixa2.material = _mat_marca(cor, 0.35)
	cheia.mesh = caixa2
	cheia.position = Vector3(0, 0, comp * 0.5)
	cheia.scale = Vector3(1, 1, 0.02)
	no.add_child(cheia)
	m.sala.add_child(no)
	no.position = Vector3(pos.x, 0.06, pos.z)
	no.rotation.y = atan2(dir.x, dir.z)
	var tw := cheia.create_tween()
	tw.tween_property(cheia, "scale", Vector3.ONE, maxf(0.05, tempo))
	tw.parallel().tween_property(cheia, "position", Vector3(0, 0, comp * 0.5), maxf(0.05, tempo))
	_marcas.append(no)
	if m.coop and m.coop.host():
		m.coop.enviar_marca(true, pos, dir, comp, tempo, perigo)
	return no


func _atualizar_marcas(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var at: Dictionary = e["ataque"]
	var marcas: Array = e.get("marcas", [])
	if marcas.is_empty():
		return
	match at["tipo"]:
		"corpo_area":
			var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
			var c: Vector3 = rig.position + frente * at["frente"]
			(marcas[0] as Node3D).position = Vector3(c.x, 0.06, c.z)
		"area_proprio":
			(marcas[0] as Node3D).position = Vector3(rig.position.x, 0.06, rig.position.z)
		"investida":
			(marcas[0] as Node3D).position = Vector3(rig.position.x, 0.06, rig.position.z)
			var d: Vector3 = e["dir"]
			(marcas[0] as Node3D).rotation.y = atan2(d.x, d.z)
		"area_alvo":
			for i in mini(marcas.size(), e["alvos"].size()):
				var a: Vector3 = e["alvos"][i]
				(marcas[i] as Node3D).position = Vector3(a.x, 0.06, a.z)


func _limpar_marcas(e: Dictionary) -> void:
	for mc in e.get("marcas", []):
		if is_instance_valid(mc):
			_marcas.erase(mc)
			(mc as Node).queue_free()
	e["marcas"] = []


func _limpar_inimigo(e: Dictionary) -> void:
	_cancelar(e)


## Rocha incandescente caindo sobre cada círculo do meteoro.
func _meteoro_caindo(e: Dictionary) -> void:
	if not e.get("rochas", []).is_empty():
		for i in e["rochas"].size():
			var q: Node3D = e["rochas"][i]
			if is_instance_valid(q):
				var a: Vector3 = e["alvos"][i]
				var k := clampf(e["t_fase"] / 0.45, 0.0, 1.0)
				q.position = Vector3(a.x, 0.3 + 9.0 * k, a.z)
				q.rotate_x(0.3)
		return
	e["rochas"] = []
	for a: Vector3 in e["alvos"]:
		var q := MeshInstance3D.new()
		var cubo := BoxMesh.new()
		cubo.size = Vector3.ONE * 0.45
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.1, 0.06)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.35, 0.1)
		mat.emission_energy_multiplier = 5.0
		cubo.material = mat
		q.mesh = cubo
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.45, 0.15)
		luz.light_energy = 3.0
		luz.omni_range = 3.0
		q.add_child(luz)
		var fogo: CPUParticles3D = m._fx("meteoro", "aura")
		q.add_child(fogo)
		m.sala.add_child(q)
		q.position = Vector3(a.x, 9.0, a.z)
		e["rochas"].append(q)


## Onda de choque visual de uma área (poeira, elemento, tremor).
func _onda(centro: Vector3, at: Dictionary) -> void:
	if m.coop and m.coop.host():
		m.coop.enviar_onda(centro, at)
	var el: String = at.get("elemento", "")
	if el in Bolsa.ELEMENTOS:
		m._explosao(centro + Vector3(0, 0.3, 0), [el], 1.0 + at["raio"] * 0.3)
	m._poeira(centro, 1.0 + at["raio"] * 0.4)
	m.tremer(0.5 + 0.1 * at["dano"])
	Som.tocar("impacto_pesado" if at["dano"] >= 4 else "impacto", centro, -1.0, 0.8)


# --- Ajudantes ----------------------------------------------------------------------------

func _virar(e: Dictionary, dir: Vector3, vel_ang: float, delta: float) -> void:
	var rig: RigVoxel = e["rig"]
	var alvo := atan2(dir.x, dir.z)
	var dif := wrapf(alvo - rig.rotation.y, -PI, PI)
	rig.rotation.y += clampf(dif, -vel_ang * delta, vel_ang * delta)


func _dist_jogador(p: Vector3) -> float:
	return Vector2(_pos_alvo().x - p.x, _pos_alvo().z - p.z).length()


## Move na direção dada; bloqueado, segue um caminho da grade até o jogador.
func _mover(e: Dictionary, dir: Vector3, passo: float, delta: float, perseguir: bool) -> void:
	var rig: RigVoxel = e["rig"]
	var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
	var nova := rig.position + dir * passo
	if m.sala.pode_andar(nova, 0.4, flutua) and not _perto_de_outro(e, nova):
		rig.position = nova
		e.erase("caminho")
		return
	if not perseguir:
		# de lado/recuando: tenta só um dos eixos
		var so_x := rig.position + Vector3(dir.x, 0, 0) * passo
		var so_z := rig.position + Vector3(0, 0, dir.z) * passo
		if m.sala.pode_andar(so_x, 0.4, flutua) and not _perto_de_outro(e, so_x):
			rig.position = so_x
		elif m.sala.pode_andar(so_z, 0.4, flutua) and not _perto_de_outro(e, so_z):
			rig.position = so_z
		else:
			e["lado"] = -e["lado"]
		return
	e["t_caminho"] = e.get("t_caminho", 0.0) - delta
	if e["t_caminho"] <= 0.0 or not e.has("caminho"):
		e["t_caminho"] = 0.7
		e["caminho"] = m.sala.caminho(rig.position, _pos_alvo(), 0.4)
	var cam: PackedVector3Array = e["caminho"]
	while cam.size() > 1 and Vector2(cam[0].x - rig.position.x, cam[0].z - rig.position.z).length() < 0.3:
		cam.remove_at(0)
	e["caminho"] = cam
	if cam.is_empty():
		return
	var p := cam[0] - rig.position
	p.y = 0.0
	if p.length() < 0.01:
		return
	var n2 := rig.position + p.normalized() * passo
	if m.sala.pode_andar(n2, 0.38, flutua) and not _perto_de_outro(e, n2):
		rig.position = n2


func _perto_de_outro(e: Dictionary, p: Vector3) -> bool:
	for outro in m.sala.inimigos:
		if outro != e and (outro["rig"] as RigVoxel).position.distance_to(p) < 0.9:
			return true
	return false


func _grunhido(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	match e["grupo"]:
		"Goblins": Som.tocar("goblin", rig.position, -6.0, 1.0, 0.15)
		"Golens": Som.tocar("golem", rig.position, -3.0, 1.0, 0.1)
		"Aranhas": Som.tocar("aranha", rig.position, -6.0, 1.0, 0.2)
		"Entidades", "Magos": Som.tocar("espirito", rig.position, -8.0, 1.0, 0.2)
