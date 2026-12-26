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


func _init(mundo: Node) -> void:
	m = mundo


# --- Preparação --------------------------------------------------------------------

func iniciar(e: Dictionary) -> void:
	if e.has("perfil"):
		return
	var p := PerfisInimigos.de(e["nome"])
	var n: int = m.sala.def.get("andar", 1)
	var invasor: bool = e.get("invasor", false)
	var chefe: bool = m.sala.def["tipo"] == "escada" or invasor
	var esc_hp := 1.3 * (1.0 + 0.35 * (n - 1))
	p = p.duplicate(true)
	e["perfil"] = p
	e["chefe"] = chefe
	e["hp_max"] = roundi(p["hp"] * esc_hp * (1.0 if invasor else (2.2 if chefe else 1.0)))
	e["postura_max"] = p["postura"] * 1.2 * (1.0 + 0.08 * (n - 1)) * (1.4 if chefe else 1.0)
	e["postura"] = 0.0
	e["t_postura"] = 0.0
	e["mult_dano"] = 1.25 * (1.0 + 0.2 * (n - 1))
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
	e["finta_t"] = 0.0
	e["salto_t"] = randf_range(1.0, 3.0)
	e["grupo"] = CriaturasVoxel.INFO[e["nome"]]["grupo"]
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
		if m.sala == null or m._morto:
			return
		if _dist_jogador(centro) <= 2.2:
			m.receber_golpe({"dano": maxi(1, ceili(4 * e["mult_dano"])), "perigo": true, "origem": centro,
				"dono": {}, "tipo": "area_proprio", "elemento": "fogo", "lento": 0.0})
		m._explosao(centro + Vector3(0, 0.5, 0), ["fogo", "meteoro"], 1.3)
		Som.tocar("explosao_bolsa", centro, 0.0)
		m.tremer(0.5)
		_onda(centro, at))


func limpar() -> void:
	for p in projeteis:
		if is_instance_valid(p["no"]):
			(p["no"] as Node).queue_free()
	projeteis.clear()
	for mc in _marcas:
		if is_instance_valid(mc):
			mc.queue_free()
	_marcas.clear()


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
	if m.sala == null:
		return
	for e in m.sala.inimigos.duplicate():
		iniciar(e)
		var fator: float = m._estados(e, delta)
		if not m.sala.inimigos.has(e):
			_limpar_inimigo(e)
			continue
		_postura(e, delta)
		if not e["furia"] and e["estado_ia"] == "combate" and float(e["hp"]) / maxf(1.0, e["hp_max"]) < (0.5 if e["afixo"] == "furioso" else 0.3):
			_enfurecer(e)
		e["salto_t"] = maxf(0.0, e["salto_t"] - delta)
		e["alerta_t"] = maxf(0.0, e["alerta_t"] - delta)
		e["guarda_t"] = maxf(0.0, e["guarda_t"] - delta)
		var rig: RigVoxel = e["rig"]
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
		if m._morto:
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
		if e["fase"] != "":
			_fase(e, delta * fator)
		else:
			_decidir(e, delta, fator)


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
	var para: Vector3 = m.jogador.position - rig.position
	para.y = 0.0
	var dist := para.length()
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	var visao: float = e["perfil"].get("visao", 6.0) * (0.55 if m.agachado else 1.0) * m.mult_visao()
	var ganho := 0.0
	if dist < visao and frente.dot(para.normalized()) > 0.4 and not m._morto:
		ganho += (1.8 if dist < visao * 0.5 else 0.9) * (0.5 if m.agachado else 1.0)
	if dist < m.ruido:
		ganho += 2.5
	if ganho > 0.0:
		e["suspeita"] = minf(1.0, e["suspeita"] + ganho * delta)
		if e["estado_ia"] == "dormindo":
			e["estado_ia"] = "suspeito"
			Som.tocar("suspeita", rig.position, -8.0)
		# vira devagar na direção do que ouviu/viu
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(para.x, para.z), minf(1.0, delta * 2.0 * e["suspeita"]))
	else:
		e["suspeita"] = maxf(0.0, e["suspeita"] - delta * 0.25)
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
			if outro != e and (outro["rig"] as RigVoxel).position.distance_to(rig.position) < 6.0:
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
	var para: Vector3 = m.jogador.position - rig.position
	para.y = 0.0
	if para.length() > 1.9:
		return false
	var frente := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))
	return frente.dot(para.normalized()) < 0.2 or e.get("suspeita", 0.0) < 0.5


func pode_fatal(e: Dictionary) -> bool:
	return e.get("atordoado_t", 0.0) > 0.0 or furtivo(e)


# --- Decisão em combate --------------------------------------------------------------

func _decidir(e: Dictionary, delta: float, fator: float) -> void:
	var rig: RigVoxel = e["rig"]
	var p: Dictionary = e["perfil"]
	var para: Vector3 = m.jogador.position - rig.position
	para.y = 0.0
	var dist := para.length()
	var dir := para.normalized() if dist > 0.01 else Vector3.FORWARD
	_virar(e, dir, p.get("giro", 4.0) * fator, delta)
	e["recarga"] -= delta * fator
	# reage ao golpe do jogador erguendo a guarda
	if m.ataque_id != e["ataque_visto"]:
		e["ataque_visto"] = m.ataque_id
		if dist < 2.8 and randf() < p.get("guarda", 0.0):
			e["guarda_t"] = randf_range(0.8, 1.6)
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
		var op: Vector3 = (outro["rig"] as RigVoxel).position - m.jogador.position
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
	if mov.length() > 0.1:
		_mover(e, mov.normalized(), vel * delta, delta, radial > 0.0)
		rig.tocar(E.ANDAR)
	else:
		rig.tocar(E.PARADO)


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
		if outro != e and outro.get("fase", "") in ["aviso", "golpe"] and outro.get("ataque", {}).get("tipo", "") in ["corpo", "corpo_area", "investida", "teleporte"]:
			ocupados += 1
	for at: Dictionary in e["perfil"]["ataques"]:
		if at.get("so_chefe", false) and not e["chefe"]:
			continue
		var ok := false
		match at["tipo"]:
			"corpo": ok = dist <= at["alcance"] + 0.15
			"corpo_area": ok = dist <= at["frente"] + at["raio"] * 0.6
			"investida": ok = dist >= at.get("dist_min", 0.0) and dist <= at["alcance"]
			"projetil", "area_alvo": ok = dist <= 9.5
			"area_proprio": ok = dist <= at.get("dist_max", at["raio"])
			"teleporte": ok = dist >= at.get("dist_min", 2.0)
		# no máximo dois atacando de perto ao mesmo tempo, e um começo por vez
		if ok and at["tipo"] in ["corpo", "corpo_area", "investida", "teleporte"]:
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
			e["dir"] = (m.jogador.position - rig.position).normalized()
			e["dir"].y = 0.0
			e["marcas"] = [_marca_linha(rig.position, e["dir"], at["alcance"], e["t_fase"], e["perigo_vis"])]
		"area_alvo":
			e["alvos"] = []
			for i in at.get("n", 1):
				var off := Vector3.ZERO if i == 0 else Vector3(randf_range(-1.8, 1.8), 0, randf_range(-1.8, 1.8))
				var alvo: Vector3 = m.jogador.position + off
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
			var para: Vector3 = m.jogador.position - rig.position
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
						var base: Vector3 = Vector3(m.jogador.position.x, 0, m.jogador.position.z)
						var delta_alvo: Vector3 = base - e["alvos"][0]
						for i in e["alvos"].size():
							e["alvos"][i] += delta_alvo
					if e["t_fase"] < 0.45:
						_meteoro_caindo(e)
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
			var para: Vector3 = m.jogador.position - rig.position
			para.y = 0.0
			if para.length() <= at["alcance"] + 0.2 and (para.length() < 0.4 or frente.dot(para.normalized()) >= at.get("arco", 0.35)):
				var res := _acertar(e, at)
				aparado = res == "aparado"
				if res == "bloqueado" and e["golpes"] <= 1 and not e.get("emendou", false) and randf() < 0.45:
					e["golpes"] += 1
					e["emendou"] = true
			else:
				Som.tocar("golpe", rig.position, -10.0)
		"corpo_area":
			var centro: Vector3 = rig.position + frente * at["frente"]
			centro.y = 0.0
			if _dist_jogador(centro) <= at["raio"]:
				_acertar(e, at)
			_onda(centro, at)
		"area_proprio":
			var centro := Vector3(rig.position.x, 0, rig.position.z)
			if _dist_jogador(centro) <= at["raio"]:
				_acertar(e, at)
			_onda(centro, at)
			Som.tocar("nova_gelo", centro, 0.0)
		"area_alvo":
			for alvo: Vector3 in e["alvos"]:
				if _dist_jogador(alvo) <= at["raio"]:
					_acertar(e, at)
				_onda(alvo, at)
			for q in e.get("rochas", []):
				if is_instance_valid(q):
					(q as Node).queue_free()
			e["rochas"] = []
		"projetil":
			var n: int = 1 if at.has("seq") else at.get("n", 1)
			for i in n:
				var desvio: float = (i - (n - 1) * 0.5) * float(at.get("espalha", 0.0))
				_disparar(e, at, desvio)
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
	e["t_fase"] = 0.9 if e["grupo"] == "Golens" else 0.55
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
	}
	if e.get("afixo", "") == "gelido":
		g["lento"] = maxf(g["lento"], 1.6)
	var r: String = m.receber_golpe(g)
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
	if e["estado_ia"] != "combate":
		alertar(e)
	var para: Vector3 = m.jogador.position - rig.position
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
		var frente: Vector3 = m._frente()
		var destino: Vector3 = m.jogador.position - frente * 1.4
		destino.y = rig.position.y
		var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
		if not m.sala.pode_andar(destino, 0.4, flutua):
			destino = m.jogador.position + Vector3(frente.z, 0, -frente.x) * 1.4
			destino.y = rig.position.y
		if m.sala.pode_andar(destino, 0.4, flutua):
			rig.position = destino)
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		if not m.sala.inimigos.has(e):
			return
		rig.visible = true
		var para: Vector3 = m.jogador.position - rig.position
		rig.rotation.y = atan2(para.x, para.z)
		Som.tocar("teleporte", rig.position, -4.0, 1.3)
		m._explosao(rig.position + Vector3(0, 0.8, 0), ["abismo"], 0.6))
	tw.tween_property(rig, "scale", Vector3.ONE, 0.15)
	tw.tween_callback(func():
		if not m.sala.inimigos.has(e) or e["atordoado_t"] > 0.0:
			return
		var at: Dictionary = e["ataque"].duplicate()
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
	var alvo: Vector3 = m.jogador.position + Vector3(0, 0.8, 0)
	# antecipa: mira onde você vai estar (com um pouco de erro)
	var precisao: float = 0.55 + 0.08 * (m.sala.def.get("andar", 1) - 1)
	var tempo_voo: float = (alvo - origem).length() / maxf(1.0, at["vel"])
	alvo += m._vel * tempo_voo * minf(1.0, precisao) * randf_range(0.6, 1.1)
	var dir := (alvo - origem)
	dir.y = 0.0
	dir = dir.normalized().rotated(Vector3.UP, desvio)
	var el: String = at.get("elemento", "")
	var cor: Color = COR_ELEM.get(el, COR_ELEM[""])
	var tam: float = at.get("tamanho", 1.0)
	var no := Node3D.new()
	var bola := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.13 * tam
	esfera.height = 0.26 * tam
	esfera.radial_segments = 12
	esfera.rings = 6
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
	var rastro: CPUParticles3D = m._fx(el if el != "" else "fogo", "aura")
	rastro.amount = 24
	rastro.emission_sphere_radius = 0.1 * tam
	no.add_child(rastro)
	if at.get("perigo", false):
		var anel := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.22 * tam
		tor.outer_radius = 0.28 * tam
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = COR_PERIGO * 3.0
		tor.material = mt
		anel.mesh = tor
		no.add_child(anel)
	m.sala.add_child(no)
	no.global_position = origem
	projeteis.append({
		"no": no, "vel": dir * at["vel"], "dano": maxi(1, ceili(at["dano"] * e["mult_dano"])), "dono": e,
		"elemento": el, "lento": at.get("lento", 0.0), "perigo": at.get("perigo", false),
		"teleguiado": at.get("teleguiado", 0.0), "vida": 4.5, "refletido": false, "raio": 0.45 * maxf(1.0, tam * 0.8),
	})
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
			var para: Vector3 = m.jogador.position + Vector3(0, 0.8, 0) - no.global_position
			para.y = 0.0
			vel = vel.slerp(para.normalized() * vel.length(), minf(1.0, delta * 2.2))
			p["vel"] = vel
		var pos := no.global_position + vel * delta
		no.global_position = pos
		var chao := Vector3(pos.x, 0, pos.z)
		if p["vida"] <= 0.0 or not m.sala.pode_andar(chao, 0.05, true):
			_estourar(p)
			continue
		if p["refletido"]:
			for e in m.sala.inimigos.duplicate():
				if (e["rig"] as RigVoxel).position.distance_to(Vector3(pos.x, 0.2, pos.z)) < 0.7:
					m.projetil_refletido_acertou(e, p)
					_estourar(p)
					break
			continue
		if _dist_jogador(chao) < p["raio"]:
			var g := {
				"dano": p["dano"], "perigo": p["perigo"], "origem": pos - vel.normalized(), "dono": p["dono"],
				"tipo": "projetil", "elemento": p["elemento"], "lento": p["lento"],
			}
			var r: String = m.receber_golpe(g)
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
	return Vector2(m.jogador.position.x - p.x, m.jogador.position.z - p.z).length()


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
		e["caminho"] = m.sala.caminho(rig.position, m.jogador.position, 0.4)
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
