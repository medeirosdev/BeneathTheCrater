class_name Corrompido
extends RefCounted
## O Explorador Corrompido: um explorador de outra descida, tomado pelo abismo.
## Invade o andar, caça você de sala em sala e APRENDE como você luta.
##
## Ele observa seus hábitos (memória que decai com o tempo):
##   ataque  você golpeia muito      -> ele apara mais e contra-ataca
##   aparo   você apara muito        -> fintas, golpes de perigo (não aparáveis)
##   rola    você rola muito         -> espera a rolagem acabar e pune; atrasa golpes
##   longe   você luta de longe/arco -> flechas, passo sombrio, estocada
##   frasco  você bebe no meio da luta -> fica de olho e pune na hora
## E também: bebe os próprios frascos quando está mal (afasta-se antes), recua
## de golpes carregados, esquiva de flechas e provoca quando percebe um padrão.

const E := RigVoxel.Estado

const FRASES := {
	"ataque": ["Você só sabe bater.", "Eu também era impaciente.", "Golpe, golpe, golpe... previsível."],
	"aparo": ["Você apara demais.", "Vamos ver você aparar ISSO.", "Sua guarda não vai te salvar."],
	"rola": ["Rolar não é lutar.", "Eu espero você parar de rolar.", "Para onde vai agora?"],
	"longe": ["Covarde. Venha perto.", "Distância não te protege.", "Eu também sei atirar."],
	"frasco": ["Bebendo? Agora?", "Eu vi o frasco."],
	"inicio": ["Eu já fui você.", "A corda não vai te tirar daqui.", "Mais um que desce."],
	"ferido": ["Ainda não.", "O abismo me remenda.", "Isso doeu... em mim, não."],
	"morte": ["Finalmente... frio...", "Desça... mais... fundo..."],
}

var ia: IAInimigos
var m: Node
var e: Dictionary
## Hábitos do jogador (0..~6), decaem com o tempo.
var habito := {"ataque": 0.0, "aparo": 0.0, "rola": 0.0, "longe": 0.0, "frasco": 0.0}
var foco := ""
var frascos := 2
var _ultimo_ataque := -1
var _ultimo_aparo := -10.0
var _rolava := false
var _bebia := false
var _fala_t := 3.0
var _esquiva_t := 0.0
var _reacao_t := 0.0
var _beber_t := 0.0
var _contra := false
var _atingido := -10.0
var _distancia_t := 0.0
var _fim_rolar := -10.0


func _init(controle: IAInimigos, mundo: Node, inimigo: Dictionary) -> void:
	ia = controle
	m = mundo
	e = inimigo
	# ele já te viu lutar: começa com o que você fez até agora na expedição
	var total := 1.0
	for k in ["ataque", "aparo", "rola", "frasco", "longe"]:
		total += m.estilo.get(k, 0)
	for k in habito:
		habito[k] = clampf(m.estilo.get(k, 0) / total * 6.0, 0.0, 4.0)


# --- Observação -------------------------------------------------------------------

func _observar(delta: float, dist: float) -> void:
	for k in habito:
		habito[k] = maxf(0.0, habito[k] - delta * 0.06)
	if m.ataque_id != _ultimo_ataque:
		_ultimo_ataque = m.ataque_id
		habito["ataque"] += 1.0
	if m._aparar_t != _ultimo_aparo:
		_ultimo_aparo = m._aparar_t
		habito["aparo"] += 1.2
	var rolando: bool = m._rolando > 0.0
	if rolando and not _rolava:
		habito["rola"] += 1.2
	if _rolava and not rolando:
		_fim_rolar = m._tempo
	_rolava = rolando
	if m._bebendo and not _bebia:
		habito["frasco"] += 2.0
	_bebia = m._bebendo
	if dist > 4.5:
		_distancia_t += delta
		if _distancia_t > 1.5:
			habito["longe"] += delta * 0.8
	else:
		_distancia_t = 0.0
	# o hábito mais forte vira o "foco" da adaptação
	var melhor := ""
	var valor := 2.2
	for k in habito:
		if habito[k] > valor:
			valor = habito[k]
			melhor = k
	if melhor != foco and melhor != "":
		foco = melhor
		_falar(foco)


func _falar(tipo: String, forcar := false) -> void:
	if _fala_t > 0.0 and not forcar:
		return
	_fala_t = 7.0
	var lista: Array = FRASES[tipo]
	var rig: RigVoxel = e["rig"]
	m.flutuante(rig.position + Vector3(0, 2.5, 0), lista[randi() % lista.size()], Color("#d7a6ff"))


# --- Cérebro ----------------------------------------------------------------------

## Substitui IAInimigos._decidir. Devolve verdadeiro se tratou o quadro todo.
func pensar(delta: float, fator: float) -> bool:
	var rig: RigVoxel = e["rig"]
	var para: Vector3 = m.jogador.position - rig.position
	para.y = 0.0
	var dist := para.length()
	var dir := para.normalized() if dist > 0.01 else Vector3.FORWARD
	_fala_t -= delta
	_reacao_t -= delta
	_observar(delta, dist)
	if not e.has("_falou_inicio"):
		e["_falou_inicio"] = true
		_falar("inicio", true)

	# esquiva em andamento
	if _esquiva_t > 0.0:
		_esquiva_t -= delta
		e["esquiva_t"] = _esquiva_t
		return true
	# bebendo um frasco (pode ser punido)
	if _beber_t > 0.0:
		if e.get("_atingido_em", -10.0) > _atingido:
			_beber_t = 0.0
			_falar("ferido")
			rig.parar_acao()
			return false
		_beber_t -= delta
		if _beber_t <= 0.0:
			var cura := roundi(e["hp_max"] * 0.3)
			e["hp"] = mini(e["hp_max"], e["hp"] + cura)
			m._explosao(rig.position + Vector3(0, 1.0, 0), ["abismo"], 0.8)
			m.flutuante(rig.position + Vector3(0, 2.2, 0), "+%d" % cura, Color("#c99bff"))
			Som.tocar("cura", rig.position, -2.0, 0.8)
		return true
	_atingido = e.get("_atingido_em", -10.0)

	if e["fase"] != "":
		return false

	# contra-ataque logo depois de aparar você
	if _contra:
		_contra = false
		_golpe("corte", 0.28)
		return true

	# reage ao SEU golpe enquanto ele ainda está no ar
	if m.ataque_id != e.get("_reagiu_a", -1) and dist < 2.8 and _reacao_t <= 0.0:
		e["_reagiu_a"] = m.ataque_id
		_reacao_t = 0.5
		var p_aparar := clampf(0.3 + habito["ataque"] * 0.08, 0.3, 0.75)
		var p_rolar := 0.22
		var r := randf()
		if m._carregando:
			# golpe carregado: não apara, sai do caminho
			p_aparar = 0.0
			p_rolar = 0.75
		if r < p_aparar:
			e["guarda_t"] = 0.55
			e["perfil"]["apara"] = clampf(0.45 + habito["ataque"] * 0.06, 0.45, 0.85)
			return false
		elif r < p_aparar + p_rolar:
			_esquivar(Vector3(-dir.z, 0, dir.x) * (1.0 if randf() < 0.5 else -1.0) - dir * 0.6)
			return true

	# esquiva de flechas que vêm na direção dele
	for t: Dictionary in m._tiros:
		if not is_instance_valid(t["no"]):
			continue
		var pt: Vector3 = (t["no"] as Node3D).global_position
		var rel := Vector3(rig.position.x - pt.x, 0, rig.position.z - pt.z)
		var v: Vector3 = t["vel"]
		if rel.length() < 4.0 and Vector3(v.x, 0, v.z).normalized().dot(rel.normalized()) > 0.85 and randf() < 0.7:
			_esquivar(Vector3(-v.z, 0, v.x).normalized() * (1.0 if randf() < 0.5 else -1.0))
			return true

	# vida baixa: recua e bebe
	if frascos > 0 and float(e["hp"]) / maxf(1.0, e["hp_max"]) < 0.35:
		if dist > 4.0 or (dist > 2.8 and not _jogador_perto_atacando()):
			_beber()
			return true
		ia._mover(e, -dir, e["perfil"]["vel"] * 1.15 * fator * delta, delta, false)
		ia._virar(e, dir, 6.0, delta)
		rig.tocar(E.ANDAR)
		return true

	# pune: você rolou e acabou de parar, bebeu, ou ficou aberto
	var rolou_agora: bool = m._tempo - _fim_rolar < 0.35
	if dist < 3.2 and (m._bebendo or m.cambaleio > 0.0 or rolou_agora or (m._acao_t > 0.3 and m._rolando <= 0.0)):
		if e["recarga"] > 0.1:
			e["recarga"] = 0.0
		if m._bebendo:
			_falar("frasco")
	e["recarga"] -= delta * fator
	ia._virar(e, dir, 7.0 * fator, delta)

	if e["recarga"] <= 0.0 and e["guarda_t"] <= 0.0:
		var nome := _escolher(dist)
		if nome != "":
			_golpe(nome)
			return true

	# movimento: dança na borda do seu alcance, contorna e avança quando você recua
	var pref := 2.4 if foco != "longe" else 1.8
	if m._carregando:
		pref = 3.4
	e["t_lado"] -= delta
	if e["t_lado"] <= 0.0:
		e["t_lado"] = randf_range(0.7, 1.8)
		e["lado"] = -e["lado"]
	var radial := 0.0
	if dist > pref + 0.3:
		radial = 1.0
	elif dist < pref - 0.4:
		radial = -0.8
	var tang := Vector3(-dir.z, 0, dir.x) * float(e["lado"])
	var mov: Vector3 = dir * radial + tang * 0.75
	var vel: float = e["perfil"]["vel"] * fator * (0.45 if e["guarda_t"] > 0.0 else 1.0)
	if mov.length() > 0.1:
		ia._mover(e, mov.normalized(), vel * delta, delta, radial > 0.0)
		rig.tocar(E.ANDAR)
	else:
		rig.tocar(E.PARADO)
	return true


func _jogador_perto_atacando() -> bool:
	return m._acao_t > 0.0 and m._rolando <= 0.0


func _escolher(dist: float) -> String:
	var pesos := {}
	if dist <= 2.1:
		pesos["corte"] = 3.0
		pesos["combo"] = 2.0
		pesos["pancada"] = 1.0
		pesos["varrida"] = 1.0
	elif dist <= 5.0:
		pesos["estocada"] = 2.0
		pesos["flecha"] = 1.0
	else:
		pesos["flecha"] = 2.0
		pesos["rajada"] = 1.5
		pesos["passo"] = 1.5
		pesos["estocada"] = 0.5 if dist < 6.0 else 0.0
	match foco:
		"aparo":
			for k in ["pancada", "estocada", "varrida"]:
				if pesos.has(k):
					pesos[k] *= 3.0
		"rola":
			if pesos.has("varrida"):
				pesos["varrida"] *= 3.0
			if pesos.has("flecha"):
				pesos["flecha"] *= 1.5
		"longe":
			for k in ["passo", "estocada", "rajada"]:
				if pesos.has(k):
					pesos[k] *= 2.5
		"ataque":
			# deixa você vir, fica na guarda
			if dist < 2.6 and randf() < 0.35:
				e["guarda_t"] = randf_range(0.6, 1.0)
				e["perfil"]["apara"] = 0.7
				e["recarga"] = 0.4
				return ""
	var total := 0.0
	for k in pesos:
		total += pesos[k]
	if total <= 0.0:
		return ""
	var r := randf() * total
	for k in pesos:
		r -= pesos[k]
		if r <= 0.0:
			return k
	return pesos.keys()[0]


func _golpe(nome: String, aviso_forcado := -1.0) -> void:
	var at: Dictionary = {}
	for a: Dictionary in e["perfil"]["ataques"]:
		if a["nome"] == nome:
			at = a.duplicate()
			break
	if at.is_empty():
		return
	if aviso_forcado > 0.0:
		at["aviso"] = aviso_forcado
	ia._comecar(e, at)
	if e["fase"] == "aviso":
		# finta: segura o golpe para pegar quem apara/rola cedo
		var chance := 0.15 + (0.35 if foco in ["aparo", "rola"] else 0.0)
		if at["tipo"] in ["corpo", "corpo_area"] and aviso_forcado < 0.0 and randf() < chance:
			var extra := randf_range(0.3, 0.6)
			e["t_fase"] += extra
			e["aviso_total"] += extra
	e["recarga"] = 0.0


func _esquivar(dir: Vector3) -> void:
	var rig: RigVoxel = e["rig"]
	var flutua := false
	var destino: Vector3 = rig.position + dir.normalized() * 2.3
	if not m.sala.pode_andar(destino, 0.4, flutua):
		destino = rig.position - dir.normalized() * 2.3
		if not m.sala.pode_andar(destino, 0.4, flutua):
			return
	_esquiva_t = 0.38
	e["esquiva_t"] = _esquiva_t
	rig.rotation.y = atan2(dir.x, dir.z)
	rig.tocar(E.ROLAR)
	Som.tocar("esquiva", rig.position, -4.0)
	m._poeira(rig.position, 0.5)
	var tw := rig.create_tween()
	tw.tween_property(rig, "position", destino, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _beber() -> void:
	frascos -= 1
	_beber_t = 1.1
	_atingido = e.get("_atingido_em", -10.0)
	var rig: RigVoxel = e["rig"]
	rig.tocar(E.BEBER)
	Som.tocar("cura", rig.position, -10.0, 0.6)


## O jogador foi aparado por ele: prepara o contra-ataque.
func aparou_jogador() -> void:
	_contra = true
	if randf() < 0.5:
		_falar(foco if foco != "" else "ataque")


func morreu() -> void:
	_falar("morte", true)
